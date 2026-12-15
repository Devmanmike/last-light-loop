// Usage: node tools/flow.cjs <url> <outDir> [steps]
// steps: ';'-separated: press:Key | down:Key | up:Key | wait:ms | shot:name | state:label | click:x:y | mouse:dx:dy
const { chromium } = require('/workspace/pw-tools/node_modules/playwright-core');
(async () => {
  const [url, out, steps, vw, vh] = process.argv.slice(2);
  const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', headless: true,
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=no-user-gesture-required'] });
  const ctx = await browser.newContext({ viewport: { width: +(vw || 1280), height: +(vh || 720) } });
  const page = await ctx.newPage();
  const logs = [];
  page.on('console', (m) => { const t = m.text(); if (!/mesh_get_surface|Parameter "m"/.test(t)) logs.push(t); });
  page.on('pageerror', (e) => logs.push('PAGEERROR ' + e.message));
  const t0 = Date.now();
  await page.goto(url, { waitUntil: 'load', timeout: 180000 });
  await page.waitForFunction(() => window.lllState && window.lllState.phase, null, { timeout: 180000 }).catch(() => logs.push('no lllState'));
  console.log('booted in ' + (Date.now() - t0) + 'ms');
  const st = async (label) => { const s = await page.evaluate(() => JSON.stringify(window.lllState)); console.log('STATE ' + label + ' ' + s); };
  for (const step of (steps || '').split(';').filter(Boolean)) {
    const [k, a, b] = step.split(':');
    if (k === 'down') await page.keyboard.down(a);
    else if (k === 'up') await page.keyboard.up(a);
    else if (k === 'press') await page.keyboard.press(a);
    else if (k === 'wait') await page.waitForTimeout(+a);
    else if (k === 'click') await page.mouse.click(+a, +b);
    else if (k === 'shot') await page.screenshot({ path: out + '/' + a + '.png' });
    else if (k === 'state') await st(a);
  }
  console.log(logs.slice(-40).join('\n'));
  await browser.close();
})();
