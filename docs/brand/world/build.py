import base64, json, pathlib, sys
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[2]; OUT = HERE / 'out'
sys.path.insert(0, str(ROOT / 'tools'))
from make_terrain import dreamland
world = json.load(open(ROOT / 'App/Resources/world.json'))['countries']
sounds = json.load(open(ROOT / 'App/Resources/catalog.json'))['sounds']
regions = json.load(open(ROOT / 'App/Resources/regions.json'))['regions']
slim = [{'id': g['id'], 'n': g['name'], 'country': g['country'], 'ctr': g['center'], 'r': g['rings']} for g in regions]
data = {'regions': slim, 'countries': [{'c': c['code'], 'n': c['name'], 'ctr': c['center'], 'r': c['rings']} for c in world] + [{'c': 'DREAM', 'n': '', 'ctr': [-130, -40], 'r': [dreamland()]}],
        'critters': [[s['name'], s['country']] for s in sounds], 'decor': [d[:3] for d in json.load(open(OUT / 'decor.json'))]}
def uri(p, mime): return f'data:{mime};base64,' + base64.b64encode(p.read_bytes()).decode()
def js(o): return json.dumps(o, separators=(',', ':'), ensure_ascii=False).replace('</', '<\\/')
template = (HERE / 'tpl.html').read_text()
def fill(featured, payload, fonts):
    page = template
    for key, value in {'__SNIGLET__': uri(ROOT / 'App/Resources/Fonts/Sniglet-Regular.ttf', 'font/ttf') if fonts else '',
                       '__QUICKSAND__': uri(ROOT / 'App/Resources/Fonts/Quicksand-Variable.ttf', 'font/ttf') if fonts else '',
                       '__GROUND__': uri(OUT / 'ground.jpg', 'image/jpeg'), '__SPRITES__': uri(OUT / 'sprites.png', 'image/png'),
                       '__FEATURED__': js(featured), '__DATA__': js(payload)}.items():
        page = page.replace(key, value)
    return page

# The app's copy has no demo content: Swift sends it the countries and the player's progress.
app = fill({}, {'countries': [], 'critters': [], 'decor': data['decor'], 'regions': []}, fonts=False).replace('__DREAM__', js(dreamland()))
(ROOT / 'App/Resources/world.html').write_text(app)
print('app', len(app) // 1024, 'KB')
# The playable preview, with short demo clips and photos fetched by ../globe/fetch.py.
demo = HERE.parent / 'globe/dl/featured.json'
if demo.exists():
    page = fill(json.load(open(demo)), data, fonts=True).replace('__DREAM__', js(dreamland()))
    (OUT / 'wildear-world.html').write_text(page)
    print('preview', len(page) // 1024, 'KB')
