"""웹판 index.html 에서 게임 데이터를 data/*.json 으로 다시 뽑아요.
사용: python3 tools/export_data.py <index.html 경로>
필요: pip install playwright && playwright install chromium
"""
import json, sys, os, http.server, threading, functools
from playwright.sync_api import sync_playwright

NAMES = ("HEROES AUG BRANCH ENEMY IT ITEMS RUNES ACTS DIFF EPIS EPD EPM EPR ELITE AFFIX BOONS SPELLS PET "
         "XPN XPM UNL MERC_COST MB TITLES CORES EVO BOOTS MODS TOWN DMUL A1_MOB UPG PSK MSK GLY GLY2 SUPG LVMAX").split()
src = os.path.abspath(sys.argv[1])
root = os.path.dirname(src)
out = os.path.join(os.path.dirname(__file__), "..", "data")
s = open(src, encoding="utf8").read()
i = s.find("window.__offer=")
hook = "window.__X=()=>{const o={};" + "".join(f"try{{o.{n}={n}}}catch(e){{}}" for n in NAMES) + "return o};"
open(os.path.join(root, "_export.html"), "w", encoding="utf8").write(s[:i] + hook + s[i:])
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 8799), functools.partial(http.server.SimpleHTTPRequestHandler, directory=root))
threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(); pg.goto("http://127.0.0.1:8799/_export.html"); pg.wait_for_timeout(800)
    res = pg.evaluate("""()=>{const X=window.__X();
      const ser=(v,d)=>{if(d>12)return null;
        if(typeof v==='function'){let o={__fn:v.toString().slice(0,600)};if(v.length<=1){try{const r=[1,2,3].map(l=>v(l));if(r.every(x=>typeof x==='string'||typeof x==='number'))o.v=r}catch(e){}}return o}
        if(Array.isArray(v))return v.map(x=>ser(x,d+1));
        if(v&&typeof v==='object'){if(v instanceof Node||v instanceof Image)return null;const o={};for(const k in v)o[k]=ser(v[k],d+1);return o}
        return v};
      const r={};for(const k in X)r[k]=ser(X[k],0);return r}""")
    b.close()
os.remove(os.path.join(root, "_export.html"))
for k, v in res.items():
    json.dump(v, open(os.path.join(out, k.lower() + ".json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
print("저장:", len(res), "개")
