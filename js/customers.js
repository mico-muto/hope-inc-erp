// Customer Management (Student Guide 2.3 and 3.3): list, search, add, edit,
// soft delete and restore. Rights: CUSTOMER_ADD, CUSTOMER_EDIT, CUSTOMER_DELETE.
// db/sprint2_customers.sql checks the same rights again.
(function () {
  const H = Hope;
  const { esc, fmt } = H;
  const PAY_TERMS = ['Net 15', 'Net 30', 'Net 45', 'Net 60', 'COD', 'Prepaid'];
  let access;
  let list;

  async function openForm(row) {
    const adding = !row;
    const code = adding ? await H.suggestCode('customer') : row.custno;
    await H.formDialog({
      title: adding ? 'Add Customer' : 'Edit Customer — ' + row.custno,
      subtitle: 'Status and Stamp are filled in by the system.',
      fields: [
        { name: 'custno', label: 'Customer No.', value: code, readOnly: !adding, maxlength: 10, half: true,
          placeholder: 'Automatic', hint: adding ? 'Keep the suggested number or type your own.' : '' },
        { name: 'payterms', label: 'Payment terms', value: row && row.payterms, maxlength: 20, half: true,
          suggestions: PAY_TERMS, placeholder: 'Net 30, COD, Prepaid…' },
        { name: 'custname', label: 'Customer name', value: row && row.custname, required: true, maxlength: 100 },
        { name: 'address', label: 'Address', value: row && row.address, maxlength: 200 }
      ],
      async onSubmit(v) {
        const args = {
          p_custno: adding ? v.custno || null : row.custno,
          p_custname: v.custname,
          p_address: v.address || null,
          p_payterms: v.payterms || null
        };
        const { data, error } = await H.sb.rpc(adding ? 'customer_add' : 'customer_update', args);
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Customer ' + (data || args.p_custno) + ' added.' : 'Customer ' + row.custno + ' updated.');
        await list.reload();
        return '';
      }
    });
  }

  async function onAction(action, row) {
    if (action === 'edit') return openForm(row);
    if (action === 'delete' || action === 'restore') {
      const done = await H.setDeleted({
        noun: 'customer', name: row.custno + ' ' + row.custname, deleted: action === 'delete',
        rpc: 'customer_set_deleted', args: { p_custno: row.custno },
        note: 'Their sales history is kept, and an Admin can restore them.'
      });
      if (done) await list.reload();
    }
  }

  async function init() {
    const ctx = await H.start({ module: 'CUSTOMER' });
    if (!ctx) return;
    access = ctx.access;
    list = H.listView({
      mount: 'customerList',
      access,
      noun: 'customer',
      key: (r) => r.custno,
      searchPlaceholder: 'Search customers…',
      searchText: (r) => [r.custno, r.custname, r.address, r.payterms],
      columns: [
        { label: 'Cust No', cell: (r) => '<span class="font-semibold text-slate-900">' + esc(r.custno) + '</span>' },
        { label: 'Customer Name', cell: (r) => esc(r.custname), className: 'font-medium text-slate-900', nowrap: false },
        { label: 'Address', cell: (r) => fmt.text(r.address), className: 'text-stone-600 min-w-[12rem]', nowrap: false },
        { label: 'Pay Terms', cell: (r) => fmt.text(r.payterms), className: 'text-stone-600' }
      ],
      load: () => H.selectAll('customer',
        'custno, custname, address, payterms' + (access.isAdmin ? ', is_deleted, stamp' : ''), 'custno'),
      canAdd: access.can('CUSTOMER_ADD'),
      addLabel: 'Add Customer',
      onAdd: () => openForm(null),
      actions: (r) => H.rowActions(r, access, { edit: 'CUSTOMER_EDIT', del: 'CUSTOMER_DELETE' }),
      onAction
    });
    await list.reload();
  }

  init();
})();
