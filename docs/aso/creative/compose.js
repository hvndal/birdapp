// Builds the App Store search-result and product-page art for every locale in copy.json.
//   node docs/aso/creative/globe.js && node docs/aso/creative/compose.js [locale ...]
// Sizes and art safe areas are Apple's "Creative assets specifications" (read 2026-12-26).
const fs = require('fs'), path = require('path');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');
const here = __dirname, root = path.resolve(here, '../../..');
const uri = (p, mime) => `data:${mime};base64,${fs.readFileSync(p).toString('base64')}`;
const copy = require('./copy.json');

const FORMATS = {
  search:    { w: 3840, h: 2560, safe: [836, 765, 2168, 1030], file: 'search.jpg' },
  header:    { w: 3840, h: 1646, safe: [1097, 493, 1646, 661], file: 'header.png' },
  universal: { w: 5244, h: 2950, safe: [1921, 660, 1402, 962], file: 'universal.png' },
};

// globe: centre and radius. pins: [photo, x, y, diameter]. pip: x, y (centre), width.
const LAYOUT = {
  search: {
    globe: [2710, 1340, 880],
    pins: [['bunting', 2230, 910, 280], ['owl', 2860, 930, 290], ['lion', 2230, 1630, 300], ['koala', 2860, 1620, 280],
           ['kea', 3600, 1290, 270], ['indri', 2620, 2250, 270]],
    pip: [1100, 2200, 630],
  },
  header: {
    globe: [1920, 2560, 1700],
    pins: [['bunting', 1215, 1045, 200], ['owl', 1545, 965, 210], ['lion', 2295, 965, 210], ['koala', 2625, 1045, 200],
           ['kea', 560, 1010, 230], ['indri', 3280, 1010, 230]],
    pip: [1920, 1015, 303],
  },
  universal: {
    globe: [2622, 2350, 1260],
    pins: [['bunting', 2075, 1385, 260], ['owl', 3170, 1385, 260], ['lion', 1280, 1780, 360], ['koala', 3960, 1760, 340],
           ['kea', 1150, 800, 310], ['indri', 4100, 850, 300]],
    pip: [2622, 1430, 416],
  },
};

// Pip without the icon's sky, from the icon drawing itself.
const svg = execFileSync('python3', ['-c', 'import sys;src=open(sys.argv[1]).read().split("RENDER_JS")[0];ns={"__file__":sys.argv[1]};exec(src,ns);print(ns["SVG"])', path.join(root, 'tools/make_icon.py')], { encoding: 'utf8' });
const pipSVG = (svg.slice(0, svg.indexOf('<rect')) + svg.slice(svg.indexOf('<g transform="translate(512 522)')))
  .replace(/<svg[^>]*>/, '<svg xmlns="http://www.w3.org/2000/svg" viewBox="40 40 944 920" width="100%">');

const fontFace = (name, file) => `@font-face{font-family:${name};src:url(${uri(path.join(root, 'App/Resources/Fonts', file), 'font/ttf')});font-weight:300 900}`;
const FAMILY = { ja: 'Noto Sans CJK JP', ko: 'Noto Sans CJK KR', 'zh-Hans': 'Noto Sans CJK SC', 'zh-Hant': 'Noto Sans CJK TC', he: 'Noto Sans Hebrew' };

let seed = 7;
const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
function stars(w, h) {
  seed = 7;
  return Array.from({ length: Math.round(w * h / 42000) }, () => {
    const r = random() < .06 ? 7 : random() * 3 + 2;
    return `<circle cx="${(random() * w) | 0}" cy="${(random() * h) | 0}" r="${r.toFixed(1)}" fill="#fff3d9" opacity="${(random() * .6 + .25).toFixed(2)}"/>`;
  }).join('');
}

function waves(x, y, n, colour) {
  return Array.from({ length: n }, (_, i) => {
    const h = [34, 62, 96, 54, 76, 108, 44, 30][i % 8];
    return `<i style="left:${x + i * 30}px;top:${y - h / 2}px;width:16px;height:${h}px;background:${colour}"></i>`;
  }).join('');
}

