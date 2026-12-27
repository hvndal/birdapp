// Builds the App Store search-result and product-page art for every locale in copy.json.
//   node docs/aso/creative/compose.js [locale ...]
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

// Photo tiles: [bird, x, y, width]. They look like the app's sound cards: a photo, a play button, a waveform.
const LAYOUT = {
  search: [['bunting', 1960, 700, 540], ['goldfinch', 2530, 830, 540], ['jay', 1960, 1420, 540], ['owl', 2530, 1550, 540],
           ['grosbeak', 3120, 420, 540], ['swallow', 3120, 1140, 540], ['redstart', 3120, 1860, 540], ['oriole', 1960, -20, 540],
           ['kingfisher', 2530, 110, 540], ['kea', 1960, 2140, 540], ['chickadee', 2530, 2270, 540]],
  header: [['bunting', 1110, 830, 300], ['goldfinch', 1446, 830, 300], ['jay', 1782, 830, 300], ['owl', 2118, 830, 300], ['grosbeak', 2454, 830, 300],
           ['swallow', 774, 830, 300], ['redstart', 2790, 830, 300], ['oriole', 438, 830, 300], ['kingfisher', 3126, 830, 300],
           ['kea', 102, 830, 300], ['chickadee', 3462, 830, 300], ['avocet', 270, 300, 300], ['macaw', 606, 300, 300], ['puffbird', 2934, 300, 300], ['bunting', 3270, 300, 300]],
  universal: [['redstart', 1208, 1000, 330], ['grosbeak', 1565, 1000, 330], ['bunting', 1922, 1000, 330], ['goldfinch', 2279, 1000, 330], ['jay', 2636, 1000, 330], ['owl', 2993, 1000, 330], ['swallow', 3350, 1000, 330], ['oriole', 3707, 1000, 330],
              ['kingfisher', 1565, 1470, 330], ['kea', 1922, 1470, 330], ['chickadee', 2279, 1470, 330], ['avocet', 2636, 1470, 330], ['puffbird', 2993, 1470, 330], ['macaw', 3350, 1470, 330]],
};

const fontFace = (name, file) => `@font-face{font-family:${name};src:url(${uri(path.join(root, 'App/Resources/Fonts', file), 'font/ttf')});font-weight:300 900}`;
const FAMILY = { ja: 'Noto Sans CJK JP', ko: 'Noto Sans CJK KR', 'zh-Hans': 'Noto Sans CJK SC', 'zh-Hant': 'Noto Sans CJK TC', he: 'Noto Sans Hebrew' };

const BARS = [30, 58, 84, 46, 70, 96, 52, 34, 62, 40];
function tile([name, x, y, w], rtl, full) {
  const left = rtl ? full - x - w : x, strip = w * .24, r = w * .09;
  const bars = BARS.map((h, i) => `<b style="height:${h}%;background:${i < 4 ? '#e8743b' : '#cbbfae'}"></b>`).join('');
  return `<div class="tile" style="left:${left}px;top:${y}px;width:${w}px;height:${w + strip}px;border-radius:${r}px;padding:${w * .035}px">
    <div class="photo" style="height:${w * .93}px;background-image:url(${art[name]});border-radius:${r * .7}px"></div>
    <div class="player" style="height:${strip}px;gap:${w * .05}px;padding:0 ${w * .03}px">
      <span style="width:${strip * .66}px;height:${strip * .66}px"><svg viewBox="0 0 24 24" width="100%"><path d="M8 5l12 7-12 7z" fill="#3b2f5c"/></svg></span>
      <div class="wave" style="height:${strip * .7}px;gap:${w * .017}px">${bars}</div></div></div>`;
}

