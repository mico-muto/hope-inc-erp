
const { defineConfig, devices } = require('@playwright/test');

module.exports = defineConfig({
  testDir: './tests',

  // Run tests in sequence for easier debugging.
  fullyParallel: false,

  // Allow extra time for authentication and page loading.
  timeout: 30000,

  expect: {
    timeout: 10000
  },

  reporter: 'list',

  use: {
    baseURL: 'http://127.0.0.1:8000',
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    ...devices['Desktop Chrome']
  },

  projects: [
    {
      name: 'chromium',
      use: {
        ...devices['Desktop Chrome']
      }
    }
  ]
});
