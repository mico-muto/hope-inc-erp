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

  function renderWelcome(access) {
    $('welcomeHeading').textContent = 'Welcome back' + (access.firstName ? ', ' + access.firstName : '') + '!';
    $('welcomeSubtext').textContent = WELCOME[access.role] || '';
  }

  async function renderStats(access) {
    const cards = STATS.filter((s) => access.canView(s.module));
    if (!cards.length) {
      $('statCards').classList.add('hidden');
      return;
    }
    $('statCards').innerHTML = cards.map((s) =>
      '<div class="bg-brand-cardBg border border-brand-cardBorder rounded-xl p-5 shadow-sm">' +
      '<p class="text-xs font-semibold text-stone-500 uppercase tracking-wider">' + esc(s.label) + '</p>' +
      '<p class="text-3xl font-extrabold text-slate-900 tracking-tight mt-1" id="stat-' + s.key + '">…</p></div>').join('');

    const { data, error } = await sb.rpc('dashboard_stats');
    cards.forEach((s) => {
      const value = error || !data ? null : data[s.key];
      $('stat-' + s.key).textContent = value == null ? '–'
        : s.money ? MONEY.format(Number(value)) : Number(value).toLocaleString('en-US');
    });
    if (error) console.error('dashboard_stats() failed:', error);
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
    const hasModuleAccess = Hope.MODULES.some((m) => access.canView(m.code));
    const notice = $('moduleAccessNotice');
    if (notice) {
      notice.classList.toggle('hidden', hasModuleAccess);
      if (!hasModuleAccess) {
        notice.textContent =
          'No modules are assigned to your account yet. Ask a Superadmin to open User Management, choose your account, select Rights, enable the modules and actions you need, and save. If this is the first setup, follow the initial Superadmin setup steps in README.md.';
      }
    }

    const html = Hope.MODULES.map((m) => {
      if (!access.canView(m.code)) return tile(m, 'locked');
      return tile(m, m.built ? 'open' : 'soon');
    });
    Hope.ADMIN_ITEMS
      .filter((i) => i.roles.includes(access.role))
      .forEach((i) => html.push(tile(i, 'open')));
    $('quickActions').innerHTML = html.join('');
  }

  async function init() {
    const ctx = await Hope.start({ module: 'DASHBOARD' });
    if (!ctx) return;
    renderWelcome(ctx.access);
    renderTiles(ctx.access);
    await renderStats(ctx.access);
  }

  init();
})();
