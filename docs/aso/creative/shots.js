// Frames the simulator screens from the iOS build (run with "shots" ticked) as App Store screenshots.
//   node docs/aso/creative/shots.js <downloaded screens folder> [locale ...]
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const here = __dirname, root = path.resolve(here, '../../..');
const uri = (p, mime) => `data:${mime};base64,${fs.readFileSync(p).toString('base64')}`;

// The iPhone slot with a Dynamic Island, medium display.
const W = 1206, H = 2622;
// In caption order (docs/aso/screenshots/<locale>.json).
// In caption order. The real photos lead, so the page reads as a bird app at a glance.
const SHOTS = ['card', 'cards', 'quiz', 'birds', 'radio', 'map'];
// Store locale to the app's language folder, where they differ.
const APP = { 'en-US': 'en', 'en-GB': 'en', 'en-AU': 'en', 'en-CA': 'en', 'de-DE': 'de', 'es-ES': 'es', 'es-MX': 'es',
  'fr-FR': 'fr', 'fr-CA': 'fr', 'nl-NL': 'nl', no: 'nb' };
const FAMILY = { ja: 'Noto Sans CJK JP', ko: 'Noto Sans CJK KR', 'zh-Hans': 'Noto Sans CJK SC', 'zh-Hant': 'Noto Sans CJK TC', he: 'Noto Sans Hebrew' };
const fontFace = (name, file) => `@font-face{font-family:${name};src:url(${uri(path.join(root, 'App/Resources/Fonts', file), 'font/ttf')});font-weight:300 900}`;

function html(locale, caption, screen) {
  const native = FAMILY[locale];
  const head = native ? `'${native}', Sniglet` : 'Sniglet';
  return `<!doctype html><html lang="${locale}" dir="${locale === 'he' ? 'rtl' : 'ltr'}"><meta charset="utf-8"><style>
  ${fontFace('Sniglet', 'Sniglet-Regular.ttf')}
  *{margin:0;padding:0;box-sizing:border-box}
  body{width:${W}px;height:${H}px;overflow:hidden;position:relative;background:#f7efdf}
  header{position:absolute;left:70px;top:60px;width:${W - 140}px;height:300px;display:flex;align-items:center;justify-content:center;text-align:center}
  h1{font:${native ? 900 : 400} 92px/1.16 ${head};color:#2f2648;text-wrap:balance;max-width:100%;
     word-break:${locale === 'ko' ? 'keep-all' : locale === 'ja' ? 'auto-phrase' : 'normal'}}
  .phone{position:absolute;left:93px;top:400px;width:1020px;padding:16px;border-radius:132px;background:#221c35;box-shadow:0 30px 80px #3b2f5c38}
  .phone img{display:block;width:100%;border-radius:116px}
  </style><body><header><h1>${caption}</h1></header><div class="phone"><img src="${screen}"></div></body></html>`;
}

(async () => {
  const [screens, ...only] = process.argv.slice(2);
  if (!screens) throw new Error('Give the folder with the simulator screens.');
  const captions = path.join(root, 'docs/aso/screenshots');
  const locales = only.length ? only : fs.readdirSync(captions).map((f) => f.replace('.json', ''));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  let failed = 0;
  for (const locale of locales) {
    const words = require(path.join(captions, `${locale}.json`));
    const out = path.join(root, 'fastlane/screenshots', locale);
    fs.mkdirSync(out, { recursive: true });
    for (const [i, shot] of SHOTS.entries()) {
      const file = path.join(screens, APP[locale] || locale, `${shot}.png`);
      await page.setContent(html(locale, words[i], uri(file, 'image/png')), { waitUntil: 'load' });
      await page.evaluate(() => document.fonts.ready);
      // Shrink the caption until it fits its band in at most three lines.
      const fits = await page.evaluate(() => {
        const h = document.querySelector('h1');
        let size = 92;
        const tooBig = () => h.offsetHeight > size * 1.16 * 3 + 2 || h.offsetHeight > 300 || h.scrollWidth > h.clientWidth + 1;
        while (size > 56 && tooBig()) h.style.fontSize = (size -= 4) + 'px';
        return !tooBig();
      });
      if (!fits) { failed++; console.log('CAPTION DOES NOT FIT', locale, shot); }
      await page.screenshot({ path: path.join(out, `${i + 1}_${shot}.jpg`), type: 'jpeg', quality: 84 });
    }
    console.log(locale);
  }
  await browser.close();
  process.exitCode = failed ? 1 : 0;
})();
