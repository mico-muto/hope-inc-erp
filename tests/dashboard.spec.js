const { test, expect } = require('@playwright/test');
const path = require('path');

const MODULES = [
  { code: 'CUSTOMER', label: 'Customers', href: 'customers.html', built: true, icon: 'customers' },
  { code: 'PRODUCT', label: 'Products', href: 'products.html', built: true, icon: 'products' },
  { code: 'HR', label: 'Human Resources', href: 'hr.html', built: true, icon: 'hr' },
  { code: 'SALES', label: 'Sales', href: 'sales.html', built: true, icon: 'sales' },
  { code: 'REPORTS', label: 'Reports', href: 'reports.html', built: true, icon: 'reports' }
];
const ADMIN_ITEMS = [
  { code: 'USERS', label: 'User Management', href: 'users.html', built: true, icon: 'users', roles: ['superadmin', 'admin'] },
  { code: 'AUDIT', label: 'Audit Log', href: 'audit.html', built: true, icon: 'audit', roles: ['superadmin'] }
];

const DASHBOARD_HTML = `
  <main id="pageContent">
    <h2 id="welcomeHeading"></h2>
    <p id="welcomeSubtext"></p>
    <section id="userOverview" class="hidden">
      <h3 id="userOverviewTitle"></h3>
      <p id="userOverviewText"></p>
      <div id="userSummaryCards" class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3"></div>
    </section>
    <section id="statCards" class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3"></section>
    <section id="activityPanel">
      <p id="activityDescription"></p>
      <a id="activityAuditLink" href="audit.html" class="hidden">View full audit log</a>
      <p id="activityStatus" role="status"></p>
      <ul id="activityRows" class="hidden"></ul>
    </section>
    <h3 id="quickActionsHeading"></h3>
    <div id="moduleAccessNotice" class="hidden">
      <p id="moduleAccessTitle"></p>
      <p id="moduleAccessText"></p>
    </div>
    <div id="quickActions" class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3"></div>
  </main>`;

async function loadUserDashboard(page, allowedModules, role = 'user', activityRows = []) {
  await page.setContent(DASHBOARD_HTML);
  await page.evaluate(({ allowedModules, modules }) => {
    const allowed = new Set(allowedModules);
    window.Hope = {
      $: (id) => document.getElementById(id),
      esc: (value) => String(value ?? ''),
      friendlyError: (error) => error.message || String(error),
      icon: () => '<svg aria-hidden="true"></svg>',
      MODULES: modules,
      ADMIN_ITEMS,
      rpcCalls: [],
      sb: {
        rpc: async (name, args) => {
          window.Hope.rpcCalls.push({ name, args });
          return {
            data: {
              customers: 12,
              products: 7,
              employees: 4,
              sales: 3,
              open_sales: 1,
              revenue_month: 100,
              recent_activity: activityRows
            },
            error: null
          };
        }
      },
      start: async () => ({
        access: {
          role,
          roleLabel: role[0].toUpperCase() + role.slice(1),
          firstName: 'Alex',
          isSuperadmin: role === 'superadmin',
          canView: (code) => allowed.has(code)
        }
      })
    };
  }, { allowedModules, modules: MODULES });

  await page.addScriptTag({ path: path.join(__dirname, '..', 'js', 'dashboard.js') });
  await expect(page.locator('#quickActionsHeading')).not.toBeEmpty();
}

test('User with no module rights gets a useful empty dashboard', async ({ page }) => {
  await loadUserDashboard(page, []);

  await expect(page.locator('#welcomeHeading')).toHaveText('Welcome back, Alex!');
  await expect(page.locator('#userOverview')).not.toHaveClass(/hidden/);
  await expect(page.locator('#userSummaryCards')).toContainText('0');
  await expect(page.locator('#moduleAccessNotice')).not.toHaveClass(/hidden/);
  await expect(page.locator('#moduleAccessText')).toContainText('Ask your Admin or Superadmin');
  await expect(page.locator('#quickActionsHeading')).toHaveText('Your modules');
  await expect(page.locator('#quickActions a')).toHaveCount(0);
  await expect(page.locator('#quickActions')).not.toContainText('Locked');
  await expect(page.locator('#statCards')).toHaveClass(/hidden/);
});