const art = {};
function html(locale, kind) {
  const { w, h, safe: [sx, sy, sw, sh] } = FORMATS[kind];
  const lay = LAYOUT[kind], t = copy[locale], rtl = locale === 'he';
  const flip = (x) => (rtl && kind === 'search' ? w - x : x);
  const [gx, gy, gr] = lay.globe, side = gr * 3200 / 1382;       // the globe's radius in art/globe.png
  const native = FAMILY[locale];
  const head = native ? `'${native}'` : 'Sniglet', body = native ? `'${native}'` : 'Quicksand';
  let text;
  if (kind === 'search') {
    const x = rtl ? w - (sx + 30) - 920 : sx + 30;
    text = `<div class="copy" style="left:${x}px;top:${sy + 40}px;width:920px;height:${sh - 80}px;text-align:${rtl ? 'right' : 'left'};justify-content:center">
      <h1 data-max="200" data-height="520">${t.search}</h1><p data-max="78">${t.line}</p><small>${t.note}</small></div>`;
  } else {
    const height = kind === 'header' ? 330 : 400, size = kind === 'header' ? 190 : 182;
    text = `<div class="copy" style="left:${sx}px;top:${sy + 30}px;width:${sw}px;height:${height}px;text-align:center;justify-content:center;align-items:center">
      <h1 data-max="${size}" data-height="${height}">${t.hero}</h1></div>`;
  }
  const pins = lay.pins.map(([name, x, y, d]) =>
    `<div class="pin" data-pin="${name}" style="left:${flip(x) - d / 2}px;top:${y - d / 2}px;width:${d}px;height:${d}px;background-image:url(${art[name]});border-width:${Math.round(d * .045)}px;box-shadow:0 0 0 ${Math.round(d * .03)}px #8ff7ff,0 0 ${Math.round(d * .3)}px ${Math.round(d * .04)}px #2ee6ff88,0 ${Math.round(d * .08)}px 0 #0005"></div>`).join('');
  const [px, py, pw] = lay.pip;
  const bars = kind === 'search' ? '' : waves(sx - 420, sy + 170, 9, '#ffb347') + waves(sx + sw + 160, sy + 170, 9, '#7ec8e3');
  return `<!doctype html><html lang="${locale}" dir="${rtl ? 'rtl' : 'ltr'}"><meta charset="utf-8"><style>
  ${fontFace('Sniglet', 'Sniglet-Regular.ttf')}${fontFace('Quicksand', 'Quicksand-Variable.ttf')}
  *{margin:0;padding:0;box-sizing:border-box}
  body{width:${w}px;height:${h}px;overflow:hidden;position:relative;background:radial-gradient(ellipse 75% 85% at ${flip(gx) / w * 100}% ${Math.min(100, gy / h * 100)}%,#4d3a78 0,#2a2050 45%,#14102a 100%)}
  body>*{position:absolute}
  .copy h1,.copy p{word-break:${locale === 'ko' ? 'keep-all' : locale === 'ja' ? 'auto-phrase' : 'normal'}}
  .copy{display:flex;flex-direction:column;gap:40px;color:#fff3d9;text-wrap:balance}
  h1{font:${native ? 900 : 400} 200px/1.12 ${head};text-shadow:0 10px 0 #2e2444,0 0 60px #14102a,0 0 30px #14102a;max-width:100%}
  p{font:700 78px/1.3 ${body};color:#ffd99a;max-width:100%;text-shadow:0 4px 0 #2e2444}
  small{font:700 56px/1.3 ${body};color:#c9b8e8}
  .pin{border-radius:50%;border-style:solid;border-color:#fff0d6;background-size:cover;background-position:center}
  i{position:absolute;border-radius:9px;display:block}
  .scan{inset:0;background:repeating-linear-gradient(to bottom,#0000 0 6px,#0000000e 6px 9px);display:${kind === 'universal' ? 'none' : 'block'}}
  </style><body>
  <svg style="left:0;top:0" width="${w}" height="${h}">${stars(w, h)}</svg>
  <img src="${art.globe}" style="left:${flip(gx) - side / 2}px;top:${gy - side / 2}px;width:${side}px;height:${side}px">
  <div class="scan"></div>
  ${bars}${pins}
  <div id="pip" style="left:${flip(px) - pw / 2}px;top:${py - pw * .5}px;width:${pw}px;filter:drop-shadow(0 ${pw * .04}px 0 #0005)">${pipSVG}</div>
  ${text}</body></html>`;
}

