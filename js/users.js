// User Management (S1-DEV-05, 06).
//   Admin: sees Users and Admins (never Superadmins); manages Users only:
//          Add User, Edit, Block/Unblock, send password link.
//   Superadmin: manages everyone except their own role and block status;
//          also approves pending sign-ups and designates Admins.
// The database functions in db/sprint1_users_and_rights.sql check all of
// this again, so the buttons here are only a convenience.

(function () {
  const { sb, $, esc } = Hope;

  const STATUS_TABS = [
    { id: 'all', label: 'All' },
    { id: 'pending', label: 'Pending' },
    { id: 'active', label: 'Active' },
    { id: 'blocked', label: 'Blocked' }
  ];

  const state = {
    me: null,           // access of the signed-in admin
    rows: [],
    tab: 'all',
    search: '',
    editing: null       // row being edited, or null when adding
  };

  // ---------- helpers ----------
  const fullName = (r) => [r.first_name, r.last_name].join(' ').trim() || '(no name)';
  const statusOf = (r) => (r.is_blocked ? 'blocked' : r.account_status === 'pending' ? 'pending' : 'active');
  const isMe = (r) => r.id === state.me.id;

  // What the signed-in admin may do to this row (mirrors assert_can_manage()).
  function canManage(r) {
    if (isMe(r)) return false;
    return state.me.isSuperadmin || r.role === 'user';
  }

  function showError(el, message) {
    el.textContent = message;
    el.classList.toggle('hidden', !message);
  }

  // Sends the one-time "set your password" e-mail (index.html?setup=1).
  async function sendPasswordLink(email) {
    const { error } = await sb.auth.signInWithOtp({
      email,
      options: { shouldCreateUser: true, emailRedirectTo: new URL('index.html?setup=1', window.location.href).href }
    });
    return error;
  }

  // ---------- data ----------
  async function loadUsers() {
    const { data, error } = await sb
      .from('app_user')
      .select('id, email, first_name, last_name, role, account_status, is_blocked, stamp')
      .eq('is_deleted', false)
      .order('last_name')
      .order('first_name');
    if (error) {
      $('userRows').innerHTML = '<tr><td colspan="6" class="px-4 py-10 text-center text-red-600">Could not load users: ' +
        esc(Hope.friendlyError(error)) + '</td></tr>';
      return;
    }
    state.rows = data || [];
    render();
  }

  // ---------- list ----------
  function visibleRows() {
    const q = state.search.toLowerCase();
    return state.rows.filter((r) =>
      (state.tab === 'all' || statusOf(r) === state.tab) &&
      (!q || fullName(r).toLowerCase().includes(q) || String(r.email).toLowerCase().includes(q)));
  }

  function renderTabs() {
    const count = (id) => (id === 'all' ? state.rows.length : state.rows.filter((r) => statusOf(r) === id).length);
    $('statusTabs').innerHTML = STATUS_TABS.map((t) => {
      const on = state.tab === t.id;
      return '<button type="button" role="tab" aria-selected="' + on + '" data-tab="' + t.id + '" class="px-3 py-1.5 rounded-md ' +
        (on ? 'bg-blue-600 text-white shadow-sm' : 'text-stone-600 hover:bg-stone-100') + '">' + t.label +
        ' <span class="ml-1 text-xs opacity-80">' + count(t.id) + '</span></button>';
    }).join('');
  }

  function roleBadge(role) {
    const cls = role === 'superadmin' ? 'bg-violet-100 text-violet-700'
      : role === 'admin' ? 'bg-amber-100 text-amber-800' : 'bg-sky-100 text-sky-800';
    return '<span class="px-2 py-0.5 rounded-full text-xs font-semibold ' + cls + '">' + esc(Hope.ROLE_LABELS[role] || role) + '</span>';
  }

  function statusBadge(r) {
    const s = statusOf(r);
    const cls = s === 'blocked' ? 'bg-red-100 text-red-700' : s === 'pending' ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-700';
    const label = s === 'blocked' ? 'Blocked' : s === 'pending' ? 'Pending' : 'Active';
    return '<span class="px-2 py-0.5 rounded-full text-xs font-semibold ' + cls + '">' + label + '</span>';
  }

  function actionButton(action, id, label, tone) {
    const tones = {
      plain: 'border-stone-300 text-slate-700 hover:bg-stone-50',
      blue: 'border-blue-200 text-blue-700 hover:bg-blue-50',
      red: 'border-red-200 text-red-700 hover:bg-red-50',
      green: 'border-emerald-200 text-emerald-700 hover:bg-emerald-50'
    };
    return '<button type="button" data-action="' + action + '" data-id="' + id + '" class="px-2.5 py-1 text-xs font-semibold rounded-md border ' +
      tones[tone || 'plain'] + '">' + label + '</button>';
  }

  function actionsFor(r) {
    if (isMe(r)) {
      return '<span class="text-xs text-stone-400 mr-2">You</span>' + actionButton('edit', r.id, 'Edit');
    }
    if (!canManage(r)) return '<span class="text-stone-400" title="Admins manage Users only">—</span>';

    const b = [];
    if (r.account_status === 'pending') {
      if (state.me.isSuperadmin) b.push(actionButton('approve', r.id, 'Approve', 'green'));
      else b.push('<span class="text-xs text-amber-700 mr-1">Awaiting approval</span>');
    }
    b.push(actionButton('edit', r.id, 'Edit'));
    b.push(r.is_blocked ? actionButton('unblock', r.id, 'Unblock', 'green') : actionButton('block', r.id, 'Block', 'red'));
    if (r.account_status === 'approved' && !r.is_blocked) b.push(actionButton('link', r.id, 'Password link'));
    return '<div class="flex flex-nowrap justify-end gap-1.5">' + b.join('') + '</div>';
  }

  function render() {
    renderTabs();
    const rows = visibleRows();
    if (!rows.length) {
      $('userRows').innerHTML = '<tr><td colspan="6" class="px-4 py-10 text-center text-stone-500">' +
        (state.search || state.tab !== 'all' ? 'No users match.' : 'No users yet.') + '</td></tr>';
    } else {
      $('userRows').innerHTML = rows.map((r) =>
        '<tr class="' + (r.is_blocked ? 'bg-red-50/50' : 'hover:bg-amber-50/40') + '">' +
        '<td class="px-4 py-3 font-medium text-slate-900 whitespace-nowrap">' + esc(fullName(r)) + '</td>' +
        '<td class="px-4 py-3 text-stone-600 whitespace-nowrap">' + esc(r.email) +
        '<div class="2xl:hidden text-[11px] text-stone-400 mt-0.5">' + esc(r.stamp) + '</div></td>' +
        '<td class="px-4 py-3">' + roleBadge(r.role) + '</td>' +
        '<td class="px-4 py-3">' + statusBadge(r) + '</td>' +
        '<td class="hidden 2xl:table-cell px-4 py-3 text-xs text-stone-500 whitespace-nowrap">' + esc(r.stamp) + '</td>' +
        '<td class="px-4 py-3 text-right whitespace-nowrap">' + actionsFor(r) + '</td></tr>').join('');
    }
    $('rowCount').textContent = 'Showing ' + rows.length + ' of ' + state.rows.length + ' accounts';
  }

  // ---------- add / edit ----------
  function openUserForm(row) {
    state.editing = row;
    const adding = !row;
    const me = state.me;
    $('userDialogTitle').textContent = adding ? 'Add User' : 'Edit ' + fullName(row);
    $('fFirst').value = adding ? '' : row.first_name;
    $('fLast').value = adding ? '' : row.last_name;
    $('fEmail').value = adding ? '' : row.email;
    $('fEmail').readOnly = !adding;
    $('emailHint').textContent = adding
      ? 'They get an e-mail with a link to set their password.'
      : 'The e-mail is their sign-in and cannot be changed here.';

    // Only a Superadmin chooses roles, and never their own.
    const roleEditable = me.isSuperadmin && (adding || !isMe(row));
    $('roleField').classList.toggle('hidden', !roleEditable && !adding);
    $('fRole').disabled = !roleEditable;
    $('fRole').value = adding ? 'user' : row.role;
    $('roleHint').textContent = roleEditable ? 'Admins manage Users; a Superadmin manages everyone.' : 'Admins can add Users only.';

    showError($('userFormError'), '');
    Hope.openDialog('userDialog');
  }

  async function saveUser(e) {
    e.preventDefault();
    const first = $('fFirst').value.trim();
    const last = $('fLast').value.trim();
    const email = $('fEmail').value.trim().toLowerCase();
    const role = $('fRole').value;
    const err = $('userFormError');

    if (!first || !last) return showError(err, 'Enter a first and last name.');
    if (!state.editing && !$('fEmail').checkValidity()) return showError(err, 'Enter a valid e-mail address.');

    $('userSaveBtn').disabled = true;
    try {
      if (!state.editing) {
        const { error } = await sb.rpc('admin_add_user', {
          p_email: email, p_first_name: first, p_last_name: last, p_role: state.me.isSuperadmin ? role : 'user'
        });
        if (error) return showError(err, Hope.friendlyError(error));
        Hope.closeDialog('userDialog');
        const mailError = await sendPasswordLink(email);
        if (mailError) {
          Hope.toast('User added, but the set-password e-mail failed: ' + Hope.friendlyError(mailError) +
            ' Use "Password link" to try again.', 'error');
        } else {
          Hope.toast('User added. A set-password link was sent to ' + email + '.');
        }
      } else {
        const row = state.editing;
        if (first !== row.first_name || last !== row.last_name) {
          const { error } = await sb.rpc('admin_update_user', { p_id: row.id, p_first_name: first, p_last_name: last });
          if (error) return showError(err, Hope.friendlyError(error));
        }
        if (!$('fRole').disabled && role !== row.role) {
          const { error } = await sb.rpc('superadmin_set_role', { p_id: row.id, p_role: role });
          if (error) {
            await loadUsers();
            return showError(err, Hope.friendlyError(error));
          }
        }
        Hope.closeDialog('userDialog');
        Hope.toast('Changes saved.');
      }
      await loadUsers();
    } finally {
      $('userSaveBtn').disabled = false;
    }
  }

  // ---------- row actions ----------
  async function onAction(action, row) {
    const name = fullName(row);
    if (action === 'edit') return openUserForm(row);

    if (action === 'approve') {
      const ok = await Hope.confirmAction({ title: 'Approve ' + name + '?', message: 'They will be able to sign in as a User. Give them rights afterwards.', confirmLabel: 'Approve' });
      if (!ok) return;
      const { error } = await sb.rpc('superadmin_approve_user', { p_id: row.id });
      if (error) return Hope.toast(Hope.friendlyError(error), 'error');
      Hope.toast(name + ' approved.');
    } else if (action === 'block' || action === 'unblock') {
      const block = action === 'block';
      const ok = await Hope.confirmAction(block
        ? { title: 'Block ' + name + '?', message: 'They are signed out of every page and cannot sign in until unblocked.', confirmLabel: 'Block', danger: true }
        : { title: 'Unblock ' + name + '?', message: 'They will be able to sign in again with their current rights.', confirmLabel: 'Unblock' });
      if (!ok) return;
      const { error } = await sb.rpc('admin_set_blocked', { p_id: row.id, p_blocked: block });
      if (error) return Hope.toast(Hope.friendlyError(error), 'error');
      Hope.toast(name + (block ? ' blocked.' : ' unblocked.'));
    } else if (action === 'link') {
      const ok = await Hope.confirmAction({ title: 'Send a password link?', message: 'An e-mail goes to ' + row.email + ' with a one-time link to set a new password.', confirmLabel: 'Send' });
      if (!ok) return;
      const error = await sendPasswordLink(row.email);
      if (error) return Hope.toast('Could not send the link: ' + Hope.friendlyError(error), 'error');
      return Hope.toast('Link sent to ' + row.email + '.');
    }
    await loadUsers();
  }

  // ---------- start ----------
  function wireEvents() {
    $('searchInput').addEventListener('input', (e) => { state.search = e.target.value.trim(); render(); });
    $('statusTabs').addEventListener('click', (e) => {
      const b = e.target.closest('[data-tab]');
      if (b) { state.tab = b.dataset.tab; render(); }
    });
    $('userRows').addEventListener('click', (e) => {
      const b = e.target.closest('[data-action]');
      if (!b) return;
      const row = state.rows.find((r) => String(r.id) === b.dataset.id);
      if (row) onAction(b.dataset.action, row);
    });
    $('addUserBtn').addEventListener('click', () => openUserForm(null));
    $('userForm').addEventListener('submit', saveUser);
    document.querySelectorAll('[data-dialog] [data-close]').forEach((b) =>
      b.addEventListener('click', () => Hope.closeDialog(b.closest('[data-dialog]').id)));
  }

  async function init() {
    const ctx = await Hope.start({ module: 'USERS', adminOnly: true });
    if (!ctx) return;
    state.me = ctx.access;
    $('scopeNote').textContent = state.me.isSuperadmin
      ? 'As Superadmin you manage every account, approve new sign-ups and assign roles.'
      : 'As Admin you manage Users. Admin rows are read-only and Superadmin accounts are hidden.';
    wireEvents();
    await loadUsers();
  }

  init();
})();
