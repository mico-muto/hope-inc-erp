// Sales headers, priced detail lines, and receipts/payments.
(function () {
  const H = Hope;
  const { $, esc, fmt } = H;
  const MONEY = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });
  let access;
  let list;
  let panel;
  let options;
  let currentSale;

  const optionRows = (rows, code, name) => rows.map((r) => ({
    value: r[code],
    label: r[code] + ' — ' + (name === 'employee' ? r.firstname + ' ' + r.lastname : r[name])
  }));
  const amount = (v) => Number(v || 0);

  async function loadOptions() {
    if (options) return options;
    const { data, error } = await H.sb.rpc('sales_options');
    if (error) throw error;
    options = data;
    return options;
  }

  async function saleForm(row) {
    const adding = !row;
    const data = await loadOptions();
    const code = adding ? await H.suggestCode('sale') : row.transno;
    await H.formDialog({
      title: adding ? 'Add Sale' : 'Edit Sale — ' + row.transno,
      fields: [
        { name: 'transno', label: 'Transaction No.', value: code, readOnly: !adding, maxlength: 10, half: true },
        { name: 'salesdate', label: 'Sales date', type: 'date', value: row && row.salesdate, required: true, half: true },
        { name: 'custno', label: 'Customer', type: 'select', value: row && row.custno, required: true,
          emptyOption: 'Choose a customer', options: optionRows(data.customers, 'custno', 'custname') },
        { name: 'empno', label: 'Sales employee', type: 'select', value: row && row.empno, required: true,
          emptyOption: 'Choose an employee', options: optionRows(data.employees, 'empno', 'employee') }
      ],
      async onSubmit(v) {
        const { data: result, error } = await H.sb.rpc(adding ? 'sale_add' : 'sale_update', {
          p_transno: adding ? v.transno || null : row.transno,
          p_salesdate: v.salesdate, p_custno: v.custno, p_empno: v.empno
        });
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Sale ' + result + ' added. Add products from its details.' : 'Sale updated.');
        await list.reload();
        return '';
      }
    });
  }

  async function lineForm(line) {
    const adding = !line;
    const data = await loadOptions();
    await H.formDialog({
      title: adding ? 'Add Product Line' : 'Edit Product Line',
      subtitle: currentSale.transno + ' · Price is based on the sale date.',
      fields: [
        { name: 'prodcode', label: 'Product', type: 'select', value: line && line.prodcode,
          required: true, readOnly: !adding, emptyOption: 'Choose a product',
          options: optionRows(data.products, 'prodcode', 'description') },
        { name: 'quantity', label: 'Quantity', type: 'number', value: line && line.quantity,
          min: 0.01, step: '0.01', required: true }
      ],
      async onSubmit(v) {
        const { error } = await H.sb.rpc(adding ? 'sale_detail_add' : 'sale_detail_update', {
          p_transno: currentSale.transno, p_prodcode: adding ? v.prodcode : line.prodcode, p_quantity: v.quantity
        });
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Product added to sale.' : 'Sale line updated.');
        await showSale(currentSale);
        return '';
      }
    });
  }

  async function paymentForm(balance) {
    if (balance <= 0) {
      H.toast('This sale has no outstanding balance.', 'error');
      return;
    }
    const code = await H.suggestCode('payment');
    await H.formDialog({
      title: 'Record Payment',
      subtitle: currentSale.transno + ' · Outstanding: ' + MONEY.format(balance),
      fields: [
        { name: 'orno', label: 'Official receipt No.', value: code, maxlength: 12, half: true },
        { name: 'paydate', label: 'Payment date', type: 'date', value: fmt.today(), required: true, half: true },
        { name: 'amount', label: 'Amount', type: 'number', min: 0.01, max: balance.toFixed(2), step: '0.01', required: true }
      ],
      async onSubmit(v) {
        const { data, error } = await H.sb.rpc('payment_add', {
          p_orno: v.orno || null, p_paydate: v.paydate, p_amount: v.amount, p_transno: currentSale.transno
        });
        if (error) return H.friendlyError(error);
        H.toast('Payment ' + data + ' recorded.');
        await showSale(currentSale);
        return '';
      }
    });
  }

  function button(action, label, tone) {
    const styles = {
      blue: 'border-blue-200 text-blue-700 hover:bg-blue-50',
      green: 'border-emerald-200 text-emerald-700 hover:bg-emerald-50',
      red: 'border-red-200 text-red-700 hover:bg-red-50',
      plain: 'border-stone-300 text-slate-700 hover:bg-stone-50'
    };
    return '<button type="button" data-detail-action="' + action + '" class="px-2.5 py-1 text-xs font-semibold rounded-md border whitespace-nowrap ' +
      styles[tone] + '">' + label + '</button>';
  }

  function drawDetail(data) {
    const sale = data.sale;
    const activeLines = data.lines.filter((r) => !r.is_deleted);
    const total = activeLines.reduce((sum, r) => sum + Math.round(amount(r.linetotal) * 100), 0) / 100;
    const paid = data.payments.filter((r) => !r.is_deleted)
      .reduce((sum, r) => sum + Math.round(amount(r.amount) * 100), 0) / 100;
    const balance = Math.max(0, total - paid);
    const canManageLines = access.can('SALEDETAIL_ADD') || access.can('SALEDETAIL_EDIT') || access.can('SALEDETAIL_DELETE');
    const lineRows = data.lines.map((r) => {
      let actions = '';
      if (r.is_deleted && access.isAdmin && access.can('SALEDETAIL_DELETE')) actions = button('restore-line:' + r.prodcode, 'Restore', 'green');
      else if (!r.is_deleted) {
        if (access.can('SALEDETAIL_EDIT')) actions += button('edit-line:' + r.prodcode, 'Edit', 'plain');
        if (access.can('SALEDETAIL_DELETE')) actions += button('delete-line:' + r.prodcode, 'Delete', 'red');
      }
      return '<tr class="' + (r.is_deleted ? 'bg-red-50/40 text-stone-500' : '') + '">' +
        '<td class="px-3 py-2">' + esc(r.prodcode + ' — ' + r.description) + '</td>' +
        '<td class="px-3 py-2 text-right">' + fmt.num(r.quantity) + ' ' + esc(r.unit) + '</td>' +
        '<td class="px-3 py-2 text-right">' + fmt.money(r.unitprice) + '</td>' +
        '<td class="px-3 py-2 text-right">' + fmt.money(r.linetotal) + '</td>' +
        (access.isAdmin ? '<td class="px-3 py-2">' + (r.is_deleted ? 'Inactive' : 'Active') + '</td><td class="px-3 py-2 text-xs">' + fmt.text(r.stamp) + '</td>' : '') +
        '<td class="px-3 py-2 text-right whitespace-nowrap">' + (actions || '—') + '</td></tr>';
    }).join('');
    const paymentRows = data.payments.map((r) =>
      '<tr class="' + (r.is_deleted ? 'bg-red-50/40 text-stone-500' : '') + '">' +
      '<td class="px-3 py-2">' + esc(r.orno) + '</td><td class="px-3 py-2">' + fmt.date(r.paydate) + '</td>' +
      '<td class="px-3 py-2 text-right">' + fmt.money(r.amount) + '</td>' +
      (access.isAdmin ? '<td class="px-3 py-2">' + (r.is_deleted ? 'Inactive' : 'Active') + '</td><td class="px-3 py-2 text-xs">' + fmt.text(r.stamp) + '</td>' : '') +
      '</tr>').join('');

    panel.body.innerHTML =
      '<div class="space-y-5">' +
      '<section class="grid gap-2 sm:grid-cols-2 text-sm"><p><b>Customer:</b> ' + esc(sale.custno + ' — ' + sale.custname) + '</p>' +
      '<p><b>Employee:</b> ' + esc(sale.empno + ' — ' + sale.empname) + '</p><p><b>Date:</b> ' + fmt.date(sale.salesdate) + '</p>' +
      '<p><b>Sale total:</b> ' + MONEY.format(total) + ' · <b>Paid:</b> ' + MONEY.format(paid) +
      ' · <b>Balance:</b> ' + MONEY.format(balance) + '</p></section>' +
      '<section class="space-y-2"><div class="flex flex-wrap justify-between items-center gap-2"><h3 class="font-semibold">Products</h3>' +
      (access.can('SALEDETAIL_ADD') ? '<button type="button" data-detail-action="add-line" class="px-3 py-2 text-sm font-semibold rounded-lg bg-blue-600 text-white hover:bg-blue-700">Add product</button>' : '') +
      '</div><div class="overflow-x-auto border rounded-lg"><table class="min-w-full text-sm"><thead class="bg-stone-50 text-xs uppercase text-stone-500"><tr>' +
      '<th class="px-3 py-2 text-left">Product</th><th class="px-3 py-2 text-right">Qty</th><th class="px-3 py-2 text-right">Unit price</th><th class="px-3 py-2 text-right">Line total</th>' +
      (access.isAdmin ? '<th class="px-3 py-2">Status</th><th class="px-3 py-2">Stamp</th>' : '') +
      '<th class="px-3 py-2 text-right">Actions</th></tr></thead><tbody class="divide-y">' +
      (lineRows || '<tr><td colspan="' + (access.isAdmin ? 7 : 5) + '" class="px-3 py-5 text-center text-stone-500">No product lines yet.</td></tr>') +
      '</tbody></table></div>' + (!canManageLines ? '<p class="text-xs text-stone-500">You have view-only access to sale details.</p>' : '') + '</section>' +
      '<section class="space-y-2"><div class="flex flex-wrap justify-between items-center gap-2"><h3 class="font-semibold">Payments</h3>' +
      (access.can('SALE_EDIT') ? '<button type="button" data-detail-action="add-payment" class="px-3 py-2 text-sm font-semibold rounded-lg border border-blue-200 text-blue-700 hover:bg-blue-50">Record payment</button>' : '') +
      '</div><div class="overflow-x-auto border rounded-lg"><table class="min-w-full text-sm"><thead class="bg-stone-50 text-xs uppercase text-stone-500"><tr>' +
      '<th class="px-3 py-2 text-left">Receipt No.</th><th class="px-3 py-2 text-left">Date</th><th class="px-3 py-2 text-right">Amount</th>' +
      (access.isAdmin ? '<th class="px-3 py-2">Status</th><th class="px-3 py-2">Stamp</th>' : '') +
      '</tr></thead><tbody class="divide-y">' + (paymentRows || '<tr><td colspan="' + (access.isAdmin ? 5 : 3) + '" class="px-3 py-5 text-center text-stone-500">No payments yet.</td></tr>') +
      '</tbody></table></div></section></div>';

    panel.body.querySelectorAll('[data-detail-action]').forEach((el) => {
      el.addEventListener('click', async () => {
        const action = el.dataset.detailAction;
        if (action === 'add-line') return lineForm(null);
        if (action === 'add-payment') return paymentForm(balance);
        const split = action.split(':');
        const line = data.lines.find((r) => r.prodcode === split[1]);
        if (split[0] === 'edit-line') return lineForm(line);
        const done = await H.setDeleted({
          noun: 'sale line', name: line.prodcode + ' on ' + sale.transno,
          deleted: split[0] === 'delete-line',
          rpc: 'sale_detail_set_deleted', args: { p_transno: sale.transno, p_prodcode: line.prodcode }
        });
        if (done) {
          await showSale(currentSale);
          await list.reload();
        }
      });
    });
  }

  async function showSale(row) {
    currentSale = row;
    if (!panel) panel = H.panelDialog('saleDetailsDialog');
    panel.open('Sale Details — ' + row.transno, 'Prices are calculated using the effective price on the sales date.');
    panel.body.innerHTML = '<p class="py-8 text-center text-sm text-stone-500">Loading sale details…</p>';
    const { data, error } = await H.sb.rpc('sale_get', { p_transno: row.transno });
    if (error) {
      panel.body.innerHTML = '<p class="text-sm text-red-700" role="alert">' + esc(H.friendlyError(error)) + '</p>';
      return;
    }
    drawDetail(data);
  }

  async function init() {
    const ctx = await H.start({ module: 'SALES' });
    if (!ctx) return;
    access = ctx.access;
    list = H.listView({
      mount: 'salesList',
      access,
      noun: 'sale',
      key: (r) => r.transno,
      searchPlaceholder: 'Search sales…',
      searchText: (r) => [r.transno, r.salesdate, r.custno, r.custname, r.empno, r.empname],
      columns: [
        { label: 'Trans No', cell: (r) => '<span class="font-semibold text-slate-900">' + esc(r.transno) + '</span>' },
        { label: 'Sales Date', cell: (r) => fmt.date(r.salesdate) },
        { label: 'Customer', cell: (r) => esc(r.custno + ' — ' + r.custname), nowrap: false },
        { label: 'Employee', cell: (r) => esc(r.empno + ' — ' + r.empname), nowrap: false },
        { label: 'Total', align: 'right', cell: (r) => fmt.money(r.total) },
        { label: 'Paid', align: 'right', cell: (r) => fmt.money(r.paid) },
        { label: 'Balance', align: 'right', cell: (r) => '<span class="font-semibold">' + fmt.money(r.balance) + '</span>' }
      ],
      load: async () => {
        const { data, error } = await H.sb.rpc('sales_list', { p_admin: access.isAdmin });
        if (error) throw error;
        return data || [];
      },
      canAdd: access.can('SALE_ADD'),
      addLabel: 'Add Sale',
      onAdd: () => saleForm(null),
      actions: (r) => H.rowActions(r, access, {
        edit: 'SALE_EDIT',
        del: 'SALE_DELETE',
        extra: [{ id: 'details', label: 'Details', tone: 'blue', right: 'SALEDETAIL_VIEW' }]
      }),
      async onAction(action, row) {
        if (action === 'details') return showSale(row);
        if (action === 'edit') return saleForm(row);
        const done = await H.setDeleted({
          noun: 'sale', name: row.transno, deleted: action === 'delete',
          rpc: 'sale_set_deleted', args: { p_transno: row.transno },
          note: 'Its product lines and payments are retained in the audit history.'
        });
        if (done) await list.reload();
      }
    });
    await list.reload();
  }

  init();
})();
