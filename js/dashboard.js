// Main page (S1-DEV-08): welcome text, live counts and module tiles
// follow the signed-in user's role and rights.

(function () {
  const { sb, $, esc, icon } = Hope;

  const WELCOME = {
    superadmin: 'You have full system access. You can manage every module, approve accounts and assign any role.',
    admin: 'You can use every module and manage Users and their rights.',
    user: 'You have access to the modules an Admin has granted you. Contact an Admin for more rights.'
  };

  // Keys returned by dashboard_stats() (db/sprint4_reports.sql has the latest version).
  const STATS = [
    { key: 'customers',     module: 'CUSTOMER', label: 'Active Customers' },
    { key: 'products',      module: 'PRODUCT',  label: 'Active Products' },
    { key: 'employees',     module: 'HR',       label: 'Active Employees' },
    { key: 'sales',         module: 'SALES',    label: 'Sales Transactions' },
    { key: 'open_sales',    module: 'SALES',    label: 'Open Orders (unpaid)' },
    { key: 'revenue_month', module: 'SALES',    label: 'Revenue (MTD)', money: true }
  ];
  const MONEY = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });
  const ACTIVITY_TABLES = {
    customer: 'Customers', product: 'Products', pricehist: 'Price history',
    employee: 'Employees', job: 'Jobs', department: 'Departments', jobhistory: 'Job history',
    sales: 'Sales', salesdetail: 'Sale lines', payment: 'Payments',
    app_user: 'Accounts', user_permission: 'User rights'
  };
  const ACTIVITY_ACTIONS = {
    CREATED: 'Created', EDITED: 'Updated', DELETED: 'Marked inactive', RESTORED: 'Restored'
  };

  function renderWelcome(access) {
    $('welcomeHeading').textContent = 'Welcome back' + (access.firstName ? ', ' + access.firstName : '') + '!';
    $('welcomeSubtext').textContent = WELCOME[access.role] || '';
  }

  function summaryCard(label, value, detail) {
    return '<div class="min-w-0 rounded-xl border border-stone-200 bg-stone-50 p-4">' +
      '<p class="text-xs font-semibold uppercase tracking-wider text-stone-500">' + esc(label) + '</p>' +
      '<p class="mt-1 break-words text-xl font-bold text-slate-900">' + esc(value) + '</p>' +
      '<p class="mt-1 text-xs leading-relaxed text-stone-600">' + esc(detail) + '</p></div>';
  }

  function renderUserOverview(access) {
    if (access.role !== 'user') return;

    const assigned = Hope.MODULES.filter((module) => access.canView(module.code));
    $('userOverview').classList.remove('hidden');
    $('userOverviewTitle').textContent = access.firstName
      ? 'Your workspace, ' + access.firstName
      : 'Your workspace';
    $('userOverviewText').textContent = assigned.length
      ? 'Here are the modules available to your account. Your Admin can update your access when your responsibilities change.'
      : 'Your account is active, but no work modules have been assigned yet. An Admin or Superadmin can grant access to the modules you need.';
    $('userSummaryCards').innerHTML = [
      summaryCard('Account type', access.roleLabel, 'Your access is managed by an Admin.'),
      summaryCard('Modules available', String(assigned.length), assigned.length
        ? 'Open an assigned module below to get started.'
        : 'No module data is shown until access is granted.'),
      summaryCard('Account status', 'Active', 'You are signed in and can use your assigned modules.')
    ].join('');
  }

  async function renderStats(access) {
    const cards = STATS.filter((s) => access.canView(s.module));
    if (!cards.length) {
      $('statCards').classList.add('hidden');
    } else {
      $('statCards').innerHTML = cards.map((s) =>
        '<div class="bg-brand-cardBg border border-brand-cardBorder rounded-xl p-5 shadow-sm">' +
        '<p class="text-xs font-semibold text-stone-500 uppercase tracking-wider">' + esc(s.label) + '</p>' +
        '<p class="text-3xl font-extrabold text-slate-900 tracking-tight mt-1" id="stat-' + s.key + '">…</p></div>').join('');
    }

    const { data, error } = await sb.rpc('dashboard_stats');
    cards.forEach((s) => {
      const value = error || !data ? null : data[s.key];
      $('stat-' + s.key).textContent = value == null ? '–'
        : s.money ? MONEY.format(Number(value)) : Number(value).toLocaleString('en-US');
    });
    renderActivity(access, data && data.recent_activity, error);
  }

  function activityDate(value) {
    const date = new Date(value);
    return Number.isNaN(date.getTime())
      ? 'Date unavailable'
      : date.toLocaleString('en-PH', { dateStyle: 'medium', timeStyle: 'short' });
  }

  function renderActivity(access, activity, error) {
    const status = $('activityStatus');
    const list = $('activityRows');
    const isSuperadmin = access.role === 'superadmin';
    $('activityDescription').textContent = isSuperadmin
      ? 'Latest changes across the system. Open the audit log for before-and-after details.'
      : 'Only activity made by your account is shown. Record values are not included.';
    $('activityAuditLink').classList.toggle('hidden', !isSuperadmin);

    if (error) {
      console.error('dashboard_stats() failed:', error);
      status.textContent = 'Recent activity could not be loaded: ' + Hope.friendlyError(error);
      return;
    }
    if (!Array.isArray(activity)) {
      console.error('dashboard_stats() returned invalid recent activity:', activity);
      status.textContent = 'Recent activity could not be loaded because the response was invalid.';
      return;
    }
    if (!activity.length) {
      status.textContent = 'No recent activity yet.';
      return;
    }

    const fragment = document.createDocumentFragment();
    activity.forEach((row) => {
      const item = document.createElement('li');
      item.className = 'flex flex-col gap-1 py-3 first:pt-0 last:pb-0 sm:flex-row sm:items-center sm:justify-between';
      const title = document.createElement('p');
      title.className = 'break-words text-sm font-semibold text-slate-800';
      const action = ACTIVITY_ACTIONS[row.action] || 'Changed';
      const table = ACTIVITY_TABLES[row.table_name] || row.table_name || 'record';
      title.textContent = action + ' ' + table +
        (isSuperadmin && row.row_key ? ' · ' + row.row_key : '');
      const meta = document.createElement('p');
      meta.className = 'break-words text-xs text-stone-500';
      meta.textContent = (isSuperadmin && row.changed_by ? row.changed_by + ' · ' : '') +
        activityDate(row.changed_at);
      item.append(title, meta);
      fragment.appendChild(item);
    });
    list.replaceChildren(fragment);
    list.classList.remove('hidden');
    status.hidden = true;
  }

  function tile(item, state) {
    const base = 'flex items-center justify-center space-x-2.5 px-4 py-3.5 rounded-xl text-sm font-semibold border transition duration-150 ';
    if (state === 'open') {
      return '<a href="' + item.href + '" class="' + base +
        'bg-amber-50/60 hover:bg-amber-100/80 border-amber-200/70 text-slate-800 shadow-sm">' +
        icon(item.icon, 'w-4 h-4 text-slate-700') + '<span>' + esc(item.label) + '</span></a>';
    }
    const soon = state === 'soon';
    const tip = soon ? 'This module is built in a later sprint.' : 'You do not have rights to this module. Ask an Admin.';
    return '<div class="' + base + 'bg-stone-100/80 border-stone-200 text-stone-400 cursor-not-allowed" title="' + tip +
      '" aria-disabled="true">' + icon(soon ? item.icon : 'lock', 'w-4 h-4') + '<span>' + esc(item.label) + '</span>' +
      '<span class="text-[10px] uppercase tracking-wider">' + (soon ? 'Soon' : 'Locked') + '</span></div>';
  }

  function renderTiles(access) {
    const isRegularUser = access.role === 'user';
    const assignedModules = Hope.MODULES.filter((m) => access.canView(m.code));
    const adminItems = Hope.ADMIN_ITEMS.filter((i) => i.roles.includes(access.role));
    const notice = $('moduleAccessNotice');
    $('quickActionsHeading').textContent = isRegularUser ? 'Your modules' : 'Quick Actions';
    if (notice) {
      const needsAccess = isRegularUser && assignedModules.length === 0;
      notice.classList.toggle('hidden', !needsAccess);
      if (needsAccess) {
        $('moduleAccessTitle').textContent = 'No modules assigned yet';
        $('moduleAccessText').textContent =
          'Ask your Admin or Superadmin to open User Management, select your account, choose Rights, enable the modules and actions you need, and save. Refresh this page after they grant access.';
      }
    }

    const modulesToShow = isRegularUser ? assignedModules : Hope.MODULES;
    const html = modulesToShow.map((m) => {
      if (!access.canView(m.code)) return tile(m, 'locked');
      return tile(m, m.built ? 'open' : 'soon');
    });
    adminItems.forEach((i) => html.push(tile(i, 'open')));
    $('quickActions').innerHTML = html.join('');
  }

  async function init() {
    const ctx = await Hope.start({ module: 'DASHBOARD' });
    if (!ctx) return;
    renderWelcome(ctx.access);
    renderUserOverview(ctx.access);
    renderTiles(ctx.access);
    await renderStats(ctx.access);
  }

  init();
})();
