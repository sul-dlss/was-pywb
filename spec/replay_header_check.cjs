// Standalone browser regression against a locally running pywb instance.
const assert = require('node:assert/strict');
const { chromium } = require('playwright-core');
const axe = require('axe-core');

async function main() {
  const origin = process.env.PYWB_TEST_ORIGIN || 'http://localhost:8080';
  const url = origin + '/was/20220510010324/https://apod.nasa.gov/apod/astropix.html';
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_EXECUTABLE_PATH || undefined,
  });

  try {
    const page = await browser.newPage({ viewport: { width: 1000, height: 900 }, serviceWorkers: 'block' });
    await page.route('**/*', (route) => {
      if (new URL(route.request().url()).origin === new URL(origin).origin) {
        return route.continue();
      }
      return route.abort();
    });
    await page.goto(url);
    await page.locator('.top-navbar #theurl').waitFor();
    await page.locator('.top-navbar button[title="Next capture"]').waitFor();
    await page.addScriptTag({ content: axe.source });

    const failures = [];
    for (const width of [992, 1000, 1200, 1280, 1440, 1600, 1920]) {
      await page.setViewportSize({ width, height: 900 });
      const bounds = await page.locator('.top-navbar').evaluate((nav) => {
        return [...nav.querySelectorAll('#logo-img, #theurl, #navbarCollapse button')]
          .filter((node) => node.getClientRects().length)
          .map((node) => {
            const rect = node.getBoundingClientRect();
            const hit = document.elementFromPoint(rect.left + rect.width / 2, rect.top + rect.height / 2);
            return { name: node.id || node.title, left: rect.left, right: rect.right, width: rect.width, reachable: node.contains(hit) };
          });
      });
      assert.ok(bounds.length >= 6, 'expected logo, URL input, and capture controls');
      const overflow = bounds.filter((item) => item.left < -1 || item.right > width + 1 || item.width <= 0 || !item.reachable);
      const violations = await page.evaluate(async () => {
        const result = await axe.run('.top-navbar', { runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] } });
        return result.violations.map(({ id, nodes }) => ({ id, targets: nodes.map(({ target }) => target) }));
      });
      console.log(JSON.stringify({ width, overflow, violations }));
      if (overflow.length) failures.push(width);
      // The upstream Print control currently has an invalid aria-pressed value.
      // Do not introduce any additional A/AA violations in the replay header.
      assert.deepEqual(violations.filter(({ id, targets }) =>
        id !== 'aria-valid-attr-value' ||
        targets.some((target) => target.join(' ') !== 'button[title="Print"]')
      ), []);

      assert.equal(await page.locator('#theurl').inputValue(), 'https://apod.nasa.gov/apod/astropix.html');
      await page.locator('#theurl').focus();
      assert.equal(await page.locator('#theurl').evaluate((node) => node === document.activeElement), true);
    }
    assert.deepEqual(failures, [], 'replay header controls must fit within the viewport');
  } finally {
    await browser.close();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
