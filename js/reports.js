// Reports (Student Guide 3.7): seven read-only reports with Print and Save as PDF.
// Each report needs the REPORTS module plus its own right (REPORT_...);
// db/sprint4_reports.sql checks the same rights again, so hiding a tab is
// only a courtesy. Reports have no Status/Stamp columns and change nothing.
(function () {
  const H = Hope;
  const { $, esc, fmt } = H;

  // jsPDF and its table plug-in are downloaded only when someone clicks
  // "Save as PDF". The integrity hashes make the browser refuse a file that
  // was changed on the CDN (then we fall back to the print window).
  const PDF_LIBRARIES = [
    { src: 'https://cdn.jsdelivr.net/npm/jspdf@2.5.2/dist/jspdf.umd.min.js',
      integrity: 'sha384-en/ztfPSRkGfME4KIm05joYXynqzUgbsG5nMrj/xEFAHXkeZfO3yMK8QQ+mP7p1/' },
    { src: 'https://cdn.jsdelivr.net/npm/jspdf-autotable@3.8.4/dist/jspdf.plugin.autotable.min.js',
      integrity: 'sha384-Xl/CUCfJbzsngMp0CFxkmF0VW/8C160IsGujqeQlIhaGxKz2+JsIGORFqtCPeldF' }
  ];

  // ---------- plain-text formatting ----------
  // Every cell is first made into plain text (also used for the PDF), then
  // escaped once with esc() when it is put into the page.
  const DASH = '—';
  const blank = (v) => v === null || v === undefined || v === '';
  const show = (v) => (blank(v) ? DASH : String(v));
  const day = (v) => (blank(v) ? DASH : String(v).slice(0, 10));
  const codeName = (code, name) => (blank(code) ? DASH : code + (blank(name) ? '' : ' — ' + name));
  const GENDER = { F: 'Female', M: 'Male' };

  // ---------- the seven reports ----------
  // inputs: 'top' (From, To, Top N), 'employee' (picker) or none.
  // columns: { label, value: (row) => text, align: 'right', strong: true (codes), tone: (row) => badge colour }
  // total: the column whose amounts are added up in the Total line.
  const RANK = { label: 'Rank', value: (r) => show(r.rank), align: 'right' };
  const REPORTS = [
    {
      id: 'top-customers', right: 'REPORT_TOP_CUSTOMERS', tab: 'Top Customers', title: 'Top Customers by Sales',
      about: 'Customers ranked by the total of their sales in the period.',
      rpc: 'report_top_customers', inputs: 'top', noun: ['customer', 'customers'], total: 'total_sales',
      columns: [
        RANK,
        { label: 'Cust No', value: (r) => show(r.custno), strong: true },
        { label: 'Customer Name', value: (r) => show(r.custname), wrap: true },
        { label: 'Total Sales', key: 'total_sales', value: (r) => fmt.money(r.total_sales), align: 'right' }
      ]
    },
    {
      id: 'product-master', right: 'REPORT_PRODUCT_MASTER', tab: 'Product Master List', title: 'Product Master List (Current Price)',
      about: 'Every active product with the price in force today.',
      rpc: 'report_product_master', noun: ['product', 'products'], empty: 'No active products.',
      columns: [
        { label: 'Prod Code', value: (r) => show(r.prodcode), strong: true },
        { label: 'Description', value: (r) => show(r.description), wrap: true },
        { label: 'Unit', value: (r) => show(r.unit) },
        { label: 'Current Price', value: (r) => fmt.money(r.current_price), align: 'right' }
      ]
    },
    {
      id: 'top-products', right: 'REPORT_TOP_PRODUCTS', tab: 'Top Products', title: 'Top Products by Sales Amount',
      about: 'Products ranked by sales amount (quantity × price on the sale date).',
      rpc: 'report_top_products', inputs: 'top', noun: ['product', 'products'], total: 'sales_amount',
      columns: [
        RANK,
        { label: 'Prod Code', value: (r) => show(r.prodcode), strong: true },
        { label: 'Description', value: (r) => show(r.description), wrap: true },
        { label: 'Unit', value: (r) => show(r.unit) },
        { label: 'Qty Sold', value: (r) => fmt.num(r.qty_sold), align: 'right' },
        { label: 'Sales Amount', key: 'sales_amount', value: (r) => fmt.money(r.sales_amount), align: 'right' }
      ]
    },
    {
      id: 'active-employees', right: 'REPORT_ACTIVE_EMPLOYEES', tab: 'Active Employees', title: 'Active Employees (Not Separated)',
      about: 'Employees who have no separation date.',
      rpc: 'report_active_employees', noun: ['employee', 'employees'], empty: 'No active employees.',
      columns: [
        { label: 'Emp No', value: (r) => show(r.empno), strong: true },
        { label: 'Last Name', value: (r) => show(r.lastname) },
        { label: 'First Name', value: (r) => show(r.firstname) },
        { label: 'Gender', value: (r) => GENDER[r.gender] || DASH },
        { label: 'Birth Date', value: (r) => day(r.birthdate) },
        { label: 'Hire Date', value: (r) => day(r.hiredate) }
      ]
    },
    {
      id: 'all-employees', right: 'REPORT_ALL_EMPLOYEES', tab: 'All Employees', title: 'All Employees (Including Separated)',
      about: 'Every employee, with the separation date of those who have left.',
      rpc: 'report_all_employees', noun: ['employee', 'employees'], empty: 'No employees.',
      columns: [
        { label: 'Emp No', value: (r) => show(r.empno), strong: true },
        { label: 'Last Name', value: (r) => show(r.lastname) },
        { label: 'First Name', value: (r) => show(r.firstname) },
        { label: 'Gender', value: (r) => GENDER[r.gender] || DASH },
        { label: 'Birth Date', value: (r) => day(r.birthdate) },
        { label: 'Hire Date', value: (r) => day(r.hiredate) },
        { label: 'Sep Date', value: (r) => day(r.sepdate) },
        { label: 'Status', value: (r) => show(r.employment_status),
          tone: (r) => (r.employment_status === 'Active' ? 'green' : 'grey') }
      ]
    },
    {
      id: 'employee-job-history', right: 'REPORT_EMP_JOB_HISTORY', tab: 'Employee Job History', title: 'Employee Job History',
      about: 'Jobs, departments and salaries of one employee, newest first.',
      rpc: 'report_employee_job_history', inputs: 'employee', noun: ['entry', 'entries'],
      empty: 'No job history for this employee.',
      columns: [
        { label: 'Eff Date', value: (r) => day(r.effdate), strong: true },
        { label: 'Job', value: (r) => codeName(r.jobcode, r.jobdesc) },
        { label: 'Department', value: (r) => codeName(r.deptcode, r.deptname) },
        { label: 'Salary', value: (r) => fmt.money(r.salary), align: 'right' }
      ]
    },
    {
      id: 'top-sales', right: 'REPORT_TOP_SALES', tab: 'Top Sales', title: 'Top Sales',
      about: 'Sales transactions ranked by their total.',
      rpc: 'report_top_sales', inputs: 'top', noun: ['sale', 'sales'], total: 'total',
      columns: [
        RANK,
        { label: 'Trans No', value: (r) => show(r.transno), strong: true },
        { label: 'Sales Date', value: (r) => day(r.salesdate) },
        { label: 'Customer', value: (r) => codeName(r.custno, r.custname) },
        { label: 'Employee', value: (r) => codeName(r.empno, r.empname) },
        { label: 'Total', key: 'total', value: (r) => fmt.money(r.total), align: 'right' }
      ]
    }
  ];

  // ---------- page state ----------
  let userName = '';
  let tabs = null;
  let current = null;        // the report on screen
  let result = null;         // last good run of the current report: { rep, rows, params }
  let employees = null;      // options of the Employee picker, loaded once
  let runNo = 0;             // answers to older runs are ignored
  let timer = null;
  let busy = false;
  // Inputs, kept while switching tabs (the three Top reports share the period).
  const input = { from: '', to: '', top: '10', empno: '' };

  // ---------- small helpers ----------
  const CONTROL = 'mt-1 px-3 py-2 rounded-lg border border-stone-300 bg-white text-sm focus:outline-none focus:ring-2 focus:ring-blue-500';
  const plural = (rep, n) => n + ' ' + (n === 1 ? rep.noun[0] : rep.noun[1]);

  function nowText() {
    const d = new Date();
    const h = d.getHours();
    return fmt.today() + ' ' + (h % 12 || 12) + ':' + String(d.getMinutes()).padStart(2, '0') + ' ' + (h < 12 ? 'AM' : 'PM');
  }
  const generatedText = () => 'Generated ' + nowText() + ' by ' + userName;

  // The adding is done in cents so 0.1 + 0.2 problems never show.
  function totalOf(rows, key) {
    return rows.reduce((sum, r) => sum + Math.round(Number(r[key] || 0) * 100), 0) / 100;
  }

  // Parameters in words, for the printed header and the PDF.
  function paramsText(rep) {
    if (rep.inputs === 'top') {
      const { from, to } = input;
      const dates = from && to ? 'Sales from ' + from + ' to ' + to
        : from ? 'Sales from ' + from + ' onward'
        : to ? 'Sales up to ' + to
        : 'All sales dates';
      return dates + ' · Top ' + (input.top === '' ? 10 : Number(input.top));
    }
    if (rep.inputs === 'employee') {
      const e = (employees || []).find((x) => x.empno === input.empno);
      return 'Employee: ' + codeName(input.empno, e && e.name);
    }
    return 'As of ' + fmt.today();
  }

  function rpcArgs(rep) {
    if (rep.inputs === 'top') {
      return { p_from: input.from || null, p_to: input.to || null, p_top: input.top === '' ? null : Number(input.top) };
    }
    if (rep.inputs === 'employee') return { p_empno: input.empno };
    return {};
  }

  // ---------- drawing ----------
  function controlsHtml(rep) {
    if (rep.inputs === 'top') {
      return '<div class="no-print flex flex-wrap items-end gap-3">' +
        '<label class="text-sm"><span class="block font-medium text-slate-700">From</span>' +
        '<input id="rp_from" data-param="from" type="date" class="' + CONTROL + '" value="' + esc(input.from) + '"></label>' +
        '<label class="text-sm"><span class="block font-medium text-slate-700">To</span>' +
        '<input id="rp_to" data-param="to" type="date" class="' + CONTROL + '" value="' + esc(input.to) + '"></label>' +
        '<label class="text-sm"><span class="block font-medium text-slate-700">Top N</span>' +
        '<input id="rp_top" data-param="top" type="number" min="1" max="1000" step="1" inputmode="numeric" class="' + CONTROL + ' w-24" value="' + esc(input.top) + '"></label>' +
        '<button type="button" data-role="alldates" class="px-3 py-2 text-sm font-medium rounded-lg border border-stone-300 text-slate-700 hover:bg-stone-50">All dates</button>' +
        '</div>';
    }
    if (rep.inputs === 'employee') {
      return '<div class="no-print"><label class="block text-sm max-w-md"><span class="block font-medium text-slate-700">Employee</span>' +
        '<select id="rp_emp" data-param="empno" class="' + CONTROL + ' w-full" disabled><option value="">Loading employees…</option></select></label></div>';
    }
    return '<p class="no-print text-xs text-stone-500">As of ' + esc(fmt.today()) + '</p>';
  }

  function drawCard(rep) {
    const button = 'inline-flex items-center justify-center gap-2 px-4 py-2 text-sm font-semibold rounded-lg disabled:opacity-50 disabled:cursor-not-allowed';
    $('reportView').innerHTML =
      '<section class="report-card bg-brand-cardBg border border-brand-cardBorder rounded-xl shadow-sm overflow-hidden" aria-labelledby="reportTitle">' +
      '<div class="px-4 sm:px-6 py-4 border-b border-stone-100 space-y-4">' +
      '<div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3">' +
      '<div class="min-w-0 space-y-1">' +
      '<p class="print-only text-xs font-semibold uppercase tracking-wider text-stone-500">Hope, Inc.</p>' +
      '<h2 id="reportTitle" class="text-lg font-bold text-slate-900">' + esc(rep.title) + '</h2>' +
      '<p class="no-print text-sm text-stone-500">' + esc(rep.about) + '</p>' +
      '<p id="printParams" class="print-only text-sm text-slate-700"></p>' +
      '<p id="printGenerated" class="print-only text-xs text-stone-500"></p>' +
      '</div>' +
      '<div class="no-print flex gap-2 shrink-0">' +
      '<button type="button" data-role="print" class="' + button + ' border border-stone-300 bg-white text-slate-700 hover:bg-stone-50" disabled>Print</button>' +
      '<button type="button" data-role="pdf" class="' + button + ' bg-blue-600 hover:bg-blue-700 text-white shadow-sm" disabled>Save as PDF</button>' +
      '</div></div>' +
      controlsHtml(rep) +
      '</div>' +
      '<div id="reportResult"></div>' +
      '</section>';
  }

  function cellHtml(col, row) {
    const text = col.value(row);
    if (col.tone) return H.badge(text, col.tone(row));        // badge() escapes
    if (col.strong) return '<span class="font-semibold text-slate-900">' + esc(text) + '</span>';
    return esc(text);
  }

  function drawTable(rep, rows) {
    const cols = rep.columns;
    const right = (c) => (c.align === 'right' ? ' text-right tabular-nums' : '');
    const head = cols.map((c) => '<th scope="col" class="px-4 py-3 whitespace-nowrap' + (c.align === 'right' ? ' text-right' : '') + '">' + esc(c.label) + '</th>').join('');
    const body = rows.length
      ? rows.map((r) => '<tr class="hover:bg-amber-50/40">' + cols.map((c) =>
          '<td class="px-4 py-3 align-top' + right(c) + (c.wrap ? ' min-w-[10rem]' : ' whitespace-nowrap') + '">' + cellHtml(c, r) + '</td>').join('') + '</tr>').join('')
      : '<tr><td colspan="' + cols.length + '" class="px-4 py-10 text-center text-stone-500">' + esc(rep.empty || 'No data for these dates.') + '</td></tr>';

    let foot = '';
    if (rep.total && rows.length) {
      const at = cols.findIndex((c) => c.key === rep.total);
      foot = '<tfoot class="border-t-2 border-stone-200 bg-stone-50 font-semibold text-slate-900"><tr>' +
        '<td colspan="' + at + '" class="px-4 py-3">Total</td>' +
        '<td class="px-4 py-3 text-right tabular-nums whitespace-nowrap" data-role="total">' + esc(fmt.money(totalOf(rows, rep.total))) + '</td>' +
        (at + 1 < cols.length ? '<td colspan="' + (cols.length - at - 1) + '"></td>' : '') + '</tr></tfoot>';
    }

    $('reportResult').innerHTML =
      '<div class="overflow-x-auto"><table class="report-table min-w-full text-sm">' +
      '<thead class="bg-stone-50 text-left text-xs font-semibold text-stone-500 uppercase tracking-wider"><tr>' + head + '</tr></thead>' +
      '<tbody class="divide-y divide-stone-100">' + body + '</tbody>' + foot + '</table></div>' +
      '<p class="px-4 sm:px-6 py-3 border-t border-stone-100 text-xs text-stone-500" role="status">' +
      esc(rows.length ? 'Showing ' + plural(rep, rows.length) : 'Nothing to show') + '</p>';
  }

  // A note or an error in place of the table.
  function drawMessage(text, isError) {
    $('reportResult').innerHTML = isError
      ? '<p class="m-4 sm:mx-6 text-sm text-red-700 bg-red-50 border border-red-200 rounded-lg px-3 py-2" role="alert">' + esc(text) + '</p>'
      : '<p class="px-4 py-10 text-center text-sm text-stone-500" role="status">' + esc(text) + '</p>';
  }

  function setBusy(on) {
    busy = on;
    const box = $('reportResult');
    if (box) {
      box.setAttribute('aria-busy', String(on));
      box.classList.toggle('opacity-60', on);
    }
    updateButtons();
  }

  // Print and Save as PDF work on the last good result of this report.
  function updateButtons() {
    const ready = Boolean(result && result.rep === current) && !busy;
    document.querySelectorAll('#reportView [data-role="print"], #reportView [data-role="pdf"]').forEach((b) => {
      if (!b.dataset.working) b.disabled = !ready;
    });
  }

  // ---------- running a report ----------
  // Returns a message when an input cannot be sent yet, otherwise ''.
  function inputProblem(rep) {
    if (rep.inputs === 'top') {
      if (['rp_from', 'rp_to'].some((id) => $(id).validity.badInput)) return 'Enter a complete date, or leave it empty.';
      if ($('rp_top').validity.badInput || (input.top !== '' && !/^\d+$/.test(input.top))) {
        return 'Top N must be a whole number from 1 to 1000.';
      }
    }
    return '';
  }

  async function run() {
    clearTimeout(timer);
    const rep = current;
    const my = ++runNo;
    result = null;
    const problem = inputProblem(rep);
    if (problem) { drawMessage(problem, true); setBusy(false); return; }
    if (rep.inputs === 'employee' && !input.empno) {
      drawMessage(employees && !employees.length ? 'There are no employees to report on.' : 'Choose an employee to see their job history.');
      setBusy(false);
      return;
    }
    if (!$('reportResult').firstChild) drawMessage('Loading report…');
    setBusy(true);
    try {
      const rows = (await H.rpc(rep.rpc, rpcArgs(rep))) || [];
      if (my !== runNo) return;                    // a newer run has started
      result = { rep, rows, params: paramsText(rep) };
      drawTable(rep, rows);
    } catch (error) {
      if (my !== runNo) return;
      drawMessage(H.friendlyError(error), true);   // e.g. "The From date must be on or before the To date."
    } finally {
      if (my === runNo) setBusy(false);
    }
  }

  // Typing in the inputs re-runs the report after a short pause.
  function runSoon() {
    clearTimeout(timer);
    timer = setTimeout(run, 300);
  }

  async function fillEmployeePicker() {
    const rep = current;
    try {
      if (!employees) employees = (await H.rpc('report_employee_options')) || [];
    } catch (error) {
      if (current === rep) drawMessage('Could not load the employees: ' + H.friendlyError(error), true);
      return;
    }
    if (current !== rep) return;                   // the user switched tabs meanwhile
    if (!employees.some((e) => e.empno === input.empno)) input.empno = '';
    const select = $('rp_emp');
    select.innerHTML = '<option value="">Choose an employee…</option>' +
      employees.map((e) => '<option value="' + esc(e.empno) + '">' + esc(codeName(e.empno, e.name)) + '</option>').join('');
    select.value = input.empno;
    select.disabled = false;
    run();
  }

  function showReport(id) {
    const rep = REPORTS.find((r) => r.id === id);
    current = rep;
    result = null;
    clearTimeout(timer);
    runNo++;                                       // forget answers for the previous tab
    history.replaceState(null, '', '#' + rep.id);  // remember the tab (reload / bookmark)
    drawCard(rep);
    setBusy(false);
    if (rep.inputs === 'employee') {
      drawMessage('Loading employees…');
      fillEmployeePicker();
    } else {
      run();
    }
  }

  // ---------- Print ----------
  function fillPrintHeader() {
    if (!result || result.rep !== current) return;
    $('printParams').textContent = result.params;
    $('printGenerated').textContent = generatedText();
  }

  function printReport() {
    fillPrintHeader();
    window.print();
  }

  // ---------- Save as PDF ----------
  function loadScript({ src, integrity }) {
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.integrity = integrity;
      s.crossOrigin = 'anonymous';
      s.onload = resolve;
      s.onerror = () => { s.remove(); reject(new Error('Could not load ' + src)); };
      document.head.appendChild(s);
    });
  }

  let pdfLibrary = null;
  function loadPdfLibrary() {
    if (!pdfLibrary) {
      pdfLibrary = (async () => {
        for (const lib of PDF_LIBRARIES) await loadScript(lib);   // in order: the plug-in needs jsPDF
        const JsPDF = window.jspdf && window.jspdf.jsPDF;
        if (!JsPDF || !JsPDF.API.autoTable) throw new Error('The PDF library did not start.');
        return JsPDF;
      })();
      pdfLibrary.catch(() => { pdfLibrary = null; });             // try again on the next click
    }
    const tooSlow = new Promise((resolve, reject) => setTimeout(() => reject(new Error('The PDF library took too long to load.')), 15000));
    return Promise.race([pdfLibrary, tooSlow]);
  }

  function buildPdf(JsPDF, { rep, rows, params }) {
    const doc = new JsPDF({ orientation: rep.columns.length > 6 ? 'landscape' : 'portrait', unit: 'pt', format: 'letter' });
    const pageWidth = doc.internal.pageSize.getWidth();
    const pageHeight = doc.internal.pageSize.getHeight();
    const margin = 40;
    const cols = rep.columns;
    const rightAligned = cols.map((c) => c.align === 'right');

    doc.setFont('helvetica', 'normal');
    doc.setFontSize(9);
    doc.setTextColor(120);
    doc.text('Hope, Inc.', margin, 40);
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(16);
    doc.setTextColor(15, 23, 42);
    doc.text(rep.title, margin, 60);
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(10);
    doc.setTextColor(60);
    doc.text(params, margin, 78);
    doc.setFontSize(9);
    doc.setTextColor(120);
    doc.text(generatedText(), margin, 92);

    const body = rows.length
      ? rows.map((r) => cols.map((c) => c.value(r)))
      : [[{ content: rep.empty || 'No data for these dates.', colSpan: cols.length, styles: { halign: 'center', textColor: 120 } }]];
    let foot;
    if (rep.total && rows.length) {
      const at = cols.findIndex((c) => c.key === rep.total);
      foot = [[{ content: 'Total', colSpan: at }, fmt.money(totalOf(rows, rep.total))]
        .concat(at + 1 < cols.length ? [{ content: '', colSpan: cols.length - at - 1 }] : [])];
    }

    doc.autoTable({
      head: [cols.map((c) => c.label)],
      body,
      foot,
      showFoot: 'lastPage',
      startY: 106,
      margin: { left: margin, right: margin, bottom: 50 },
      theme: 'striped',
      styles: { fontSize: 9, cellPadding: 5 },
      headStyles: { fillColor: [241, 245, 249], textColor: [71, 85, 105] },
      footStyles: { fillColor: [248, 250, 252], textColor: [15, 23, 42], fontStyle: 'bold' },
      // Money and numbers right-aligned in every section (cells spanning columns keep their own style).
      didParseCell: (data) => {
        if (data.cell.colSpan === 1 && rightAligned[data.column.index]) data.cell.styles.halign = 'right';
      }
    });

    const pages = doc.internal.getNumberOfPages();
    for (let i = 1; i <= pages; i++) {
      doc.setPage(i);
      doc.setFontSize(8);
      doc.setTextColor(120);
      doc.text(rep.title, margin, pageHeight - 24);
      doc.text('Page ' + i + ' of ' + pages, pageWidth - margin, pageHeight - 24, { align: 'right' });
    }
    return doc;
  }

  async function savePdf(button) {
    const snapshot = result;
    if (!snapshot) return;
    button.dataset.working = '1';
    button.disabled = true;
    button.textContent = 'Preparing PDF…';
    try {
      let JsPDF;
      try {
        JsPDF = await loadPdfLibrary();
      } catch (error) {
        console.warn('PDF library not loaded:', error);
        H.toast('The PDF tool could not be loaded. In the print window, choose "Save as PDF" as the printer.', 'error');
        printReport();
        return;
      }
      const fileName = snapshot.rep.id + '-' + fmt.today() + '.pdf';
      buildPdf(JsPDF, snapshot).save(fileName);
      H.toast('Saved ' + fileName + '.');
    } finally {
      delete button.dataset.working;
      button.textContent = 'Save as PDF';
      updateButtons();
    }
  }

  // ---------- start ----------
  async function init() {
    const ctx = await H.start({ module: 'REPORTS' });
    if (!ctx) return;
    const access = ctx.access;
    userName = [access.firstName, access.lastName].join(' ').trim() || ctx.user.email || '';

    const allowed = REPORTS.filter((r) => access.can(r.right));
    if (!allowed.length) {
      $('reportView').innerHTML =
        '<div class="max-w-xl mx-auto mt-6 bg-white border border-brand-cardBorder rounded-xl p-8 text-center shadow-sm space-y-3">' +
        '<h2 class="text-lg font-bold text-slate-900">No reports have been granted to you</h2>' +
        '<p class="text-sm text-slate-600 leading-relaxed">Ask an Admin to tick the reports you need in User Management.</p>' +
        '<a href="dashboard.html" class="inline-block mt-2 px-4 py-2 bg-blue-600 text-white text-sm font-medium rounded-lg hover:bg-blue-700">Back to Dashboard</a></div>';
      return;
    }

    const view = $('reportView');
    view.addEventListener('input', (e) => {
      const name = e.target.dataset && e.target.dataset.param;
      if (!name) return;
      input[name] = e.target.value.trim();
      runSoon();
    });
    view.addEventListener('click', (e) => {
      const btn = e.target.closest('button[data-role]');
      if (!btn || btn.disabled) return;
      if (btn.dataset.role === 'print') printReport();
      if (btn.dataset.role === 'pdf') savePdf(btn);
      if (btn.dataset.role === 'alldates') {
        input.from = input.to = '';
        $('rp_from').value = $('rp_to').value = '';
        run();
      }
    });
    window.addEventListener('beforeprint', fillPrintHeader);   // Ctrl+P prints the header too

    const wanted = location.hash.slice(1);
    const first = allowed.find((r) => r.id === wanted) || allowed[0];
    tabs = H.tabStrip('reportTabs', allowed.map((r) => ({ id: r.id, label: r.tab })), showReport,
      { label: 'Reports', initial: first.id });
    window.addEventListener('hashchange', () => {
      const id = location.hash.slice(1);
      if (id !== current.id && allowed.some((r) => r.id === id)) tabs.select(id);
    });
    showReport(first.id);
  }

  init();
})();
