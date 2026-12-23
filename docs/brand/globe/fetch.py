"""Pick one CC0 recording per demo country from the real catalog and fetch a short clip and photo."""
import base64, json, pathlib, subprocess, urllib.request
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[2]
DL = HERE / 'dl'; DL.mkdir(exist_ok=True); UA = {'User-Agent': 'WildEar/0.2 (+https://github.com/hvndal/birdapp)'}
WANT = ['KE', 'ZA', 'MG', 'IN', 'JP', 'ID', 'AU', 'NZ', 'GB', 'FR', 'ES', 'NO', 'US', 'CA', 'MX', 'BR', 'PE', 'AR']
sounds = json.load(open(ROOT / 'App/Resources/catalog.json'))['sounds']
out = {}
def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return r.read()
rank = {'mammals': 0, 'birds': 1, 'frogs': 2, 'animals': 1, 'insects': 3, 'arachnids': 4}
for cc in WANT:
    cand = [s for s in sounds if s['country'] == cc and s['license'].startswith('CC0') and s['photo']]
    cand.sort(key=lambda s: (s['photo']['license'] != 'CC0', rank.get(s['category'], 5), s['name']))
    for s in cand[:4]:
        try:
            raw = DL / (s['id'] + '.bin'); raw.write_bytes(get(s['audioURL']))
            mp3 = DL / (s['id'] + '.mp3')
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(raw), '-t', '7', '-ac', '1', '-ar', '32000',
                            '-b:a', '48k', '-af', 'loudnorm=I=-18:TP=-2', str(mp3)], check=True)
            photo = get(s['photo']['url'].replace('/medium.', '/small.'))
            (DL / (s['id'] + '.jpg')).write_bytes(photo)
            out[cc] = {'name': s['name'], 'sci': s['scientificName'], 'author': s['author'], 'license': s['license'],
                       'photoAuthor': s['photo']['author'], 'photoLicense': s['photo']['license'],
                       'photo': 'data:image/jpeg;base64,' + base64.b64encode(photo).decode(),
                       'audio': 'data:audio/mpeg;base64,' + base64.b64encode(mp3.read_bytes()).decode()}
            print(cc, s['name'], s['category'])
            break
        except Exception as e:
            print(cc, 'skip', s['name'], type(e).__name__)
json.dump(out, open(DL / 'featured.json', 'w'))
print(len(out), 'countries with a clip')
