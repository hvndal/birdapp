// Renders the app's own globe, with a see-through sky, to art/globe.png.
// Needs the playable preview: python3 docs/brand/globe/fetch.py && python3 docs/brand/world/build.py
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const root = path.resolve(__dirname, '../../..');
const SIZE = 3200;
(async () => {
  let html = fs.readFileSync(path.join(root, 'docs/brand/world/out/wildear-world.html'), 'utf8');
  const swap = (a, b) => { if (!html.includes(a)) throw new Error('globe page changed: ' + a); html = html.split(a).join(b); };
  swap('gl_FragColor=vec4(sky,1.);return;}', 'gl_FragColor=vec4(uRim,exp(-(d-1.)*14.)*.75*(1.-smoothstep(1.05,1.15,d)));return;}');
  swap('gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)', 'gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA)');
  swap('function setCRT(on){crt=on;', 'function setCRT(on){crt=false;'); swap('let crt=true', 'let crt=false');
  swap("center=()=>[W/2,H*(view.selected?.33:native?.40:.46)]", 'center=()=>[W/2,H/2]');
  swap("new Set(['KE','TZ','ZA','MG','FR','ES','GB','IN','CN','JP','AU','BR','US'])",
       "new Set(['KE','TZ','ZA','MG','FR','ES','GB','PT','MA','DZ','NG','GH','SN','CM','CD','AO','ET','EG','DE','IT','NO','SE','BR','AR','PE','CO','VE','BO','CL','US','CA','MX','GL'])");
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: SIZE, height: SIZE }, deviceScaleFactor: 1 });
  page.on('pageerror', e => { throw e; });
  await page.setContent('<!doctype html>', {});
  await page.setContent(html, { waitUntil: 'load' });
  await page.addStyleTag({ content: '#phone{width:100%!important;max-width:none!important;height:100%!important;max-height:none!important;border-radius:0!important}' });
  await page.waitForFunction('window.ready===true', null, { timeout: 180000 });
  const data = await page.evaluate(() => { window.demo({ lon: -28, lat: 14, zoom: 0.96, hour: 18 }); return document.querySelector('#gl').toDataURL('image/png'); });
  fs.writeFileSync(path.join(__dirname, 'art/globe.png'), Buffer.from(data.split(',')[1], 'base64'));
  await browser.close();
})();