const art = {};
function html(locale, kind) {
  const { w, h, safe: [sx, sy, sw, sh] } = FORMATS[kind];
  const t = copy[locale], rtl = locale === 'he';
  const native = FAMILY[locale];
  const head = native ? `'${native}', Sniglet` : 'Sniglet', body = native ? `'${native}', Quicksand` : 'Quicksand';
  let text;
  if (kind === 'search') {
    const x = rtl ? w - (sx + 20) - 1000 : sx + 20;
    text = `<div class="copy" style="left:${x}px;top:${sy + 20}px;width:1000px;height:${sh - 40}px;text-align:${rtl ? 'right' : 'left'};justify-content:center">
      <h1 data-max="190" data-height="560">${t.hero}</h1><p data-max="76">${t.line}</p><small>${t.note}</small></div>`;
  } else {
    const height = kind === 'header' ? 280 : 240, size = kind === 'header' ? 170 : 180;
    text = `<div class="copy" style="left:${sx}px;top:${sy + (kind === 'header' ? 10 : 30)}px;width:${sw}px;height:${height}px;text-align:center;justify-content:center;align-items:center">
      <h1 data-max="${size}" data-height="${height}">${t.hero}</h1></div>`;
  }
  return `<!doctype html><html lang="${locale}" dir="${rtl ? 'rtl' : 'ltr'}"><meta charset="utf-8"><style>
  ${fontFace('Sniglet', 'Sniglet-Regular.ttf')}${fontFace('Quicksand', 'Quicksand-Variable.ttf')}
  *{margin:0;padding:0;box-sizing:border-box}
  body{width:${w}px;height:${h}px;overflow:hidden;position:relative;background:#f7efdf}
  body>*{position:absolute}
  .copy h1,.copy p{word-break:${locale === 'ko' ? 'keep-all' : locale === 'ja' ? 'auto-phrase' : 'normal'}}
  .copy{display:flex;flex-direction:column;gap:40px;color:#2f2648;text-wrap:balance}
  h1{font:${native ? 900 : 400} 190px/1.12 ${head};max-width:100%}
  p{font:700 76px/1.3 ${body};color:#5c4a78;max-width:100%}
  small{font:700 52px/1.3 ${body};color:#6f5f85}
  .tile{background:#fffdf7;box-shadow:0 18px 50px #3b2f5c2e}
  .photo{background-size:cover;background-position:center}
  .player{display:flex;align-items:center;direction:ltr}
  .player span{border-radius:50%;background:#ffb347;display:flex;align-items:center;justify-content:center;padding:2%;flex:none}
  .player span svg{width:55%;margin-left:6%}
  .wave{flex:1;display:flex;align-items:center}
  b{flex:1;border-radius:99px;display:block}
  </style><body>
  ${LAYOUT[kind].map((l) => tile(l, rtl && kind === 'search', w)).join('')}
  ${text}</body></html>`;
}

// Shrinks each text until it fits, then reports anything important outside the safe area.
function fit(safe) {
  for (const el of document.querySelectorAll('h1,p')) {
    let size = +el.dataset.max;
    const tall = () => el.dataset.height ? el.offsetHeight > +el.dataset.height : el.offsetHeight > size * 1.3 * 2.2;
    el.style.fontSize = size + 'px';
    while (size > 40 && (tall() || el.scrollWidth > el.clientWidth + 1)) el.style.fontSize = (size -= 4) + 'px';
  }
  const words = [...document.querySelectorAll('h1,p,small')].flatMap(e => { const g = document.createRange(); g.selectNodeContents(e); return [...g.getClientRects()]; });
  const [x, y, w, h] = safe, bad = [];
  for (const el of document.querySelectorAll('h1,p,small')) {
    const range = document.createRange(); range.selectNodeContents(el);
    const r = range.getBoundingClientRect();
    if (r.left < x - 2 || r.right > x + w + 2 || r.top < y - 2 || r.bottom > y + h + 2)
      bad.push(`${el.tagName} ${Math.round(r.left)},${Math.round(r.top)}-${Math.round(r.right)},${Math.round(r.bottom)}`);
  }
  const boxes = [...document.querySelectorAll('.tile')].map(e => e.getBoundingClientRect());
  for (const el of document.querySelectorAll('h1,p,small')) {
    const range = document.createRange(); range.selectNodeContents(el);
    for (const r of range.getClientRects())
      if (boxes.some(b => r.left < b.right && r.right > b.left && r.top < b.bottom && r.bottom > b.top)) bad.push(`${el.tagName} is under a picture`);
  }
  return { bad, headline: parseInt(document.querySelector('h1').style.fontSize, 10) };
}

(async () => {
  for (const n of new Set(Object.values(LAYOUT).flat().map((l) => l[0]))) art[n] = uri(path.join(here, `art/${n}.jpg`), 'image/jpeg');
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
      const { bad, headline } = await page.evaluate(fit, f.safe);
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
