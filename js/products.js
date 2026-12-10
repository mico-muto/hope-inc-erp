// Product master and effective-dated price history.
(function () {
  const H = Hope;
  const { $, esc, fmt } = H;
  let access;
  let list;
  let priceList;
  let currentProduct;
  let panel;

  async function productForm(row) {
    const adding = !row;
    const code = adding ? await H.suggestCode('product') : row.prodcode;
    await H.formDialog({
      title: adding ? 'Add Product' : 'Edit Product — ' + row.prodcode,
      subtitle: 'Status and Stamp are managed by the system.',
      fields: [
        { name: 'prodcode', label: 'Product code', value: code, readOnly: !adding, maxlength: 10, half: true },
        { name: 'unit', label: 'Unit', value: row && row.unit, required: true, maxlength: 20, half: true },
        { name: 'description', label: 'Description', value: row && row.description, required: true, maxlength: 100 }
      ],
      async onSubmit(v) {
        const { data, error } = await H.sb.rpc(adding ? 'product_add' : 'product_update', {
          p_prodcode: adding ? v.prodcode || null : row.prodcode,
          p_description: v.description,
          p_unit: v.unit
        });
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Product ' + data + ' added.' : 'Product ' + row.prodcode + ' updated.');
        await list.reload();
        return '';
      }
    });
  }

  async function priceForm(row) {
    const adding = !row;
    await H.formDialog({
      title: adding ? 'Add Price' : 'Edit Price',
      subtitle: currentProduct.prodcode + ' — ' + currentProduct.description,
      fields: [
        { name: 'effdate', label: 'Effective date', type: 'date', value: row && row.effdate, required: true, readOnly: !adding, half: true },
        { name: 'unitprice', label: 'Unit price', type: 'number', value: row && row.unitprice, min: 0, step: '0.01', required: true, half: true }
      ],
      async onSubmit(v) {
        const { error } = await H.sb.rpc(adding ? 'price_add' : 'price_update', {
          p_prodcode: currentProduct.prodcode,
          p_effdate: adding ? v.effdate : row.effdate,
          p_unitprice: v.unitprice
        });
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Price history entry added.' : 'Price updated.');
        await priceList.reload();
        return '';
      }
    });
  }

  async function showPrices(product) {
    currentProduct = product;
    if (!panel) panel = H.panelDialog('priceHistoryDialog');
    panel.body.innerHTML =
      '<p class="text-sm text-stone-600">' + esc(product.description) + ' · Unit: ' + esc(product.unit) + '</p>' +
      '<div id="priceHistoryList"></div>';
    panel.open('Price History — ' + product.prodcode, 'Prices apply from their effective date onward.');
    priceList = H.listView({
      mount: $('priceHistoryList'),
      access,
      noun: 'price entry',
      plural: 'price entries',
      key: (r) => r.effdate,
      searchText: (r) => [r.effdate, r.unitprice],
      columns: [
        { label: 'Effective Date', cell: (r) => '<span class="font-semibold">' + fmt.date(r.effdate) + '</span>' },
        { label: 'Unit Price', align: 'right', cell: (r) => fmt.money(r.unitprice) }
      ],
      load: async () => {
        const { data, error } = await H.sb.from('pricehist')
          .select('prodcode, effdate, unitprice' + (access.isAdmin ? ', is_deleted, stamp' : ''))
          .eq('prodcode', product.prodcode).order('effdate', { ascending: false });
        if (error) throw error;
        return data || [];
      },
      canAdd: access.can('PRICE_ADD'),
      addLabel: 'Add Price',
      onAdd: () => priceForm(null),
      actions: (r) => H.rowActions(r, access, { edit: 'PRICE_EDIT', del: 'PRICE_DELETE' }),
      async onAction(action, row) {
        if (action === 'edit') return priceForm(row);
        const done = await H.setDeleted({
          noun: 'price entry', name: product.prodcode + ' effective ' + fmt.date(row.effdate),
          deleted: action === 'delete', rpc: 'price_set_deleted',
          args: { p_prodcode: product.prodcode, p_effdate: row.effdate }
        });
        if (done) await priceList.reload();
      }
    });
    await priceList.reload();
  }

  async function init() {
    const ctx = await H.start({ module: 'PRODUCT' });
    if (!ctx) return;
    access = ctx.access;
    list = H.listView({
      mount: 'productList',
      access,
      noun: 'product',
      key: (r) => r.prodcode,
      searchPlaceholder: 'Search products…',
      searchText: (r) => [r.prodcode, r.description, r.unit],
      columns: [
        { label: 'Prod Code', cell: (r) => '<span class="font-semibold text-slate-900">' + esc(r.prodcode) + '</span>' },
        { label: 'Description', cell: (r) => esc(r.description), nowrap: false },
        { label: 'Unit', cell: (r) => esc(r.unit) }
      ],
      load: () => H.selectAll('product',
        'prodcode, description, unit' + (access.isAdmin ? ', is_deleted, stamp' : ''), 'prodcode'),
      canAdd: access.can('PRODUCT_ADD'),
      addLabel: 'Add Product',
      onAdd: () => productForm(null),
      actions: (r) => H.rowActions(r, access, {
        edit: 'PRODUCT_EDIT',
        del: 'PRODUCT_DELETE',
        extra: [{ id: 'prices', label: 'Price history', tone: 'blue' }]
      }),
      async onAction(action, row) {
        if (action === 'edit') return productForm(row);
        if (action === 'prices') return showPrices(row);
        const done = await H.setDeleted({
          noun: 'product', name: row.prodcode + ' ' + row.description, deleted: action === 'delete',
          rpc: 'product_set_deleted', args: { p_prodcode: row.prodcode },
          note: 'Its price and sales history is kept, and an Admin can restore it.'
        });
        if (done) await list.reload();
      }
    });
    await list.reload();
  }

  init();
})();
