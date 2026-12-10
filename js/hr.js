// Human Resources master data and employee job history.
(function () {
  const H = Hope;
  const { $, esc, fmt } = H;
  let access;
  let currentList;
  let historyList;
  let panel;
  let selectedEmployee;

  const field = (name, label, value, options) => Object.assign({ name, label, value }, options || {});
  const selectOptions = (rows, key, label) => rows.map((r) => ({ value: r[key], label: r[key] + ' — ' + r[label] }));

  async function saveRpc(name, args, success) {
    const { error } = await H.sb.rpc(name, args);
    if (error) return H.friendlyError(error);
    H.toast(success);
    if (currentList) await currentList.reload();
    return '';
  }

  async function masterForm(type, row) {
    const adding = !row;
    if (type === 'employee') {
      const code = adding ? await H.suggestCode('employee') : row.empno;
      await H.formDialog({
        title: adding ? 'Add Employee' : 'Edit Employee — ' + row.empno,
        fields: [
          field('empno', 'Employee No.', code, { readOnly: !adding, maxlength: 10, half: true }),
          field('gender', 'Gender', row && row.gender, { type: 'select', half: true, emptyOption: 'Not specified', options: [
            { value: 'F', label: 'Female' }, { value: 'M', label: 'Male' }
          ] }),
          field('firstname', 'First name', row && row.firstname, { required: true, maxlength: 50, half: true }),
          field('lastname', 'Last name', row && row.lastname, { required: true, maxlength: 50, half: true }),
          field('birthdate', 'Birth date', row && row.birthdate, { type: 'date', half: true }),
          field('hiredate', 'Hire date', row && row.hiredate, { type: 'date', required: true, half: true }),
          field('sepdate', 'Separation date', row && row.sepdate, { type: 'date', half: true })
        ],
        onSubmit: (v) => saveRpc(adding ? 'employee_add' : 'employee_update', {
          p_empno: adding ? v.empno || null : row.empno, p_firstname: v.firstname, p_lastname: v.lastname,
          p_gender: v.gender || null, p_birthdate: v.birthdate || null, p_hiredate: v.hiredate || null,
          p_sepdate: v.sepdate || null
        }, adding ? 'Employee added.' : 'Employee updated.')
      });
      return;
    }

    const isJob = type === 'job';
    const entity = isJob ? 'job' : 'department';
    const codeField = isJob ? 'jobcode' : 'deptcode';
    const labelField = isJob ? 'jobdesc' : 'deptname';
    const code = adding ? await H.suggestCode(entity) : row[codeField];
    await H.formDialog({
      title: (adding ? 'Add ' : 'Edit ') + (isJob ? 'Job' : 'Department'),
      fields: [
        field(codeField, isJob ? 'Job code' : 'Department code', code, { readOnly: !adding, maxlength: 10, half: true }),
        field(labelField, isJob ? 'Job description' : 'Department name', row && row[labelField], { required: true, maxlength: 100, half: true })
      ],
      onSubmit: (v) => saveRpc(adding ? entity + '_add' : entity + '_update', {
        ['p_' + codeField]: adding ? v[codeField] || null : row[codeField],
        ['p_' + labelField]: v[labelField]
      }, (adding ? 'Added ' : 'Updated ') + (isJob ? 'job.' : 'department.'))
    });
  }

  async function historyForm(row) {
    const adding = !row;
    const [jobs, departments] = await Promise.all([
      H.selectAll('job', 'jobcode, jobdesc', 'jobcode'),
      H.selectAll('department', 'deptcode, deptname', 'deptcode')
    ]);
    await H.formDialog({
      title: adding ? 'Add Job History' : 'Edit Job History',
      subtitle: selectedEmployee.empno + ' — ' + selectedEmployee.firstname + ' ' + selectedEmployee.lastname,
      fields: [
        field('effdate', 'Effective date', row && row.effdate, { type: 'date', required: true, readOnly: !adding, half: true }),
        field('jobcode', 'Job', row && row.jobcode, { type: 'select', required: true, readOnly: !adding, options: selectOptions(jobs, 'jobcode', 'jobdesc'), half: true }),
        field('deptcode', 'Department', row && row.deptcode, { type: 'select', required: true, options: selectOptions(departments, 'deptcode', 'deptname'), half: true }),
        field('salary', 'Salary', row && row.salary, { type: 'number', min: 0, step: '0.01', required: true, half: true })
      ],
      async onSubmit(v) {
        const { error } = await H.sb.rpc(adding ? 'jobhistory_add' : 'jobhistory_update', {
          p_empno: selectedEmployee.empno, p_jobcode: adding ? v.jobcode : row.jobcode,
          p_effdate: adding ? v.effdate : row.effdate, p_salary: v.salary, p_deptcode: v.deptcode
        });
        if (error) return H.friendlyError(error);
        H.toast(adding ? 'Job history added.' : 'Job history updated.');
        await historyList.reload();
        return '';
      }
    });
  }

  async function showHistory(employee) {
    selectedEmployee = employee;
    if (!panel) panel = H.panelDialog('jobHistoryDialog');
    panel.body.innerHTML = '<div id="employeeHistoryList"></div>';
    panel.open('Job History — ' + employee.empno, employee.firstname + ' ' + employee.lastname);
    historyList = H.listView({
      mount: $('employeeHistoryList'),
      access,
      noun: 'job history entry',
      plural: 'job history entries',
      key: (r) => r.jobcode + '|' + r.effdate,
      searchText: (r) => [r.jobcode, r.jobdesc, r.deptcode, r.deptname, r.effdate],
      columns: [
        { label: 'Effective Date', cell: (r) => fmt.date(r.effdate) },
        { label: 'Job', cell: (r) => esc(r.jobcode + ' — ' + (r.jobdesc || '')) },
        { label: 'Department', cell: (r) => esc(r.deptcode + ' — ' + (r.deptname || '')) },
        { label: 'Salary', align: 'right', cell: (r) => fmt.money(r.salary) }
      ],
      async load() {
        const { data, error } = await H.sb.from('jobhistory')
          .select('empno, jobcode, effdate, salary, deptcode' + (access.isAdmin ? ', is_deleted, stamp' : ''))
          .eq('empno', employee.empno).order('effdate', { ascending: false });
        if (error) throw error;
        const [jobs, departments] = await Promise.all([
          H.selectAll('job', 'jobcode, jobdesc', 'jobcode'),
          H.selectAll('department', 'deptcode, deptname', 'deptcode')
        ]);
        return (data || []).map((r) => Object.assign({}, r, {
          jobdesc: (jobs.find((j) => j.jobcode === r.jobcode) || {}).jobdesc,
          deptname: (departments.find((d) => d.deptcode === r.deptcode) || {}).deptname
        }));
      },
      canAdd: access.can('JOBHIST_ADD'),
      addLabel: 'Add Job History',
      onAdd: () => historyForm(null),
      actions: (r) => H.rowActions(r, access, { edit: 'JOBHIST_EDIT', del: 'JOBHIST_DELETE' }),
      async onAction(action, row) {
        if (action === 'edit') return historyForm(row);
        const done = await H.setDeleted({
          noun: 'job history entry', name: row.jobcode + ' effective ' + fmt.date(row.effdate),
          deleted: action === 'delete', rpc: 'jobhistory_set_deleted',
          args: { p_empno: employee.empno, p_jobcode: row.jobcode, p_effdate: row.effdate }
        });
        if (done) await historyList.reload();
      }
    });
    await historyList.reload();
  }

  function drawSection(section) {
    const root = $('hrPanel');
    const configs = {
      employees: {
        table: 'employee', columns: [
          { label: 'Emp No', cell: (r) => '<span class="font-semibold">' + esc(r.empno) + '</span>' },
          { label: 'Last Name', cell: (r) => esc(r.lastname) },
          { label: 'First Name', cell: (r) => esc(r.firstname) },
          { label: 'Gender', cell: (r) => fmt.text(r.gender) },
          { label: 'Hire Date', cell: (r) => fmt.date(r.hiredate) },
          { label: 'Separated', cell: (r) => fmt.date(r.sepdate) }
        ],
        searchText: (r) => [r.empno, r.lastname, r.firstname],
        load: () => H.selectAll('employee',
          'empno, lastname, firstname, gender, birthdate, hiredate, sepdate' + (access.isAdmin ? ', is_deleted, stamp' : ''), 'empno'),
        form: 'employee', right: 'EMPLOYEE'
      },
      jobs: {
        table: 'job', columns: [
          { label: 'Job Code', cell: (r) => '<span class="font-semibold">' + esc(r.jobcode) + '</span>' },
          { label: 'Description', cell: (r) => esc(r.jobdesc), nowrap: false }
        ],
        searchText: (r) => [r.jobcode, r.jobdesc],
        load: () => H.selectAll('job', 'jobcode, jobdesc' + (access.isAdmin ? ', is_deleted, stamp' : ''), 'jobcode'),
        form: 'job', right: 'JOB'
      },
      departments: {
        table: 'department', columns: [
          { label: 'Department Code', cell: (r) => '<span class="font-semibold">' + esc(r.deptcode) + '</span>' },
          { label: 'Department Name', cell: (r) => esc(r.deptname), nowrap: false }
        ],
        searchText: (r) => [r.deptcode, r.deptname],
        load: () => H.selectAll('department', 'deptcode, deptname' + (access.isAdmin ? ', is_deleted, stamp' : ''), 'deptcode'),
        form: 'department', right: 'DEPT'
      }
    };
    const cfg = configs[section];
    root.innerHTML = '<div id="hrList"></div>';
    const type = cfg.form;
    const codeField = type === 'employee' ? 'empno' : type === 'job' ? 'jobcode' : 'deptcode';
    currentList = H.listView({
      mount: $('hrList'),
      access,
      noun: type,
      key: (r) => r[codeField],
      searchText: cfg.searchText,
      columns: cfg.columns,
      load: cfg.load,
      canAdd: access.can(cfg.right + '_ADD'),
      addLabel: 'Add ' + (type === 'employee' ? 'Employee' : type === 'job' ? 'Job' : 'Department'),
      onAdd: () => masterForm(type, null),
      actions: (r) => H.rowActions(r, access, {
        edit: cfg.right + '_EDIT',
        del: cfg.right + '_DELETE',
        extra: type === 'employee' && access.can('JOBHIST_VIEW')
          ? [{ id: 'history', label: 'Job history', tone: 'blue' }] : []
      }),
      async onAction(action, row) {
        if (action === 'edit') return masterForm(type, row);
        if (action === 'history') return showHistory(row);
        const done = await H.setDeleted({
          noun: type, name: row[codeField] + (row.firstname ? ' ' + row.firstname + ' ' + row.lastname : ''),
          deleted: action === 'delete', rpc: type + '_set_deleted',
          args: { ['p_' + codeField]: row[codeField] }
        });
        if (done) await currentList.reload();
      }
    });
    currentList.reload();
  }

  async function init() {
    const ctx = await H.start({ module: 'HR' });
    if (!ctx) return;
    access = ctx.access;
    H.tabStrip('hrTabs', [
      { id: 'employees', label: 'Employees' },
      { id: 'jobs', label: 'Jobs' },
      { id: 'departments', label: 'Departments' }
    ], drawSection, { label: 'Human Resources sections', initial: 'employees' });
    drawSection('employees');
  }

  init();
})();
