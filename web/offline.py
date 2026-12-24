"""Crea una página autónoma a partir de los datos locales de docs. Solo biblioteca estándar de Python."""
import base64, json, re, sys
from pathlib import Path
src=Path(__file__).resolve().parent.parent/'docs'
dest=Path(sys.argv[1])
dest.parent.mkdir(exist_ok=True,parents=True)
def enc(file):
    return base64.b64encode((src/file).read_bytes()).decode('ascii')
def read(file):
    return (src/file).read_text(encoding="utf-8")
pack={name:enc('vendor/'+file) for name,file in {
    'loader':'vision_wasm_nosimd_internal.js','wasm':'vision_wasm_nosimd_internal.wasm',
    'module':'vision.mjs','model':'blazeface.tflite'}.items()}
css=read('style.css').replace('url(vendor/manrope.woff2)','url(data:font/woff2;base64,'+enc('vendor/manrope.woff2')+')')
s=read('index.html').replace('href="icon.svg"','href="data:image/svg+xml;base64,'+enc('icon.svg')+'"')
s=s.replace('<link rel="stylesheet" href="style.css">','<style>'+css+'</style>')
s=re.sub(r'<script src="([\w.]+)"></script>',lambda m:'<script>\n'+read(m[1])+'\n</script>',s)
s=s.replace('</head>','<script>window.PulsoBundle='+json.dumps(pack,separators=(',',':'))+';</script>\n</head>')
assert '<script src=' not in s and 'rel="stylesheet"' not in s
dest.write_text(s,encoding='utf-8')
