// Hope, Inc. ERP - shared building blocks for the module pages.
//
// Load after js/app-shell.js:
//   <script src="js/app-shell.js"></script>
//   <script src="js/crud.js"></script>
//   <script src="js/products.js"></script>
//
//   Hope.listView()     list -> search -> add -> edit -> delete -> restore (guide 3.3):
//                       Admins get Active / Inactive / All tabs, the Status and
//                       Stamp columns and shaded deleted rows; Users see active
//                       rows only, without Status and Stamp (guide 2.3).
//   Hope.formDialog()   an Add / Edit form built from a list of fields
//   Hope.panelDialog()  a large dialog that holds a child list (price history ...)
//   Hope.tabStrip()     section tabs (HR: Employees / Jobs / Departments)
//   Hope.rowActions()   the usual row buttons, filtered by the user's rights
//   Hope.setDeleted()   confirm, then soft-delete or restore through an RPC
//   Hope.rpc(), Hope.selectAll(), Hope.suggestCode(), Hope.fmt
//
// The page decides which buttons to show from the user's rights; the
// database functions check the same rights again (hiding is a courtesy).

(function () {
  const H = window.Hope;
  const { $, esc } = H;

  // ---------- formatting ----------
  const MONEY = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });
  const blank = (v) => v === null || v === undefined || v === '';
  const fmt = {
    money: (v) => (blank(v) ? '—' : MONEY.format(Number(v))),
    num: (v) => (blank(v) ? '—' : Number(v).toLocaleString('en-US', { maximumFractionDigits: 2 })),
    date: (v) => (blank(v) ? '—' : esc(String(v).slice(0, 10))),
    text: (v) => (blank(v) ? '—' : esc(v)),
    codeName: (code, name) => (blank(code) ? '—' : esc(code) + (blank(name) ? '' : ' — ' + esc(name))),
    today() {
      const d = new Date();
      return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
    }
  };
  const cap = (s) => String(s).charAt(0).toUpperCase() + String(s).slice(1);

  // ---------- small pieces ----------
  const TONES = {
    green: 'bg-emerald-100 text-emerald-700', red: 'bg-red-100 text-red-700',
    amber: 'bg-amber-100 text-amber-800', blue: 'bg-sky-100 text-sky-800',
    violet: 'bg-violet-100 text-violet-700', grey: 'bg-stone-100 text-stone-600'
  };
  function badge(text, tone) {
    return '<span class="px-2 py-0.5 rounded-full text-xs font-semibold whitespace-nowrap ' +
      (TONES[tone] || TONES.grey) + '">' + esc(text) + '</span>';
  }
  const statusBadge = (row) => (row.is_deleted ? badge('Inactive', 'red') : badge('Active', 'green'));

  const BUTTON_TONES = {
    plain: 'border-stone-300 text-slate-700 hover:bg-stone-50',
    blue: 'border-blue-200 text-blue-700 hover:bg-blue-50',
    red: 'border-red-200 text-red-700 hover:bg-red-50',
    green: 'border-emerald-200 text-emerald-700 hover:bg-emerald-50'
  };
  const ICON_PATHS = {
    search: 'M21 21l-4.35-4.35M17 11A6 6 0 115 11a6 6 0 0112 0z',
    plus: 'M12 4v16m8-8H4',
    close: 'M6 18L18 6M6 6l12 12'
  };
  const svg = (name, cls) => '<svg class="' + cls + '" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">' +
    '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="' + ICON_PATHS[name] + '"/></svg>';
  const CLOSE_BUTTON = '<button type="button" data-close class="text-slate-400 hover:text-slate-600 p-1 rounded-lg" aria-label="Close">' +
    svg('close', 'w-5 h-5') + '</button>';

  // ---------- data ----------
  async function rpc(name, args) {
    const { data, error } = await H.sb.rpc(name, args || {});
    if (error) throw error;
    return data;
  }

  // Rows of a table the user may read (row-level security filters them).
  async function selectAll(table, columns, order) {
    let q = H.sb.from(table).select(columns || '*');
    [].concat(order || []).forEach((col) => { q = q.order(col); });
    const { data, error } = await q;
    if (error) throw error;
    return data || [];
  }

  // The code the next Add will get ('P-006'); '' if it cannot be worked out.
  async function suggestCode(entity) {
    try { return (await rpc('suggest_code', { p_entity: entity })) || ''; } catch (e) { return ''; }
  }

  // ---------- row buttons ----------
  // Deleted row: Restore (Admins with the delete right). Active row: the
  // extra buttons the user may use, then Edit and Delete.
  //   Hope.rowActions(row, access, { edit: 'PRODUCT_EDIT', del: 'PRODUCT_DELETE',
  //                                  extra: [{ id: 'prices', label: 'Prices', tone: 'blue' }] })
  // An extra button may carry right: 'CODE' to require that right.
  function rowActions(row, access, { edit, del, extra = [] } = {}) {
    if (row.is_deleted) {
      return access.isAdmin && del && access.can(del) ? [{ id: 'restore', label: 'Restore', tone: 'green' }] : [];
    }
    const list = extra.filter((b) => !b.right || access.can(b.right));
    if (edit && access.can(edit)) list.push({ id: 'edit', label: 'Edit', tone: 'plain' });
    if (del && access.can(del)) list.push({ id: 'delete', label: 'Delete', tone: 'red' });
    return list;
  }

  // ---------- list view ----------
  // cfg = {
  //   mount: element or id, access (from Hope.start), noun: 'product', plural: 'products',
  //   key: (row) => unique string,
  //   columns: [{ label, cell: (row) => html (escape your values!), align: 'right', className, nowrap }],
  //   load: async () => rows (throw on error),
  //   searchText: (row) => [values to search]  (search: false hides the box),
  //   searchPlaceholder, emptyText,
  //   addLabel, canAdd, onAdd: () => {},
  //   actions: (row) => [{ id, label, tone }],  onAction: (id, row) => {},
  //   footer: (allRows) => html   (shown under the table, e.g. a total)
  // }
  // Returns { reload(), render(), rows(), find(key), el }.
  function listView(cfg) {
    const root = typeof cfg.mount === 'string' ? $(cfg.mount) : cfg.mount;
    const admin = Boolean(cfg.access && cfg.access.isAdmin);
    const noun = cfg.noun || 'record';
    const plural = cfg.plural || noun + 's';
    const st = { rows: [], tab: 'active', search: '', loaded: false };
    const span = cfg.columns.length + (admin ? 2 : 0) + 1;
    const searchOn = cfg.search !== false;

    root.innerHTML =
      '<div class="space-y-3">' +
      '<div class="flex flex-col lg:flex-row lg:items-center gap-3">' +
      (admin ? '<div data-role="tabs" class="inline-flex flex-wrap self-start rounded-lg border border-stone-200 bg-white p-1 text-sm font-medium" role="tablist" aria-label="' +
        esc(cap(plural)) + ' by status"></div>' : '') +
      (searchOn ? '<label class="relative flex-1"><span class="sr-only">Search ' + esc(plural) + '</span>' +
        svg('search', 'w-4 h-4 text-stone-400 absolute left-3 top-1/2 -translate-y-1/2') +
        '<input data-role="search" type="search" autocomplete="off" placeholder="' + esc(cfg.searchPlaceholder || 'Search ' + plural) +
        '" class="w-full pl-9 pr-3 py-2.5 rounded-lg border border-stone-200 bg-white text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"></label>'
        : '<div class="flex-1"></div>') +
      (cfg.canAdd ? '<button type="button" data-role="add" class="inline-flex items-center justify-center gap-2 px-4 py-2.5 bg-blue-600 hover:bg-blue-700 text-white text-sm font-semibold rounded-lg shadow-sm whitespace-nowrap">' +
        svg('plus', 'w-4 h-4') + esc(cfg.addLabel || 'Add ' + cap(noun)) + '</button>' : '') +
      '</div>' +
      '<div class="bg-brand-cardBg border border-brand-cardBorder rounded-xl shadow-sm overflow-hidden">' +
      '<div class="overflow-x-auto"><table class="min-w-full text-sm">' +
      '<thead class="bg-stone-50 text-left text-xs font-semibold text-stone-500 uppercase tracking-wider"><tr>' +
      cfg.columns.map((c) => '<th scope="col" class="px-4 py-3 whitespace-nowrap' + (c.align === 'right' ? ' text-right' : '') + '">' + esc(c.label) + '</th>').join('') +
      (admin ? '<th scope="col" class="px-4 py-3">Status</th><th scope="col" class="px-4 py-3">Stamp</th>' : '') +
      '<th scope="col" class="px-4 py-3 text-right">Actions</th></tr></thead>' +
      '<tbody data-role="rows" class="divide-y divide-stone-100"></tbody></table></div>' +
      '<div class="flex flex-wrap items-center justify-between gap-2 px-4 py-3 border-t border-stone-100">' +
      '<p data-role="count" class="text-xs text-stone-500"></p><div data-role="footer" class="text-sm text-slate-900"></div></div>' +
      '</div></div>';

    const part = (role) => root.querySelector('[data-role="' + role + '"]');
    const message = (html, cls) => { part('rows').innerHTML = '<tr><td colspan="' + span + '" class="px-4 py-10 text-center ' + (cls || 'text-stone-500') + '">' + html + '</td></tr>'; };

    function visible() {
      const q = st.search.toLowerCase();
      return st.rows.filter((r) => {
        const del = Boolean(r.is_deleted);
        if (!admin && del) return false;
        if (admin && st.tab !== 'all' && (st.tab === 'active') === del) return false;
        if (!q) return true;
        const values = cfg.searchText ? cfg.searchText(r) : Object.values(r);
        return values.some((v) => !blank(v) && String(v).toLowerCase().includes(q));
      });
    }

    function renderTabs() {
      const tabs = part('tabs');
      if (!tabs) return;
      const n = (id) => st.rows.filter((r) => (id === 'all' ? true : id === 'active' ? !r.is_deleted : r.is_deleted)).length;
      tabs.innerHTML = [['active', 'Active'], ['inactive', 'Inactive'], ['all', 'All']].map(([id, label]) => {
        const on = st.tab === id;
        return '<button type="button" role="tab" aria-selected="' + on + '" data-tab="' + id + '" class="px-3 py-1.5 rounded-md ' +
          (on ? 'bg-blue-600 text-white shadow-sm' : 'text-stone-600 hover:bg-stone-100') + '">' + label +
          ' <span class="ml-1 text-xs opacity-80">(' + n(id) + ')</span></button>';
      }).join('');
    }

    function actionsCell(r) {
      const list = cfg.actions ? cfg.actions(r) : [];
      if (!list.length) return '<span class="text-xs text-stone-400">—</span>';
      const key = esc(cfg.key(r));
      return '<div class="flex flex-nowrap justify-end gap-1.5">' + list.map((b) =>
        '<button type="button" data-action="' + esc(b.id) + '" data-key="' + key + '" class="px-2.5 py-1 text-xs font-semibold rounded-md border whitespace-nowrap ' +
        (BUTTON_TONES[b.tone] || BUTTON_TONES.plain) + '">' + esc(b.label) + '</button>').join('') + '</div>';
    }

    function render() {
      renderTabs();
      if (!st.loaded) return;
      const rows = visible();
      if (!rows.length) {
        message(st.search || (admin && st.tab !== 'active') ? 'No ' + esc(plural) + ' match.' : esc(cfg.emptyText || 'No ' + plural + ' yet.'));
      } else {
        part('rows').innerHTML = rows.map((r) =>
          '<tr class="' + (r.is_deleted ? 'bg-red-50/40 text-stone-500' : 'hover:bg-amber-50/40') + '">' +
          cfg.columns.map((c) => '<td class="px-4 py-3 align-top' + (c.align === 'right' ? ' text-right' : '') +
            (c.nowrap === false ? '' : ' whitespace-nowrap') + (c.className ? ' ' + c.className : '') + '">' + c.cell(r) + '</td>').join('') +
          (admin ? '<td class="px-4 py-3 align-top">' + statusBadge(r) + '</td>' +
            '<td class="px-4 py-3 align-top text-xs text-stone-500 min-w-[11rem]">' + fmt.text(r.stamp) + '</td>' : '') +
          '<td class="px-4 py-3 align-top text-right whitespace-nowrap">' + actionsCell(r) + '</td></tr>').join('');
      }
      const shown = rows.length;
      const total = admin ? st.rows.length : st.rows.filter((r) => !r.is_deleted).length;
      part('count').textContent = 'Showing ' + shown + ' of ' + total + ' ' + (total === 1 ? noun : plural);
      part('footer').innerHTML = cfg.footer ? cfg.footer(st.rows) : '';
    }

    async function reload() {
      if (!st.loaded) message('Loading ' + esc(plural) + '…', 'text-stone-400');
      try {
        st.rows = (await cfg.load()) || [];
        st.loaded = true;
        render();
      } catch (error) {
        st.loaded = false;
        console.error('Loading ' + plural + ' failed:', error);
        message('Could not load ' + esc(plural) + ': ' + esc(H.friendlyError(error)) +
          ' <button type="button" data-role="retry" class="ml-2 underline font-medium">Try again</button>', 'text-red-600');
        part('count').textContent = '';
      }
    }

    root.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-tab]');
      if (tab && root.contains(tab)) { st.tab = tab.dataset.tab; render(); return; }
      if (e.target.closest('[data-role="add"]')) { if (cfg.onAdd) cfg.onAdd(); return; }
      if (e.target.closest('[data-role="retry"]')) { reload(); return; }
      const btn = e.target.closest('[data-action]');
      if (btn && root.contains(btn)) {
        const row = st.rows.find((r) => String(cfg.key(r)) === btn.dataset.key);
        if (row && cfg.onAction) cfg.onAction(btn.dataset.action, row);
      }
    });
    if (searchOn) {
      part('search').addEventListener('input', (e) => { st.search = e.target.value.trim(); render(); });
    }
    renderTabs();

    return {
      el: root,
      reload,
      render,
      rows: () => st.rows,
      find: (key) => st.rows.find((r) => String(cfg.key(r)) === String(key))
    };
  }

  // ---------- form dialog ----------
  // spec = {
  //   title, subtitle, submitLabel: 'Save',
  //   fields: [{ name, label, type: 'text'|'number'|'date'|'select'|'textarea', value,
  //              required, readOnly, maxlength, min, max, step, placeholder, hint,
  //              options: [{ value, label }], emptyOption: 'Choose…', suggestions: ['pcs', ...],
  //              half: true (two fields per row) }],
  //   validate: (values) => message or '',          // optional extra checks
  //   onSubmit: async (values) => message or ''     // return a message to keep the form open
  // }
  // values: trimmed strings; number fields become numbers (or null when empty).
  // Resolves true when saved, false when cancelled.
  let formEl = null;

  function fieldHtml(f) {
    const id = 'hf_' + f.name;
    const attrs = [
      'id="' + id + '"', 'name="' + esc(f.name) + '"',
      f.required ? 'required' : '', f.readOnly ? (f.type === 'select' ? 'disabled' : 'readonly') : '',
      blank(f.maxlength) ? '' : 'maxlength="' + f.maxlength + '"',
      blank(f.min) ? '' : 'min="' + esc(f.min) + '"', blank(f.max) ? '' : 'max="' + esc(f.max) + '"',
      blank(f.step) ? '' : 'step="' + esc(f.step) + '"',
      f.placeholder ? 'placeholder="' + esc(f.placeholder) + '"' : '',
      f.suggestions ? 'list="' + id + '_list"' : '',
      'autocomplete="off"',
      'class="mt-1 w-full px-3 py-2 rounded-lg border border-stone-300 bg-white text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 read-only:bg-stone-100 read-only:text-stone-500 disabled:bg-stone-100 disabled:text-stone-500"'
    ].filter(Boolean).join(' ');
    let control;
    if (f.type === 'select') {
      control = '<select ' + attrs + '>' + (f.emptyOption ? '<option value="">' + esc(f.emptyOption) + '</option>' : '') +
        (f.options || []).map((o) => '<option value="' + esc(o.value) + '">' + esc(o.label) + '</option>').join('') + '</select>';
    } else if (f.type === 'textarea') {
      control = '<textarea rows="3" ' + attrs + '></textarea>';
    } else {
      control = '<input type="' + esc(f.type || 'text') + '" ' + attrs + '>';
    }
    if (f.suggestions) {
      control += '<datalist id="' + id + '_list">' + f.suggestions.map((s) => '<option value="' + esc(s) + '"></option>').join('') + '</datalist>';
    }
    return '<label class="block text-sm' + (f.half ? '' : ' sm:col-span-2') + '">' +
      '<span class="font-medium text-slate-700">' + esc(f.label) + (f.required && !f.readOnly ? ' <span class="text-red-600" aria-hidden="true">*</span>' : '') + '</span>' +
      control + (f.hint ? '<span class="block mt-1 text-xs text-stone-500">' + esc(f.hint) + '</span>' : '') + '</label>';
  }

  function formDialog(spec) {
    if (!formEl) {
      formEl = document.createElement('div');
      formEl.id = 'hopeFormDialog';
      formEl.dataset.dialog = '';
      formEl.className = 'fixed inset-0 bg-slate-900/60 z-[65] hidden items-center justify-center p-4';
      formEl.setAttribute('role', 'dialog');
      formEl.setAttribute('aria-modal', 'true');
      formEl.setAttribute('aria-labelledby', 'hopeFormTitle');
      formEl.innerHTML =
        '<form novalidate class="bg-white rounded-2xl w-full max-w-lg max-h-[90vh] flex flex-col shadow-2xl">' +
        '<div class="flex items-start justify-between gap-3 border-b px-6 py-4"><div>' +
        '<h2 id="hopeFormTitle" class="text-lg font-bold text-slate-900"></h2><p data-role="subtitle" class="text-xs text-stone-500"></p></div>' +
        CLOSE_BUTTON + '</div>' +
        '<div data-role="fields" class="px-6 py-4 grid grid-cols-1 sm:grid-cols-2 gap-4 overflow-y-auto"></div>' +
        '<p data-role="error" class="hidden mx-6 mb-3 text-sm text-red-700 bg-red-50 border border-red-200 rounded-lg px-3 py-2" role="alert"></p>' +
        '<div class="flex justify-end gap-2 border-t px-6 py-4">' +
        '<button type="button" data-close class="px-4 py-2 text-sm font-medium rounded-lg border border-slate-300 text-slate-700 hover:bg-slate-50">Cancel</button>' +
        '<button type="submit" data-role="submit" class="px-4 py-2 text-sm font-medium rounded-lg bg-blue-600 hover:bg-blue-700 text-white disabled:opacity-60">Save</button>' +
        '</div></form>';
      document.body.appendChild(formEl);
      formEl.querySelectorAll('[data-close]').forEach((b) => b.addEventListener('click', () => H.closeDialog(formEl.id)));
    }
    H.closeDialog(formEl.id);   // never two forms at once

    const form = formEl.querySelector('form');
    const errorBox = formEl.querySelector('[data-role="error"]');
    const submit = formEl.querySelector('[data-role="submit"]');
    const showError = (msg) => { errorBox.textContent = msg || ''; errorBox.classList.toggle('hidden', !msg); };

    formEl.querySelector('#hopeFormTitle').textContent = spec.title || '';
    formEl.querySelector('[data-role="subtitle"]').textContent = spec.subtitle || '';
    formEl.querySelector('[data-role="fields"]').innerHTML = spec.fields.map(fieldHtml).join('');
    submit.textContent = spec.submitLabel || 'Save';
    submit.disabled = false;
    showError('');
    spec.fields.forEach((f) => {
      const input = form.elements.namedItem(f.name);
      if (input && !blank(f.value)) input.value = String(f.value);
    });

    return new Promise((resolve) => {
      let saved = false;
      form.onsubmit = async (e) => {
        e.preventDefault();
        const values = {};
        for (const f of spec.fields) {
          const input = form.elements.namedItem(f.name);
          if (!input) continue;
          if (input.tagName !== 'SELECT' && typeof input.value === 'string' && f.type !== 'date' && f.type !== 'number') {
            input.value = input.value.trim();
          }
          if (!f.readOnly && !input.checkValidity()) {
            showError(f.label + ': ' + input.validationMessage);
            input.focus();
            return;
          }
          const raw = String(input.value).trim();
          values[f.name] = f.type === 'number' ? (raw === '' ? null : Number(raw)) : raw;
        }
        const problem = spec.validate ? spec.validate(values) : '';
        if (problem) { showError(problem); return; }
        submit.disabled = true;
        showError('');
        try {
          const msg = await spec.onSubmit(values);
          if (msg) { showError(msg); return; }
          saved = true;
          H.closeDialog(formEl.id);
        } catch (error) {
          console.error(error);
          showError(H.friendlyError(error));
        } finally {
          submit.disabled = false;
        }
      };
      const onClose = () => {
        formEl.removeEventListener('dialogclose', onClose);
        form.onsubmit = null;
        resolve(saved);
      };
      formEl.addEventListener('dialogclose', onClose);
      H.openDialog(formEl.id);
    });
  }

  // ---------- panel dialog (child lists) ----------
  // const panel = Hope.panelDialog('priceDialog');
  // panel.open('Price History — P-003', 'Lubricant Oil 5L · Unit: can');
  // Hope.listView({ mount: panel.body, ... });
  function panelDialog(id, { width = 'max-w-4xl' } = {}) {
    let el = $(id);
    if (!el) {
      el = document.createElement('div');
      el.id = id;
      el.dataset.dialog = '';
      el.className = 'fixed inset-0 bg-slate-900/60 z-[60] hidden items-center justify-center p-4';
      el.setAttribute('role', 'dialog');
      el.setAttribute('aria-modal', 'true');
      el.setAttribute('aria-labelledby', id + 'Title');
      el.innerHTML =
        '<div class="bg-white rounded-2xl w-full ' + width + ' max-h-[90vh] flex flex-col shadow-2xl">' +
        '<div class="flex items-start justify-between gap-3 border-b px-6 py-4"><div>' +
        '<h2 id="' + id + 'Title" class="text-lg font-bold text-slate-900"></h2><p data-role="subtitle" class="text-xs text-stone-500"></p></div>' +
        CLOSE_BUTTON + '</div>' +
        '<div data-role="body" class="px-6 py-4 overflow-y-auto space-y-4"></div></div>';
      document.body.appendChild(el);
      el.querySelector('[data-close]').addEventListener('click', () => H.closeDialog(id));
    }
    const setTitle = (title, subtitle) => {
      el.querySelector('#' + id + 'Title').textContent = title || '';
      el.querySelector('[data-role="subtitle"]').textContent = subtitle || '';
    };
    return {
      el,
      body: el.querySelector('[data-role="body"]'),
      setTitle,
      open(title, subtitle) { setTitle(title, subtitle); H.openDialog(id); },
      close() { H.closeDialog(id); },
      isOpen: () => !el.classList.contains('hidden')
    };
  }

  // ---------- section tabs ----------
  // Hope.tabStrip(mount, [{ id, label }], (id) => show(id), { label: 'HR sections', initial: 'employees' })
  function tabStrip(mount, items, onSelect, { label = 'Sections', initial } = {}) {
    const root = typeof mount === 'string' ? $(mount) : mount;
    let current = initial || (items[0] && items[0].id);
    function draw() {
      root.innerHTML = '<div class="inline-flex flex-wrap gap-1 rounded-lg border border-stone-200 bg-white p-1 text-sm font-medium" role="tablist" aria-label="' + esc(label) + '">' +
        items.map((t) => {
          const on = t.id === current;
          return '<button type="button" role="tab" aria-selected="' + on + '" data-section="' + esc(t.id) + '" class="px-3 py-1.5 rounded-md ' +
            (on ? 'bg-amber-100 text-slate-900 shadow-sm' : 'text-stone-600 hover:bg-stone-100') + '">' + esc(t.label) + '</button>';
        }).join('') + '</div>';
    }
    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-section]');
      if (!b || b.dataset.section === current) return;
      current = b.dataset.section;
      draw();
      onSelect(current);
    });
    draw();
    return {
      select(id) { current = id; draw(); onSelect(id); },
      current: () => current
    };
  }

  // ---------- soft delete / restore ----------
  // await Hope.setDeleted({ noun: 'product', name: 'P-003 Lubricant Oil 5L', deleted: true,
  //                         rpc: 'product_set_deleted', args: { p_prodcode: 'P-003' } })
  async function setDeleted({ noun, name, deleted, rpc: fn, args, note }) {
    const ok = await H.confirmAction(deleted
      ? { title: 'Delete ' + name + '?', message: 'This ' + noun + ' will be marked Inactive. ' + (note || 'Its history is kept, and an Admin can restore it.'), confirmLabel: 'Delete', danger: true }
      : { title: 'Restore ' + name + '?', message: 'This ' + noun + ' will be marked Active again.', confirmLabel: 'Restore' });
    if (!ok) return false;
    const { error } = await H.sb.rpc(fn, Object.assign({}, args, { p_deleted: deleted }));
    if (error) {
      H.toast(H.friendlyError(error), 'error');
      return false;
    }
    H.toast(cap(noun) + (deleted ? ' deleted.' : ' restored.'));
    return true;
  }

  Object.assign(H, { fmt, badge, statusBadge, rpc, selectAll, suggestCode, rowActions, listView, formDialog, panelDialog, tabStrip, setDeleted });
})();
