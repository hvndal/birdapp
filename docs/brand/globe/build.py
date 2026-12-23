import base64, json, pathlib
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[2]
world = json.load(open(ROOT / 'App/Resources/world.json'))['countries']
sounds = json.load(open(ROOT / 'App/Resources/catalog.json'))['sounds']
data = {'countries': [{'c': c['code'], 'n': c['name'], 'k': c['continent'], 'ctr': c['center'], 'r': c['rings']} for c in world],
        'critters': [[s['name'], s['lat'], s['lon'], s['category'], s['country']] for s in sounds if s['lat'] is not None]}
def uri(p): return 'data:font/ttf;base64,' + base64.b64encode(p.read_bytes()).decode()
def js(o): return json.dumps(o, separators=(',', ':'), ensure_ascii=False).replace('</', '<\\/')
html = (HERE / 'tpl.html').read_text()
html = html.replace('__SNIGLET__', uri(ROOT / 'App/Resources/Fonts/Sniglet-Regular.ttf'))
html = html.replace('__QUICKSAND__', uri(ROOT / 'App/Resources/Fonts/Quicksand-Variable.ttf'))
html = html.replace('__FEATURED__', js(json.load(open(HERE / 'dl/featured.json')))).replace('__DATA__', js(data))
(HERE / 'wildear-globe.html').write_text(html)
print(len(html) // 1024, 'KB')
