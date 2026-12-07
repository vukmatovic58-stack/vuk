#!/usr/bin/env python3
"""LocalBluff — serve the BLUFF JSON bundles for the Arena Builder plugin.

Opens on 0.0.0.0:8099 so the Arena preview URL works from the user's browser.
The page gives one textarea per script, pre-filled and pre-selected, so the
only manual step is Ctrl+A / Ctrl+C / Ctrl+V into the plugin.
"""
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8099

BUNDLES = [
    ("Bluff", "1_BluffWorld.json", "1_BluffWorld.json", "builds the room, the table, the candles"),
    ("Bluff", "2_BluffManager.json", "2_BluffManager.json", "runs the duel, the bot, the scores"),
    ("Bluff", "3_BluffClient.json", "3_BluffClient.json", "HUD, cards, camera"),
]


def read(name):
    path = os.path.join(ROOT, name)
    if not os.path.exists(path):
        return None
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def page():
    rows = []
    for i, (game, name, path, what) in enumerate(BUNDLES, 1):
        body = read(path)
        if body is None:
            rows.append(
                '<article class="card miss"><h3>%d. %s</h3><p>missing %s — run '
                "<code>python3 tools/build.py</code></p></article>" % (i, name, path)
            )
            continue
        size = len(body.encode("utf-8"))
        rows.append(
            """<article class="card">
  <div class="head">
    <h3>%d. %s</h3>
    <span class="size">%s KB</span>
    <button class="copy" data-i="%d">Copy</button>
  </div>
  <p class="what">%s</p>
  <textarea id="t%d" readonly spellcheck="false" rows="6">%s</textarea>
</article>"""
            % (i, name, "%.1f" % (size / 1024.0), i, what, i, esc(body))
        )

    html = ("""<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>BLUFF — build files</title>
<style>
:root{color-scheme:dark}
body{margin:0;background:#121215;color:#e6e8ee;font:15px/1.5 ui-sans-serif,system-ui,Segoe UI,Roboto,sans-serif}
main{max-width:900px;margin:0 auto;padding:28px 18px 60px}
h1{font-size:22px;margin:0 0 6px}
.sub{color:#9aa0ad;margin:0 0 22px;font-size:14px}
.card{background:#1b1b21;border:1px solid #2c2c36;border-radius:12px;padding:14px 16px;margin:0 0 14px}
.head{display:flex;align-items:center;gap:10px}
h3{font-size:15px;margin:0;flex:1;font-family:ui-monospace,Menlo,Consolas,monospace}
.size{color:#7f8798;font-size:12px}
.what{color:#9aa0ad;font-size:13px;margin:4px 0 10px}
button{background:#3d7bf5;color:#fff;border:0;border-radius:8px;padding:8px 14px;
  font:600 13px ui-sans-serif,system-ui;cursor:pointer}
button:hover{filter:brightness(1.12)}
button.ok{background:#2fa860}
textarea{width:100%;box-sizing:border-box;background:#0e0e12;color:#cdd3e0;border:1px solid #2a2a33;
  border-radius:8px;padding:10px;font:12px/1.45 ui-monospace,Menlo,Consolas,monospace;resize:vertical}
.miss{border-color:#5a3a3a}
ol{color:#b9bfcc;font-size:14px;padding-left:20px}
code{background:#0e0e12;padding:1px 5px;border-radius:4px;font-size:12px}
</style></head><body><main>
<h1>BLUFF — build files</h1>
<p class="sub">Arena Builder plugin: copy one block, paste, <b>Build into Game</b>. Do them in order 1 → 3.</p>
__ROWS__
<article class="card">
<h3>How</h3>
<ol>
<li>Plugins tab → Arena Builder.</li>
<li>Click <b>Copy</b> on block 1 here, click in the plugin's text box, <b>Ctrl+A</b>, <b>Ctrl+V</b>.</li>
<li><b>Build into Game</b> → it should say <i>Created 1</i>.</li>
<li>Repeat for 2 and 3.</li>
<li>Press Play.</li>
</ol>
<p class="what">If the Copy button is blocked: click inside the grey box, press Ctrl+A then Ctrl+C.</p>
</article>
</main>
<script>
function flash(btn,text){const old=btn.textContent;btn.textContent=text;btn.classList.add('ok');
  setTimeout(()=>{btn.textContent=old;btn.classList.remove('ok')},1200)}
document.querySelectorAll('button.copy').forEach(function(btn){
  btn.addEventListener('click',function(){
    const ta=document.getElementById('t'+btn.dataset.i);
    ta.focus();ta.select();ta.setSelectionRange(0,ta.value.length);
    let done=false;
    try{done=document.execCommand('copy')}catch(e){}
    if(navigator.clipboard&&navigator.clipboard.writeText){
      navigator.clipboard.writeText(ta.value).then(function(){flash(btn,'Copied')},
        function(){flash(btn,done?'Copied':'Selected — Ctrl+C')});
    }else{flash(btn,done?'Copied':'Selected — Ctrl+C')}
  });
});
</script></body></html>""")
    return html.replace("__ROWS__", "".join(rows))


def esc(s):
    return (
        s.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        sys.stdout.write("%s %s\n" % (self.address_string(), fmt % args))
        sys.stdout.flush()

    def _send(self, code, body, ctype):
        data = body.encode("utf-8") if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        path = self.path.split("?")[0].lstrip("/")
        if path in ("", "index.html"):
            return self._send(200, page(), "text/html; charset=utf-8")
        if path == "health":
            return self._send(200, '{"ok":true}', "application/json")
        if path == "bluff.json":
            body = read("live/bluff.json")
            return self._send(200 if body else 404, body or "{}", "application/json")
        body = read(path)
        if body is not None and path.endswith(".json"):
            return self._send(200, body, "application/json")
        self._send(404, "not found", "text/plain; charset=utf-8")


if __name__ == "__main__":
    srv = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    print("serving %s on 0.0.0.0:%d" % (ROOT, PORT), flush=True)
    srv.serve_forever()
