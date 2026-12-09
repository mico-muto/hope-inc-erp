
const { test, expect } = require('@playwright/test');

test.describe('Login and Dashboard Smoke Tests', () => {

  test('Login page loads and displays required controls', async ({ page }) => {
    await page.goto('/index.html');

    await expect(page.locator('#workEmail')).toBeVisible();
    await expect(page.locator('#workPass')).toBeVisible();
    await expect(page.locator('#btnAction')).toBeVisible();
  });

  test('Approved user can log in and access the dashboard', async ({ page }) => {
    const email = process.env.SMOKE_TEST_EMAIL;
    const password = process.env.SMOKE_TEST_PASSWORD;

    test.skip(
      !email || !password,
      'Set SMOKE_TEST_EMAIL and SMOKE_TEST_PASSWORD to run this test.'
    );

    await page.goto('/index.html');

    await page.locator('#workEmail').fill(email);
    await page.locator('#workPass').fill(password);
    await page.locator('#btnAction').click();

    await expect(page).toHaveURL(/dashboard\.html/, {
      timeout: 30000
    });

    await expect(page.locator('#welcomeHeading')).toBeVisible();
    await expect(page.locator('#quickActions')).toBeVisible();
  });

});