// Shrinks each text until it fits, then reports anything important outside the safe area.
function fit([safe, edge]) {
  for (const el of document.querySelectorAll('h1,p')) {
    let size = +el.dataset.max;
    const tall = () => el.dataset.height ? el.offsetHeight > +el.dataset.height : el.offsetHeight > size * 1.3 * 2.2;
    el.style.fontSize = size + 'px';
    while (size > 40 && (tall() || el.scrollWidth > el.clientWidth + 1)) el.style.fontSize = (size -= 4) + 'px';
  }
  const words = [...document.querySelectorAll('h1,p,small')].flatMap(e => { const g = document.createRange(); g.selectNodeContents(e); return [...g.getClientRects()]; });
  for (const star of document.querySelectorAll('circle')) {
    const s = star.getBoundingClientRect();
    if (words.some(r => s.left < r.right + 20 && s.right > r.left - 20 && s.top < r.bottom + 10 && s.bottom > r.top - 10)) star.remove();
  }
  const [x, y, w, h] = safe, bad = [];
  for (const el of document.querySelectorAll('h1,p,small')) {
    const range = document.createRange(); range.selectNodeContents(el);
    const r = range.getBoundingClientRect();
    if (r.left < x - 2 || r.right > x + w + 2 || r.top < y - 2 || r.bottom > y + h + 2)
      bad.push(`${el.tagName} ${Math.round(r.left)},${Math.round(r.top)}-${Math.round(r.right)},${Math.round(r.bottom)}`);
  }
  const boxes = [...document.querySelectorAll('.pin,#pip')].map(e => e.getBoundingClientRect());
  for (const el of document.querySelectorAll('h1,p,small')) {
    const range = document.createRange(); range.selectNodeContents(el);
    for (const r of range.getClientRects())
      if (boxes.some(b => r.left < b.right && r.right > b.left && r.top < b.bottom && r.bottom > b.top)) bad.push(`${el.tagName} is under a picture`);
  }
  if (edge) for (const r of words) if (edge.rtl ? r.left < edge.x : r.right > edge.x) { bad.push('words run onto the globe'); break; }
  return { bad, headline: parseInt(document.querySelector('h1').style.fontSize, 10) };
}

(async () => {
  art.globe = uri(path.join(here, 'art/globe.png'), 'image/png');
  for (const n of ['bunting', 'owl', 'lion', 'koala', 'indri', 'kea']) art[n] = uri(path.join(here, `art/${n}.jpg`), 'image/jpeg');
  const locales = process.argv.length > 2 ? process.argv.slice(2) : Object.keys(copy);
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  let failed = 0;
  for (const locale of locales) {
    const dir = path.join(here, locale);
    fs.mkdirSync(dir, { recursive: true });
    for (const [kind, f] of Object.entries(FORMATS)) {
      await page.setViewportSize({ width: f.w, height: f.h });
      await page.setContent(html(locale, kind), { waitUntil: 'load' });
      await page.evaluate(() => document.fonts.ready);
      const { bad, headline } = await page.evaluate(fit, [f.safe, kind !== 'search' ? null : { rtl: locale === 'he', x: locale === 'he' ? f.w - LAYOUT.search.globe[0] + LAYOUT.search.globe[2] : LAYOUT.search.globe[0] - LAYOUT.search.globe[2] }]);
      if (bad.length) { failed++; console.log('LAYOUT PROBLEM', locale, kind, bad.join(' | ')); }
      const out = path.join(dir, f.file);
      await page.screenshot(f.file.endsWith('.jpg') ? { path: out, type: 'jpeg', quality: 86 } : { path: out });
      // 256 colours keeps the repository small; Apple asks for PNG here.
      if (f.file.endsWith('.png')) execFileSync('pngquant', ['--force', '--speed', '1', '--strip', '--floyd=0.6', '--output', out, '256', out]);
      console.log(locale, kind, headline + 'px', (fs.statSync(out).size / 1e6).toFixed(2) + ' MB');
    }
  }
  await browser.close();
  process.exitCode = failed ? 1 : 0;
})();
