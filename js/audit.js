// Audit Log viewer (Superadmin only). Shows the rows written by the audit
// triggers in db/sprint0_hope_base.sql: one row per add, edit, delete and
// restore, with the record before and after. Row-level security in
// db/sprint1_users_and_rights.sql lets only a Superadmin read audit_log.
(function () {
  const H = Hope;
  const { $, esc } = H;
  const PAGE_SIZE = 100;

  const TABLES = {
    customer: 'Customers', product: 'Products', pricehist: 'Price history',
    employee: 'Employees', job: 'Jobs', department: 'Departments', jobhistory: 'Job history',
    sales: 'Sales', salesdetail: 'Sale lines', payment: 'Payments',
    app_user: 'Accounts', user_permission: 'User rights'
  };
  const ACTIONS = {
    CREATED: { label: 'Created', tone: 'green' },
    EDITED: { label: 'Edited', tone: 'blue' },
    DELETED: { label: 'Deleted', tone: 'red' },
    RESTORED: { label: 'Restored', tone: 'amber' }
  };
  const HIDDEN_FIELDS = ['stamp'];

  const st = { rows: [], more: false, loading: false, search: '', open: new Set(), request: 0 };

  // ---------- helpers ----------
  const when = (ts) => new Date(ts).toLocaleString('en-PH', { year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });

  function nextDay(ymd) {
    const d = new Date(ymd + 'T00:00:00Z');
    d.setUTCDate(d.getUTCDate() + 1);
    return d.toISOString().slice(0, 10);
  }

  function show(value) {
    if (value === null || value === undefined || value === '') return '—';
    if (typeof value === 'boolean') return value ? 'yes' : 'no';
    if (typeof value === 'object') return JSON.stringify(value);
    return String(value);
  }

  // Fields that differ between before and after (all fields for a new record).
  function changes(row) {
    const before = row.old_data || {};
    const after = row.new_data || {};
    const keys = [...new Set([...Object.keys(before), ...Object.keys(after)])]
      .filter((k) => !HIDDEN_FIELDS.includes(k));
    return keys
      .filter((k) => !row.old_data || JSON.stringify(before[k]) !== JSON.stringify(after[k]))
      .map((k) => ({ field: k, before: row.old_data ? before[k] : undefined, after: after[k] }));
  }

  function summary(row) {
    if (row.action === 'CREATED') return 'New record';
    if (row.action === 'DELETED') return 'Marked Inactive';
    if (row.action === 'RESTORED') return 'Marked Active';
    const fields = changes(row).map((c) => c.field);
    return fields.length ? 'Changed ' + fields.join(', ') : 'No visible change';
  }

  function detailHtml(row) {
    const list = changes(row);
    if (!list.length) return '<p class="text-xs text-stone-500">No field changed.</p>';
    return '<table class="text-xs w-full max-w-3xl"><thead class="text-stone-500 text-left"><tr>' +
      '<th class="py-1 pr-4 font-semibold">Field</th>' + (row.old_data ? '<th class="py-1 pr-4 font-semibold">Before</th>' : '') +
      '<th class="py-1 font-semibold">After</th></tr></thead><tbody>' +
      list.map((c) => '<tr class="align-top"><td class="py-1 pr-4 font-mono text-slate-700">' + esc(c.field) + '</td>' +
        (row.old_data ? '<td class="py-1 pr-4 text-red-700 break-all">' + esc(show(c.before)) + '</td>' : '') +
        '<td class="py-1 text-emerald-700 break-all">' + esc(show(c.after)) + '</td></tr>').join('') +
      '</tbody></table>';
  }

  // ---------- data ----------
  // Table, action and dates are filtered by the database (indexed); the
  // search box filters the entries already loaded.
  async function load(more) {
    const request = ++st.request;
    st.loading = true;
    $('loadMoreBtn').disabled = true;
    if (!more) {
      $('auditRows').innerHTML = '<tr><td colspan="7" class="px-4 py-10 text-center text-stone-400">Loading the audit log…</td></tr>';
    }
    const offset = more ? st.rows.length : 0;
    let q = H.sb.from('audit_log')
      .select('id, table_name, row_key, action, changed_by, changed_at, old_data, new_data')
      .order('id', { ascending: false });
    if ($('fTable').value) q = q.eq('table_name', $('fTable').value);
    if ($('fAction').value) q = q.eq('action', $('fAction').value);
    if ($('fFrom').value) q = q.gte('changed_at', $('fFrom').value + 'T00:00:00+08:00');   // Manila days
    if ($('fTo').value) q = q.lt('changed_at', nextDay($('fTo').value) + 'T00:00:00+08:00');
    const { data, error } = await q.range(offset, offset + PAGE_SIZE - 1);
    if (request !== st.request) return;   // a newer filter change won
    st.loading = false;
    $('loadMoreBtn').disabled = false;
    if (error) {
      $('auditRows').innerHTML = '<tr><td colspan="7" class="px-4 py-10 text-center text-red-600">Could not load the audit log: ' +
        esc(H.friendlyError(error)) + '</td></tr>';
      $('auditCount').textContent = '';
      $('loadMoreBtn').classList.add('hidden');
      return;
    }
    st.rows = more ? st.rows.concat(data || []) : (data || []);
    st.more = (data || []).length === PAGE_SIZE;
    if (!more) st.open.clear();
    render();
  }

  // ---------- view ----------
  function render() {
    const q = st.search.toLowerCase();
    const rows = q
      ? st.rows.filter((r) => String(r.row_key || '').toLowerCase().includes(q) || String(r.changed_by || '').toLowerCase().includes(q))
      : st.rows;
    if (!rows.length) {
      $('auditRows').innerHTML = '<tr><td colspan="7" class="px-4 py-10 text-center text-stone-500">No entries match.</td></tr>';
    } else {
      $('auditRows').innerHTML = rows.map((r) => {
        const action = ACTIONS[r.action] || { label: r.action, tone: 'grey' };
        const open = st.open.has(r.id);
        return '<tr class="hover:bg-amber-50/40 align-top">' +
          '<td class="px-4 py-3 whitespace-nowrap text-stone-600">' + esc(when(r.changed_at)) + '</td>' +
          '<td class="px-4 py-3 whitespace-nowrap">' + esc(TABLES[r.table_name] || r.table_name) + '</td>' +
          '<td class="px-4 py-3 whitespace-nowrap font-semibold text-slate-900">' + esc(r.row_key || '—') + '</td>' +
          '<td class="px-4 py-3">' + H.badge(action.label, action.tone) + '</td>' +
          '<td class="px-4 py-3 whitespace-nowrap text-stone-600">' + esc(r.changed_by) + '</td>' +
          '<td class="px-4 py-3 text-stone-600 min-w-[12rem]">' + esc(summary(r)) + '</td>' +
          '<td class="px-4 py-3 text-right"><button type="button" data-id="' + r.id + '" aria-expanded="' + open +
          '" class="px-2.5 py-1 text-xs font-semibold rounded-md border border-stone-300 text-slate-700 hover:bg-stone-50 whitespace-nowrap">' +
          (open ? 'Hide' : 'Details') + '</button></td></tr>' +
          (open ? '<tr class="bg-stone-50/70"><td colspan="7" class="px-4 py-3">' + detailHtml(r) + '</td></tr>' : '');
      }).join('');
    }
    $('auditCount').textContent = 'Showing ' + rows.length + (q ? ' matching' : '') + ' of ' + st.rows.length +
      ' loaded entr' + (st.rows.length === 1 ? 'y' : 'ies') + (st.more ? ' (older entries available)' : '');
    $('loadMoreBtn').classList.toggle('hidden', !st.more);
  }

  function blocker() {
    $('pageContent').innerHTML =
      '<div class="max-w-xl mx-auto mt-10 bg-white border border-brand-cardBorder rounded-xl p-8 text-center shadow-sm space-y-3">' +
      '<h2 class="text-lg font-bold text-slate-900">No access to this page</h2>' +
      '<p class="text-sm text-stone-600 leading-relaxed">Only a Superadmin can read the audit log.</p>' +
      '<a href="dashboard.html" class="inline-block mt-2 px-4 py-2 bg-blue-600 text-white text-sm font-medium rounded-lg hover:bg-blue-700">Back to Dashboard</a></div>';
  }

  async function init() {
    const ctx = await H.start({ module: 'AUDIT', adminOnly: true });
    if (!ctx) return;
    if (!ctx.access.isSuperadmin) return blocker();

    $('fTable').insertAdjacentHTML('beforeend', Object.entries(TABLES)
      .sort((a, b) => a[1].localeCompare(b[1]))
      .map(([value, label]) => '<option value="' + esc(value) + '">' + esc(label) + '</option>').join(''));

    let timer = null;
    $('auditFilters').addEventListener('submit', (e) => e.preventDefault());
    ['fTable', 'fAction', 'fFrom', 'fTo'].forEach((id) => $(id).addEventListener('change', () => load(false)));
    $('fSearch').addEventListener('input', (e) => {
      clearTimeout(timer);
      timer = setTimeout(() => { st.search = e.target.value.trim(); render(); }, 150);
    });
    $('loadMoreBtn').addEventListener('click', () => load(true));
    $('auditRows').addEventListener('click', (e) => {
      const b = e.target.closest('button[data-id]');
      if (!b) return;
      const id = Number(b.dataset.id);
      if (st.open.has(id)) st.open.delete(id); else st.open.add(id);
      render();
    });
    await load(false);
  }

  init();
})();
