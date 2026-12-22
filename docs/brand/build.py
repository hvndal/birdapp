#!/usr/bin/env python3
"""Build brand-board.html and screenshots.html (concept mockups). Run: python3 docs/brand/build.py"""
import base64
import io
import re
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ICON = (HERE.parent.parent / "tools/make_icon.py").read_text()
ns = {}
exec(compile(ICON.split("RENDER_JS")[0].replace("Path(__file__)", "Path('tools/x')"), "icon", "exec"), ns)
SVG = ns["SVG"]
_n = 0


def pip(size, x, y, icon=False, radius=0):
    """The app icon (with sky), or Pip alone, from tools/make_icon.py. Ids are made unique per copy."""
    global _n
    _n += 1
    s = SVG
    if icon:
        vb = "0 0 1024 1024"
    else:
        s = s[:s.index("<rect")] + s[s.index('<g transform="translate(512 522)'):]
        vb = "92 80 840 850"
    for i in ("sky", "halo", "ear", "inner", "fur"):
        s = s.replace(f'id="{i}"', f'id="{i}{_n}"').replace(f"url(#{i})", f"url(#{i}{_n})")
    h = size if icon else round(size * 850 / 840)
    r = f"border-radius:{radius}px;overflow:hidden;" if radius else ""
    s = re.sub(r'<svg[^>]*>', f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{h}" viewBox="{vb}">', s, count=1)
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{size}px;height:{h}px;{r}">{s}</div>'


def app_icon(x, y, size):
    """The shipped icon PNG, embedded: the Express importer drops parts of the icon's SVG."""
    im = Image.open(HERE.parent.parent / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
    buf = io.BytesIO()
    im.resize((size * 2, size * 2), Image.LANCZOS).save(buf, "PNG", optimize=True)
    data = base64.b64encode(buf.getvalue()).decode()
    return (f'<img alt="WildEar app icon" src="data:image/png;base64,{data}" style="position:absolute;left:{x}px;'
            f'top:{y}px;width:{size}px;height:{size}px;border-radius:90px">')


def box(x, y, w, h, bg, r=0, extra=""):
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;height:{h}px;background:{bg};border-radius:{r}px;{extra}"></div>'


def text(x, y, w, t, size, color="#3A2E2A", head=False, align="left", bold=False):
    fam = "sniglet,sans-serif" if head else "quicksand,sans-serif"
    wt = 700 if bold else 400
    return (f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;font-family:{fam};font-size:{size}px;'
            f'line-height:1.25;font-weight:{wt};color:{color};text-align:{align}">{t}</div>')


def wave(x, y, w, h, color):
    n, step = 24, w / 24
    hs = [.35, .6, .9, .55, .75, 1, .45, .3]
    return "".join(box(round(x + i * step), round(y + h * (1 - hs[i % 8]) / 2), round(step * .55),
                       round(h * hs[i % 8]), color, round(step * .3)) for i in range(n))


def slide(w, h, bg, body):
    return (f'<section class="slide" data-canvas-width="{w}" data-canvas-height="{h}" '
            f'style="position:relative;width:{w}px;height:{h}px;overflow:hidden;background:{bg}">{body}</section>')


def doc(title, w, h, slides):
    return (f'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{title}</title>'
            f'<meta name="hz:slide-selector" content=".slide"><meta name="hz:canvas-width" content="{w}">'
            f'<meta name="hz:canvas-height" content="{h}"><link rel="stylesheet" href="https://use.typekit.net/mto1yyv.css">'
            f'<style>html,body{{margin:0;padding:0}}svg{{display:block}}</style></head><body>{"".join(slides)}</body></html>\n')


PALETTE = [("Cream", "#FFF6E5"), ("Sunrise", "#FFB347"), ("Peach", "#FF8A7A"), ("Moss", "#6BAA75"),
           ("Sky", "#7EC8E3"), ("Plum", "#3B2F5C"), ("Ink", "#3A2E2A")]


def board():
    b = box(0, 0, 1600, 300, "#3B2F5C")
    b += text(80, 66, 900, "WildEar", 120, "#FFF6E5", head=True)
    b += text(84, 220, 900, "Brand board: warm, cozy sound collecting", 32, "#FFF6E5")
    b += pip(247, 1297, 30)
    b += text(80, 345, 500, "App icon", 36, head=True) + app_icon(80, 410, 400)
    b += text(560, 345, 500, "Pip, the listener", 36, head=True) + box(560, 410, 420, 400, "#FFFDF7", 40) + pip(346, 597, 436)
    b += text(1060, 345, 460, "Type", 36, head=True)
    b += text(1060, 410, 460, "Sniglet", 96, "#3B2F5C", head=True)
    b += text(1060, 525, 460, "Headlines and critter names", 26)
    b += text(1060, 600, 460, "Quicksand", 72, "#3B2F5C", bold=True)
    b += text(1060, 700, 460, "Body text, hints and labels. Listen to the very end to collect a voice.", 26)
    b += text(80, 870, 500, "Colour", 36, head=True)
    for i, (name, hexv) in enumerate(PALETTE):
        x = 80 + i * 208
        b += box(x, 935, 192, 160, hexv, 32, "box-shadow:0 6px 16px rgba(58,46,42,.15);")
        b += text(x, 1108, 192, name, 28, head=True, align="center") + text(x, 1146, 192, hexv, 22, align="center")
    return doc("WildEar brand board", 1600, 1200, [slide(1600, 1200, "#FFF6E5", b)])


def frame(bg, headline, sub, ink, screen):
    """Headline, then a simple phone holding a 1010-wide screen."""
    b = text(90, 130, 1110, headline, 92, ink, head=True, align="center")
    b += text(140, 440, 1010, sub, 46, ink, align="center", bold=True)
    b += box(110, 610, 1070, 2070, "#2A2140", 140)
    b += box(140, 640, 1010, 2010, "#FFF6E5", 112)
    b += box(495, 672, 300, 70, "#2A2140", 35)
    b += screen
    b += text(0, 2715, 1290, "Concept mockup. Not a screenshot of the finished app.", 32, ink, align="center")
    return slide(1290, 2796, bg, b)


CARD = "box-shadow:0 10px 24px rgba(58,46,42,.12);"


def home():
    s = box(180, 790, 930, 330, "#FFFDF7", 56, CARD) + pip(235, 188, 820)
    s += text(440, 850, 640, "Good morning", 68, head=True)
    s += text(440, 950, 620, "Who shall we listen for today?", 38)
    s += wave(440, 1045, 620, 50, "#FFB347")
    s += box(180, 1150, 930, 240, "#FFFDF7", 48, CARD) + box(210, 1180, 180, 180, "#7FD1AE", 36) + wave(230, 1230, 140, 80, "#FFF6E5")
    s += text(420, 1185, 640, "Today's visitor", 32) + text(420, 1232, 660, "Spring peeper", 56, head=True)
    s += text(420, 1310, 660, "Singing by the pond", 36)
    worlds = [("Meadow", "Birds", "#7EC8E3"), ("Forest", "Mammals", "#E08E54"), ("Barnyard", "Animals", "#FFB347"),
              ("Garden", "Insects", "#A8CF6A"), ("Cobweb Nook", "Arachnids", "#9C88C9"), ("Pond", "Frogs", "#7FD1AE"),
              ("Shore", "Ocean", "#63C5C9"), ("Dreamland", "Fantasy", "#FF9FB2")]
    for i, (name, kind, c) in enumerate(worlds):
        x, y = 180 + (i % 2) * 475, 1425 + (i // 2) * 290
        s += box(x, y, 455, 270, "#FFFDF7", 48, CARD) + box(x, y, 455, 130, c, 48) + wave(x + 120, y + 30, 215, 70, "#FFF6E5")
        s += text(x + 30, y + 145, 400, name, 46, head=True) + text(x + 30, y + 208, 400, kind, 32)
    return frame("#FFB347", "Eight little worlds to explore", "Meadow, pond, shore and more", "#3B2F5C", s)


def critter():
    s = text(180, 790, 930, "Pond", 44, head=True, align="center")
    s += box(200, 880, 890, 1610, "#FFFDF7", 64, CARD + "border:6px solid #6BAA75;box-sizing:border-box;")
    s += box(245, 925, 800, 620, "linear-gradient(135deg,#7FD1AE,#2F7D74)", 48) + pip(408, 441, 1020)
    s += wave(285, 1450, 720, 70, "#FFF6E5")
    s += text(245, 1600, 800, "Spring peeper", 80, head=True, align="center")
    s += text(245, 1710, 800, "Pseudacris crucifer", 38, align="center")
    s += text(280, 1790, 730, "A tiny voice with a big evening song.", 42, align="center")
    s += box(495, 1940, 300, 84, "#FFB347", 42) + text(495, 1955, 300, "Heard", 40, "#3B2F5C", align="center", bold=True)
    s += box(545, 2080, 200, 200, "#FFB347", 100, CARD)
    s += ('<div style="position:absolute;left:610px;top:2130px;width:90px;height:100px"><svg xmlns="http://www.w3.org/2000/svg" '
          'width="90" height="100" viewBox="0 0 90 100"><path d="M5 0L90 50L5 100Z" fill="#3B2F5C"/></svg></div>')
    s += text(280, 2330, 730, "Tap to listen again.", 38, align="center")
    return frame("#6BAA75", "Collect every voice you hear", "Listen to the end to add it to your Sound Book", "#FFF6E5", s)


def quiz():
    s = text(180, 800, 930, "Guess the sound", 44, head=True, align="center") + pip(370, 460, 910)
    s += text(180, 1300, 930, "Who could that be?", 68, head=True, align="center")
    s += box(525, 1440, 240, 240, "#7EC8E3", 120, CARD) + wave(565, 1510, 165, 100, "#3B2F5C")
    s += wave(250, 1730, 790, 90, "#6BAA75")
    for i, name in enumerate(["Spring peeper", "Field cricket", "Barn owl", "Humpback whale"]):
        y = 1880 + i * 165
        s += box(200, y, 890, 140, "#FFFDF7", 40, CARD) + text(245, y + 42, 800, name, 46, bold=True)
    return frame("#3B2F5C", "Who's that singing?", "A gentle guessing game with Pip", "#FFF6E5", s)


(HERE / "brand-board.html").write_text(board())
(HERE / "screenshots.html").write_text(doc("WildEar App Store concept mockups", 1290, 2796, [home(), critter(), quiz()]))
