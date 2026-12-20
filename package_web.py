from pathlib import Path
import shutil, re, json, os
os.chdir(Path(__file__).resolve().parent)
site=Path('site')
site.mkdir(exist_ok=True)
def read(p): return Path(p).read_text(encoding='utf-8-sig')
html=read('stage/index.html')
assert 'const GODOT_THREADS_ENABLED = false;' in html
config=json.loads(re.search(r'const GODOT_CONFIG = (\{.*\});',html)[1])
assert not config['gdextensionLibs'] and not config['args']
for p,size in config['fileSizes'].items():assert Path('stage',p).stat().st_size==size
for f in ['index.js','index.wasm','index.pck','index.audio.worklet.js','index.audio.position.worklet.js']:
 shutil.copyfile('stage/'+f,site/f)
shutil.copyfile('game/market.png',site/'market.png')
shutil.copyfile('web/app.js',site/'app.js')
(site/'index.html').write_text(read('web/index.html').replace('@@CONFIG@@',json.dumps(config,separators=(',',':'))),encoding='utf-8')
(site/'.nojekyll').write_bytes(b'')
shutil.copyfile('NOTICE.txt',site/'NOTICE.txt')
assert b'GDPC' == (site/'index.pck').read_bytes()[:4]
assert not config['ensureCrossOriginIsolationHeaders']
print('Release ready',site.resolve())
