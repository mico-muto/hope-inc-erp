// Hope, Inc. ERP - shared page shell (S1-DEV-01, S1-DEV-08).
//
// Every signed-in page loads, in this order:
//   Tailwind CDN, js/theme.js, supabase-js, supabase-config.js, js/app-shell.js
// and calls Hope.start({ module }) once. start() checks the session, loads
// the user's role and rights with one call to my_access()
// (db/sprint1_users_and_rights.sql), draws the sidebar, and returns
// { user, access } - or null when the page must stop.
//
// Hiding a menu item or button is only a courtesy. The database refuses
// anything the user has no right to, even if someone calls Supabase directly.

window.Hope = (function () {
  const sb = window.supabaseClient;

  // Modules from the Student Guide (1.1). "built" turns true as each
  // module's page is added in later sprints.
  const MODULES = [
    { code: 'CUSTOMER', label: 'Customers',       href: 'customers.html', built: true, icon: 'customers' },
    { code: 'PRODUCT',  label: 'Products',        href: 'products.html',  built: true, icon: 'products' },
    { code: 'HR',       label: 'Human Resources', href: 'hr.html',        built: true, icon: 'hr' },
    { code: 'SALES',    label: 'Sales',           href: 'sales.html',     built: true, icon: 'sales' },
    { code: 'REPORTS',  label: 'Reports',         href: 'reports.html',   built: true, icon: 'reports' }
  ];

  const ADMIN_ITEMS = [
    { code: 'USERS', label: 'User Management', href: 'users.html', built: true, icon: 'users', roles: ['superadmin', 'admin'] },
    { code: 'AUDIT', label: 'Audit Log',       href: 'audit.html', built: true, icon: 'audit', roles: ['superadmin'] }
  ];

  const ICONS = {
    dashboard: 'M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6',
    customers: 'M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z',
    products: 'M20 7l-8-4-8 4m16 0l-8 4m8-4v10l-8 4m0-10L4 7m8 4v10M4 7v10l8 4',
    hr: 'M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z',
    sales: 'M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z',
    reports: 'M9 17v-2m3 2v-4m3 4v-6m2 10H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z',
    users: 'M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z',
    audit: 'M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01',
    lock:'M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z'
  };

  const ROLE_LABELS = { superadmin: 'Superadmin', admin: 'Admin', user: 'User' };

  // ---------- helpers ----------
  const $ = (id) => document.getElementById(id);

  function esc(value) {
    return String(value ?? '').replace(/[&<>"']/g, (c) => (
      { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  }

  function icon(name, cls) {
    return '<svg class="' + (cls || 'w-5 h-5') + '" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">' +
      '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="' + (ICONS[name] || '') + '"/></svg>';
  }

  // Turns a Supabase/PostgreSQL error into a sentence the user can act on.
  function friendlyError(error) {
    if (!error) return '';
    const msg = error.message || String(error);
    if (/Failed to fetch|NetworkError|Load failed/i.test(msg)) {
      return 'Cannot reach the server. Check your connection and try again.';
    }
    if (error.code === '42501' && /permission denied/i.test(msg)) {
      return 'You do not have the right to do this. Ask an Admin.';
    }
    // Raw PostgreSQL rule messages (a form check did not catch them first).
    // Messages our own database functions raise are already readable.
    const raw = /violates|invalid input|out of range|overflow|too long|null value/i.test(msg);
    const RULES = {
      '23505': 'That code or record already exists. Refresh the page and try again.',
      '23503': 'This record refers to something that does not exist, or is still used elsewhere.',
      '23514': 'A value is not allowed (check dates, amounts and quantities).',
      '23502': 'A required value is missing.',
      '22P02': 'A value is not in the right format.',
      '22007': 'A date is not in the right format.',
      '22008': 'A date is out of range.',
      '22003': 'A number is too large.',
      '22001': 'A value is too long.'
    };
    if (raw && RULES[error.code]) return RULES[error.code];
    return msg;
  }

  // ---------- toast ----------
  function toast(message, kind = 'ok') {
    let box = $('toastBox');
    if (!box) {
      box = document.createElement('div');
      box.id = 'toastBox';
      box.className = 'fixed bottom-4 right-4 z-[80] space-y-2 w-80 max-w-[calc(100vw-2rem)]';
      box.setAttribute('role', 'status');
      box.setAttribute('aria-live', 'polite');
      document.body.appendChild(box);
    }
    const el = document.createElement('div');
    el.className = 'rounded-lg px-4 py-3 text-sm shadow-lg border ' + (kind === 'error'
      ? 'bg-red-50 border-red-200 text-red-800'
      : 'bg-emerald-50 border-emerald-200 text-emerald-800');
    el.textContent = message;
    box.appendChild(el);
    setTimeout(() => el.remove(), kind === 'error' ? 7000 : 3500);
  }

  // ---------- dialogs ----------
  // A dialog is any element with data-dialog; it starts with class "hidden".
  // Dialogs can open on top of each other (a form over a history list);
  // Escape closes the one opened last, and focus returns to where it was.
  const openStack = [];

  function openDialog(id) {
    const d = $(id);
    if (!d.classList.contains('hidden')) return;
    d._returnFocus = document.activeElement;
    d.classList.remove('hidden');
    d.classList.add('flex');
    openStack.push(id);
    const first = d.querySelector('[autofocus], input:not([readonly]):not([type=hidden]):not([disabled]), select:not([disabled]), textarea:not([readonly])');
    setTimeout(() => (first || d.querySelector('button')).focus(), 30);
  }

  function closeDialog(id) {
    const d = $(id);
    if (d && !d.classList.contains('hidden')) {
      d.classList.add('hidden');
      d.classList.remove('flex');
      const at = openStack.lastIndexOf(id);
      if (at >= 0) openStack.splice(at, 1);
      const back = d._returnFocus;
      d._returnFocus = null;
      if (back && document.contains(back) && typeof back.focus === 'function') back.focus();
      d.dispatchEvent(new Event('dialogclose'));
    }
  }

  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || !openStack.length) return;
    e.preventDefault();
    closeDialog(openStack[openStack.length - 1]);
  });

  // Resolves true when the user confirms, false on Cancel or Escape.
  function confirmAction({ title, message, confirmLabel = 'Confirm', danger = false }) {
    let d = $('confirmDialog');
    if (!d) {
      d = document.createElement('div');
      d.id = 'confirmDialog';
      d.dataset.dialog = '';
      d.className = 'fixed inset-0 bg-slate-900/60 z-[70] hidden items-center justify-center p-4';
      d.setAttribute('role', 'alertdialog');
      d.setAttribute('aria-modal', 'true');
      d.setAttribute('aria-labelledby', 'confirmTitle');
      d.innerHTML =
        '<div class="bg-white rounded-2xl max-w-sm w-full p-6 shadow-2xl space-y-4">' +
        '<h3 id="confirmTitle" class="text-lg font-bold text-slate-900"></h3>' +
        '<p id="confirmMessage" class="text-sm text-slate-600 leading-relaxed"></p>' +
        '<div class="flex justify-end gap-2 pt-2">' +
        '<button type="button" id="confirmCancel" class="px-4 py-2 text-sm font-medium rounded-lg border border-slate-300 text-slate-700 hover:bg-slate-50">Cancel</button>' +
        '<button type="button" id="confirmOk" class="px-4 py-2 text-sm font-medium rounded-lg text-white"></button>' +
        '</div></div>';
      document.body.appendChild(d);
    }
    $('confirmTitle').textContent = title;
    $('confirmMessage').textContent = message;
    const ok = $('confirmOk');
    ok.textContent = confirmLabel;
    ok.className = 'px-4 py-2 text-sm font-medium rounded-lg text-white ' +
      (danger ? 'bg-red-600 hover:bg-red-700' : 'bg-blue-600 hover:bg-blue-700');

    return new Promise((resolve) => {
      let answer = false;
      const onClose = () => {
        d.removeEventListener('dialogclose', onClose);
        resolve(answer);
      };
      d.addEventListener('dialogclose', onClose);
      ok.onclick = () => { answer = true; closeDialog('confirmDialog'); };
      $('confirmCancel').onclick = () => closeDialog('confirmDialog');
      openDialog('confirmDialog');
    });
  }

  // ---------- access ----------
  // raw = my_access(): { status, role, codes, first_name, last_name, email, id }
  function makeAccess(raw) {
    raw = raw || {};
    const role = raw.status === 'approved' && raw.role ? String(raw.role).toLowerCase() : null;
    const codes = new Set((raw.codes || []).map((c) => String(c).toUpperCase()));
    const isAdmin = role === 'admin' || role === 'superadmin';
    return {
      id: raw.id ?? null,
      status: raw.status || 'unknown',
      role,
      roleLabel: ROLE_LABELS[role] || 'No access',
      isAdmin,
      isSuperadmin: role === 'superadmin',
      firstName: raw.first_name || '',
      lastName: raw.last_name || '',
      can: (code) => role !== null && (isAdmin || codes.has(String(code).toUpperCase())),
      canView: (module) => role !== null && (isAdmin || codes.has(String(module).toUpperCase()))
    };
  }

  // ---------- layout ----------
  function navItem(item, active, locked) {
    if (locked) {
      return '<div class="flex items-center justify-between px-4 py-2.5 rounded-lg text-slate-500 cursor-not-allowed" title="' +
        esc(item.lockedReason) + '"><span class="flex items-center space-x-3">' + icon(item.icon) +
        '<span>' + esc(item.label) + '</span></span><span class="text-[10px] uppercase tracking-wider">' + esc(item.lockedTag) + '</span></div>';
    }
    return '<a href="' + item.href + '"' + (active ? ' aria-current="page"' : '') +
      ' class="flex items-center space-x-3 px-4 py-2.5 rounded-lg transition duration-150 ' +
      (active ? 'bg-brand-activePill text-white font-medium shadow-md'
              : 'text-slate-300 hover:bg-brand-sidebarHover hover:text-white') + '">' +
      icon(item.icon, 'w-5 h-5' + (active ? '' : ' text-slate-400')) + '<span>' + esc(item.label) + '</span></a>';
  }

  // Modules the user may open; unbuilt ones show as "Soon".
  function moduleState(m, access) {
    if (!access.canView(m.code)) return { show: false };
    if (!m.built) return { show: true, locked: true, lockedTag: 'Soon', lockedReason: 'This module is built in a later sprint.' };
    return { show: true, locked: false };
  }

  function buildChrome() {
    const shell = document.createElement('div');
    shell.innerHTML =
      '<div class="md:hidden bg-brand-sidebar text-white flex items-center justify-between p-4 sticky top-0 z-40 shadow-md">' +
      '  <div class="flex items-center space-x-3"><div class="w-8 h-8 rounded bg-blue-600 flex items-center justify-center font-bold text-white text-lg">H</div>' +
      '  <span class="font-bold tracking-wide">Hope, Inc. ERP</span></div>' +
      '  <button id="mobileMenuBtn" type="button" class="text-gray-300 hover:text-white" aria-label="Open menu" aria-controls="sidebar" aria-expanded="false">' +
      '    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 12h16M4 18h16"/></svg></button>' +
      '</div>' +
      '<div id="sidebarOverlay" class="fixed inset-0 bg-black/50 z-40 hidden md:hidden"></div>' +
      '<aside id="sidebar" class="fixed md:sticky md:top-0 md:h-screen inset-y-0 left-0 z-50 w-64 bg-brand-sidebar text-slate-300 flex flex-col transition-transform duration-300 -translate-x-full md:translate-x-0 shrink-0">' +
      '  <div class="p-6 flex items-center space-x-3 border-b border-slate-800/60">' +
      '    <div class="w-9 h-9 rounded-lg bg-blue-600 flex items-center justify-center font-extrabold text-white text-xl shadow-md">H</div>' +
      '    <span class="font-bold text-lg text-white tracking-wide">Hope, Inc. ERP</span></div>' +
      '  <nav id="sidebarNav" class="flex-1 p-4 space-y-6 overflow-y-auto" aria-label="Main menu"></nav>' +
      '  <div class="p-4 border-t border-slate-800/80 bg-slate-950/40"><div class="flex items-center space-x-3">' +
      '    <div id="userAvatar" class="w-9 h-9 rounded-full bg-slate-700 flex items-center justify-center font-bold text-slate-200 border border-slate-600">?</div>' +
      '    <div class="flex-1 min-w-0"><p class="text-sm font-medium text-white truncate" id="userNameText">Loading…</p>' +
      '    <p class="text-xs text-slate-400 truncate" id="userEmailText"></p></div>' +
      '    <button id="logoutBtn" type="button" class="text-xs text-slate-300 hover:text-white">Sign out</button>' +
      '  </div></div>' +
      '</aside>';
    document.body.prepend(...shell.childNodes);

    const setMobileMenuOpen = (open) => {
      $('sidebar').classList.toggle('-translate-x-full', !open);
      $('sidebarOverlay').classList.toggle('hidden', !open);
      $('mobileMenuBtn').setAttribute('aria-expanded', String(open));
      $('mobileMenuBtn').setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
    };
    $('mobileMenuBtn').addEventListener('click', () => {
      setMobileMenuOpen($('sidebar').classList.contains('-translate-x-full'));
    });
    $('sidebarOverlay').addEventListener('click', () => setMobileMenuOpen(false));
    $('logoutBtn').addEventListener('click', signOut);
  }

  function renderSidebar(pageCode, access, user) {
    const mods = MODULES.map((m) => ({ m, s: moduleState(m, access) })).filter((x) => x.s.show);
    const admin = ADMIN_ITEMS.filter((i) => access.role && i.roles.includes(access.role));
    $('sidebarNav').innerHTML =
      '<div>' + navItem({ label: 'Dashboard', href: 'dashboard.html', icon: 'dashboard' }, pageCode === 'DASHBOARD') + '</div>' +
      (mods.length
        ? '<div><h3 class="px-4 text-xs font-semibold text-slate-400 uppercase tracking-wider mb-3">Modules</h3><div class="space-y-1">' +
          mods.map(({ m, s }) => navItem(Object.assign({}, m, s), m.code === pageCode, s.locked)).join('') + '</div></div>'
        : '') +
      (admin.length
        ? '<div><h3 class="px-4 text-xs font-semibold text-slate-400 uppercase tracking-wider mb-3">Administration</h3><div class="space-y-1">' +
          admin.map((i) => navItem(i, i.code === pageCode)).join('') + '</div></div>'
        : '');

    const name = [access.firstName, access.lastName].join(' ').trim() || user.email || '';
    $('userNameText').textContent = name;
    $('userEmailText').textContent = user.email || '';
    $('userAvatar').textContent = (name || '?').charAt(0).toUpperCase();

    const badge = $('roleBadge');
    if (badge) {
      badge.textContent = access.roleLabel;
      badge.className = 'px-3 py-1 text-xs font-bold rounded-full tracking-wider uppercase border shadow-sm ' +
        (access.isSuperadmin ? 'bg-violet-100 text-violet-700 border-violet-200'
          : access.isAdmin ? 'bg-brand-badgeAdminBg text-brand-badgeAdminText border-amber-200'
          : 'bg-brand-badgeUserBg text-brand-badgeUserText border-green-200');
    }
  }

  // Replaces the page body with a message (no access, setup missing ...).
  function showBlocker(title, text) {
    $('pageContent').innerHTML =
      '<div class="max-w-xl mx-auto mt-10 bg-white border border-brand-cardBorder rounded-xl p-8 text-center shadow-sm space-y-3">' +
      '<h2 class="text-lg font-bold text-slate-900">' + esc(title) + '</h2>' +
      '<p class="text-sm text-slate-600 leading-relaxed">' + esc(text) + '</p>' +
      '<a href="dashboard.html" class="inline-block mt-2 px-4 py-2 bg-blue-600 text-white text-sm font-medium rounded-lg hover:bg-blue-700">Back to Dashboard</a>' +
      '</div>';
  }

  async function signOut(reason) {
    try { await sb.auth.signOut(); } catch (e) { console.error('Sign-out failed:', e); }
    window.location.replace('index.html' + (typeof reason === 'string' ? '?authError=' + reason : ''));
  }

  // Loads role and rights; used by the sign-in page too.
  async function loadAccess() {
    const { data, error } = await sb.rpc('my_access');
    if (error) return { error };
    return { access: makeAccess(data) };
  }

  // pageCode: a module code (CUSTOMER ...), 'USERS' or 'DASHBOARD'.
  async function start({ module: pageCode, adminOnly = false } = {}) {
    buildChrome();

    let session = null;
    try {
      const { data, error } = await sb.auth.getSession();
      if (error) throw error;
      session = data.session;
    } catch (e) {
      console.error('Session check failed:', e);
      window.location.replace('index.html?authError=session');
      return null;
    }
    if (!session) {
      window.location.replace('index.html');
      return null;
    }

    const { access, error } = await loadAccess();
    if (error) {
      console.error('my_access() failed:', error);
      const missing = error.code === 'PGRST202' || error.code === '42883' || /my_access/.test(error.message || '');
      renderSidebar(pageCode, makeAccess(null), session.user);
      showBlocker(missing ? 'User tables are not set up yet' : 'Could not load your rights',
        missing ? 'Ask your DB Admin to run db/sprint1_users_and_rights.sql in Supabase.' : friendlyError(error));
      return null;
    }

    // Pending or blocked accounts are signed out straight away (S1-DEV-03).
    if (access.status !== 'approved') {
      await signOut(access.status === 'blocked' ? 'blocked' : access.status === 'pending' ? 'pending' : 'noaccount');
      return null;
    }

    renderSidebar(pageCode, access, session.user);

    const isModule = MODULES.some((m) => m.code === pageCode);
    if ((adminOnly && !access.isAdmin) || (isModule && !access.canView(pageCode))) {
      showBlocker('No access to this page',
        'You do not have rights to this page. Ask an Admin to grant them in User Management.');
      return null;
    }
    return { user: session.user, access };
  }

  return {
    sb, $, esc, icon, friendlyError, toast, openDialog, closeDialog, confirmAction,
    start, loadAccess, signOut, MODULES, ADMIN_ITEMS, ROLE_LABELS
  };
})();
