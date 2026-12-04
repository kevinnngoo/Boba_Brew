const { chromium } = require('playwright');
const fs = require('fs');
const dir = __dirname;
(async () => {
  const world = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const views = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
  const outDir = process.argv[4];
  const scale = Number(process.argv[5] || 2);
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: scale });
  const errs = [];
  page.on('pageerror', e => errs.push(String(e))); page.on('console', m => { if (m.type() === 'error') errs.push(m.text()); });
  await page.setContent('<html><body style="margin:0;overflow:hidden"></body></html>');
  await page.addScriptTag({ path: dir + '/node_modules/three/build/three.min.js' });
  await page.addScriptTag({ path: dir + '/render.js' });
  await page.evaluate(w => build(w), world);
  for (const v of views) {
    await page.evaluate(v => window.shot(v.pos, v.target, v.fov), v);
    await page.screenshot({ path: `${outDir}/${v.name}.png` });
    console.log('wrote', v.name);
  }
  if (errs.length) console.log('page errors:', errs.slice(0, 5));
  await browser.close();
})();