test('User sees only assigned modules and their permitted statistics', async ({ page }) => {
  await loadUserDashboard(page, ['CUSTOMER', 'SALES']);

  await expect(page.locator('#userSummaryCards')).toContainText('2');
  await expect(page.locator('#moduleAccessNotice')).toHaveClass(/hidden/);
  await expect(page.locator('#quickActions a')).toHaveCount(2);
  await expect(page.locator('#quickActions a[href="customers.html"]')).toBeVisible();
  await expect(page.locator('#quickActions a[href="sales.html"]')).toBeVisible();
  await expect(page.locator('#quickActions')).not.toContainText('Products');
  await expect(page.locator('#quickActions')).not.toContainText('Locked');
  await expect(page.locator('#statCards')).not.toHaveClass(/hidden/);
  await expect(page.locator('#stat-customers')).toHaveText('12');
  await expect(page.locator('#stat-sales')).toHaveText('3');
  await expect(page.locator('#stat-revenue_month')).toHaveText('$100.00');
  await expect(page.locator('#stat-products')).toHaveCount(0);
});

test('User dashboard shows only personal activity summaries', async ({ page }) => {
  await loadUserDashboard(page, ['CUSTOMER'], 'user', [{
    id: 1, table_name: 'customer', row_key: null, action: 'CREATED',
    changed_by: null, changed_at: '2026-12-10T00:00:00Z'
  }]);

  await expect(page.locator('#activityRows')).toContainText('Created Customers');
  await expect(page.locator('#activityRows')).not.toContainText('C-001');
  await expect(page.locator('#activityRows')).not.toContainText('@');
  await expect(page.locator('#activityDescription')).toContainText('Only activity made by your account');
  await expect(page.locator('#activityAuditLink')).toHaveClass(/hidden/);
  expect((await page.evaluate(() => window.Hope.rpcCalls)).map((call) => call.name)).toEqual(['dashboard_stats']);
});

test('Admin dashboard keeps activity personal and exposes only admin tools', async ({ page }) => {
  await loadUserDashboard(page, MODULES.map((module) => module.code), 'admin', [{
    id: 2, table_name: 'app_user', row_key: null, action: 'EDITED',
    changed_by: null, changed_at: '2026-12-10T00:00:00Z'
  }]);

  await expect(page.locator('#userOverview')).toHaveClass(/hidden/);
  await expect(page.locator('#quickActions a[href="users.html"]')).toBeVisible();
  await expect(page.locator('#quickActions a[href="audit.html"]')).toHaveCount(0);
  await expect(page.locator('#activityRows')).toContainText('Updated Accounts');
  await expect(page.locator('#activityRows')).not.toContainText('@');
  await expect(page.locator('#activityAuditLink')).toHaveClass(/hidden/);
});

test('Superadmin dashboard shows system activity and links to full audit details', async ({ page }) => {
  await loadUserDashboard(page, MODULES.map((module) => module.code), 'superadmin', [{
    id: 3, table_name: 'customer', row_key: 'C-001', action: 'DELETED',
    changed_by: 'admin@example.test', changed_at: '2026-12-10T00:00:00Z'
  }]);

  await expect(page.locator('#quickActions a[href="users.html"]')).toBeVisible();
  await expect(page.locator('#quickActions a[href="audit.html"]')).toBeVisible();
  await expect(page.locator('#activityRows')).toContainText('Marked inactive Customers · C-001');
  await expect(page.locator('#activityRows')).toContainText('admin@example.test');
  await expect(page.locator('#activityAuditLink')).toBeVisible();
  await expect(page.locator('#activityDescription')).toContainText('before-and-after details');
});
