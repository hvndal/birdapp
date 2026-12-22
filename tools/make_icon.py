#!/usr/bin/env python3
"""Draw the WildEar app icon (Pip) as SVG and render it to an opaque 1024x1024 PNG.

Needs Node with Playwright and a Chromium build. Run: python3 tools/make_icon.py
"""
import os
import struct
import subprocess
import tempfile
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

# Pip is drawn on the same 200 x 200 grid as App/Design/PipView.swift, origin at the centre.
EAR = ("M0 0 C-20.5 -3.8 -32 -32 -32 -60 C-32 -81.6 -17.9 -94 0 -94 "
       "C17.9 -94 32 -81.6 32 -60 C32 -32 20.5 -3.8 0 0Z")
INNER = ("M0 -15 C-12 -18 -19 -34 -19 -51 C-19 -72 -11 -81 0 -81 "
         "C11 -81 19 -72 19 -51 C19 -34 12 -18 0 -15Z")


def ear(side):
    return (f'<g transform="translate({side * 28} -8) rotate({side * 34})">'
            f'<path d="{EAR}" fill="url(#ear)"/><path d="{INNER}" fill="url(#inner)"/></g>')


def face(side):
    x = side * 25
    return (f'<ellipse cx="{side * 42}" cy="33" rx="11" ry="6.5" fill="#FF7F6E" opacity=".5"/>'
            f'<ellipse cx="{x}" cy="17" rx="7.5" ry="9.5" fill="#4A3028"/>'
            f'<circle cx="{x + 2.6}" cy="13" r="3" fill="#fff"/>'
            f'<circle cx="{x - 2.6}" cy="21" r="1.4" fill="#fff" opacity=".75"/>'
            f'<ellipse cx="{side * 27}" cy="82" rx="15" ry="9" fill="#FFE0B5"/>')


def sparkle(x, y, r):
    return (f'<path d="M{x} {y - r}Q{x} {y} {x + r} {y}Q{x} {y} {x} {y + r}'
            f'Q{x} {y} {x - r} {y}Q{x} {y} {x} {y - r}Z" fill="#FFF1C9"/>')


SVG = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#4C3A82"/><stop offset=".55" stop-color="#C9709A"/><stop offset="1" stop-color="#FFB86B"/>
  </linearGradient>
  <radialGradient id="halo"><stop offset="0" stop-color="#FFF1C9" stop-opacity=".85"/><stop offset="1" stop-color="#FFF1C9" stop-opacity="0"/></radialGradient>
  <linearGradient id="ear" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FAAC66"/><stop offset="1" stop-color="#E57F4A"/></linearGradient>
  <linearGradient id="inner" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFCDB8"/><stop offset="1" stop-color="#FF8A7A"/></linearGradient>
  <linearGradient id="fur" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFD095"/><stop offset="1" stop-color="#F6A060"/></linearGradient>
</defs>
<rect width="1024" height="1024" fill="url(#sky)"/>
<circle cx="512" cy="560" r="500" fill="url(#halo)"/>
{sparkle(512, 118, 34)}{sparkle(110, 560, 22)}{sparkle(914, 560, 26)}{sparkle(372, 190, 14)}{sparkle(668, 214, 18)}
<path d="M0 838C170 760 330 800 512 836S870 770 1024 812V1024H0Z" fill="#6BAA75"/>
<path d="M0 930C220 868 400 930 560 934S880 876 1024 910V1024H0Z" fill="#3F8262"/>
<ellipse cx="512" cy="916" rx="300" ry="36" fill="#2F254A" opacity=".22"/>
<g transform="translate(512 522) scale(4.55)">
  {ear(-1)}{ear(1)}
  <path d="M-2.4 -24C-4 -40 6 -48 13 -38" fill="none" stroke="#E57F4A" stroke-width="6" stroke-linecap="round"/>
  <path d="M0 -28C43.5 -28 68 2.8 68 40.4C68 74.6 40.8 86 0 86C-40.8 86 -68 74.6 -68 40.4C-68 2.8 -43.5 -28 0 -28Z" fill="url(#fur)"/>
  <ellipse cx="0" cy="66" rx="37" ry="18" fill="#FFF1D8"/>
  <ellipse cx="-30" cy="-10" rx="20" ry="8.5" transform="rotate(-24 -30 -10)" fill="#fff" opacity=".28"/>
  {face(-1)}{face(1)}
  <ellipse cx="0" cy="28" rx="5.5" ry="3.8" fill="#4A3028"/>
  <path d="M-9 36Q0 50 9 36" fill="none" stroke="#4A3028" stroke-width="4" stroke-linecap="round"/>
</g>
</svg>'''

RENDER_JS = """
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  const svg = fs.readFileSync(process.argv[2], 'utf8');
  await page.setContent('<style>html,body{margin:0}svg{display:block}</style>' + svg);
  await page.screenshot({ path: process.argv[3], omitBackground: false });
  await browser.close();
})().catch(e => { console.error(e); process.exit(1); });
"""


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    root = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()
    env["NODE_PATH"] = os.pathsep.join(p for p in (env.get("NODE_PATH"), root) if p)
    with tempfile.TemporaryDirectory() as tmp:
        svg, js = Path(tmp, "icon.svg"), Path(tmp, "render.js")
        svg.write_text(SVG)
        js.write_text(RENDER_JS)
        subprocess.run(["node", str(js), str(svg), str(OUT)], check=True, env=env)
    width, height, depth, colour = struct.unpack(">IIBB", OUT.read_bytes()[16:26])
    # Colour type 2 is RGB without alpha, which the App Store requires.
    if (width, height, depth, colour) != (1024, 1024, 8, 2):
        raise SystemExit(f"bad icon: {width}x{height} depth {depth} colour type {colour}")
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
