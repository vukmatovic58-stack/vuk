#!/usr/bin/env python3
"""Build web/JARVIS_Live_Demo.html — a self-contained browser demo.
Embeds the framework SOURCES (from the installer) + the scaffold script as base64,
with a file browser, live typewriter viewer, copy/download buttons. No external deps."""
import base64
import io
import json
import re

SRC = 'plugins/JARVIS_Framework_Installer.lua'
SCAFFOLD = 'plugins/JARVIS_Scaffold_Script.lua'
OUT = 'web/JARVIS_Live_Demo.html'

with io.open(SRC, 'r', encoding='utf-8') as f:
    src = f.read()
with io.open(SCAFFOLD, 'r', encoding='utf-8') as f:
    scaffold = f.read()

# Parse SOURCES entries from the installer.
entries = []
entry_re = re.compile(
    r'\{\s*Path\s*=\s*\{([^}]*)\},\s*Kind\s*=\s*"(\w+)",\s*Source\s*=\s*\[=\[(.*?)\]=]\s*\}',
    re.DOTALL)
for m in entry_re.finditer(src):
    path_tokens = re.findall(r'"([^"]+)"', m.group(1))
    kind = m.group(2)
    source = m.group(3)
    entries.append({
        'name': path_tokens[-1],
        'path': ' / '.join(path_tokens),
        'kind': kind,
        'source': source,
    })

overview = """Welcome to the JARVIS Live Demo.

This page shows every script JARVIS writes for your game — and
lets you watch it being "typed" live, exactly like a live demo.

HOW TO USE
  1. Click a file in the list on the left. JARVIS starts typing it.
  2. Use Play / Pause, Restart, and the speed control (0.5x - 4x).
  3. Copy any file, or download it as a .lua file.
  4. "Installer Script (paste once)" is the special one: copy ALL
     of it, paste it into a Script in your game, press Play, and
     the whole framework builds itself. No plugin required.

THE FRAMEWORK
  ReplicatedStorage/Config/GameConfig   - every game value in one place
  ReplicatedStorage/Shared/Validation   - typeof() / NaN / range checks
  ReplicatedStorage/Shared/Loc          - translations (English + Serbian)
  ReplicatedStorage/Remotes            - RequestData, PlayerDataLoaded,
                                         Notify, GameAction
  ServerScriptService/Services         - SecurityService (rate limits,
                                         validation, kick escalation),
                                         DataService (autosave, session
                                         locks, retries),
                                         GameService (secure Claim demo)
  ServerScriptService/ServerBootstrap  - ordered service startup
  StarterPlayer/Controllers            - UI, Input, Game controllers
  StarterGui/UI/Main                   - HUD with the Claim button

AFTER INSTALL
  Press Play in Studio and click "Claim Reward": the client sends
  only the action name; the server validates, rate-limits, applies
  a cooldown, awards +5 Coral, and fires a localized toast back.
  That proves the whole secure pipeline before we build Tidecaller.

-- JARVIS"""

# Build the file list: OVERVIEW, scaffold installer, then framework files.
file_list = [
    {'name': 'OVERVIEW', 'path': 'JARVIS Live Demo', 'kind': 'info', 'source': overview},
    {'name': 'Installer Script (paste once)', 'path': 'JARVIS_Scaffold_Script.lua',
     'kind': 'Script', 'source': scaffold},
]
file_list += entries

payload_b64 = base64.b64encode(json.dumps(file_list).encode('utf-8')).decode('ascii')

html = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>JARVIS — Live Demo</title>
<style>
  :root {
    --bg:#0d131a; --panel:#141d26; --panel2:#1a2530; --line:#263340;
    --text:#d8e4f0; --muted:#8fa6ba; --accent:#1fbfa3; --accent2:#2fe6c5;
    --code:#c8dceb; --warn:#ffb05c; --err:#ff7b6b;
  }
  * { box-sizing:border-box; margin:0; padding:0; }
  html,body { height:100%; }
  body {
    background:var(--bg); color:var(--text);
    font-family:"Segoe UI", Roboto, Helvetica, Arial, sans-serif;
    display:flex; flex-direction:column; overflow:hidden;
  }
  header {
    display:flex; align-items:center; gap:14px;
    padding:10px 18px; background:var(--panel);
    border-bottom:1px solid var(--line); flex:0 0 auto;
  }
  header .logo {
    font-weight:800; letter-spacing:2px; color:var(--accent2); font-size:16px;
    white-space:nowrap;
  }
  header .sub { color:var(--muted); font-size:12px; }
  .spacer { flex:1; }
  .btn {
    background:var(--panel2); color:var(--text); border:1px solid var(--line);
    border-radius:8px; padding:7px 14px; font-size:13px; cursor:pointer;
    transition:background .15s, transform .1s; white-space:nowrap;
  }
  .btn:hover { background:#22303d; }
  .btn:active { transform:translateY(1px); }
  .btn.primary { background:var(--accent); border-color:var(--accent); color:#06201b; font-weight:700; }
  .btn.primary:hover { background:var(--accent2); }
  .btn.small { padding:4px 10px; font-size:12px; }
  .btn.active { background:var(--accent); color:#06201b; border-color:var(--accent); }
  main { flex:1; display:flex; min-height:0; }
  aside {
    width:250px; flex:0 0 250px; background:var(--panel);
    border-right:1px solid var(--line); overflow-y:auto; padding:10px;
  }
  aside h3 { font-size:11px; text-transform:uppercase; letter-spacing:1px; color:var(--muted); margin:0 6px 8px; }
  .file {
    display:block; width:100%; text-align:left; padding:8px 10px; margin-bottom:4px;
    background:var(--panel2); color:var(--text); border:1px solid var(--line);
    border-radius:8px; cursor:pointer; font-size:12.5px; line-height:1.25;
    transition:background .12s, border-color .12s;
  }
  .file small { display:block; color:var(--muted); font-size:10.5px; margin-top:2px; }
  .file:hover { border-color:var(--accent); }
  .file.selected { border-color:var(--accent); background:#123a33; }
  section { flex:1; display:flex; flex-direction:column; min-width:0; }
  .toolbar {
    display:flex; align-items:center; gap:8px; padding:8px 14px;
    background:var(--panel); border-bottom:1px solid var(--line); flex:0 0 auto;
    flex-wrap:wrap;
  }
  .status { color:var(--muted); font-size:12px; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; }
  #statusName { color:var(--accent2); }
  .progress-wrap { flex:1; min-width:60px; height:6px; background:var(--panel2); border-radius:3px; overflow:hidden; }
  #progress { height:100%; width:0%; background:var(--accent); transition:width .08s linear; }
  #percent { color:var(--muted); font-size:11px; min-width:38px; text-align:right; }
  .code-wrap { flex:1; overflow:auto; background:#0a0f14; position:relative; }
  #code {
    font-family:"Cascadia Code", Consolas, Menlo, monospace;
    font-size:12.5px; line-height:1.5; color:var(--code);
    padding:16px 20px 40px; white-space:pre-wrap; word-break:break-word;
  }
  #cursor { display:inline-block; width:8px; height:15px; background:var(--accent2);
    vertical-align:text-bottom; animation:blink 0.8s steps(1) infinite; }
  @keyframes blink { 50% { opacity:0; } }
  .cursor-done { animation:none !important; opacity:0; }
  footer {
    flex:0 0 auto; padding:8px 18px; background:var(--panel); border-top:1px solid var(--line);
    color:var(--muted); font-size:11px; display:flex; gap:18px; flex-wrap:wrap;
  }
  footer b { color:var(--accent2); font-weight:600; }
  @media (max-width:720px) {
    aside { width:170px; flex-basis:170px; }
    .logo { font-size:13px; }
    .sub { display:none; }
  }
</style>
</head>
<body>
<header>
  <div class="logo">JARVIS</div>
  <div class="sub">LIVE DEMO — watch the framework being written</div>
  <div class="spacer"></div>
  <button class="btn small" id="copyBtn">Copy file</button>
  <button class="btn small" id="downloadBtn">Download file</button>
</header>
<main>
  <aside>
    <h3>Framework files</h3>
    <div id="fileList"></div>
  </aside>
  <section>
    <div class="toolbar">
      <button class="btn small" id="playBtn">▶ Play</button>
      <button class="btn small" id="restartBtn">↺ Restart</button>
      <button class="btn small" id="speedBtn">1x</button>
      <div class="status">JARVIS is writing <span id="statusName"></span></div>
      <div class="progress-wrap"><div id="progress"></div></div>
      <span id="percent">0%</span>
    </div>
    <div class="code-wrap" id="codeWrap"><pre id="code"></pre></div>
  </section>
</main>
<footer>
  <span><b>Tip 1:</b> select "Installer Script (paste once)" → Copy → paste into a Script in your game → press Play.</span>
  <span><b>Tip 2:</b> this page works offline — no Studio, no GitHub, nothing to install.</span>
</footer>

<script>
var DATA_B64 = "__PAYLOAD__";

function b64ToUtf8(s) {
  var bin = atob(s);
  var bytes = new Uint8Array(bin.length);
  for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}
var FILES = JSON.parse(b64ToUtf8(DATA_B64));

var state = {
  idx: 0, pos: 0, playing: false, token: 0, speedIdx: 1
};
var SPEEDS = [
  { label: "0.5x", step: 14, delay: 16 },
  { label: "1x",   step: 60, delay: 16 },
  { label: "2x",   step: 140, delay: 16 },
  { label: "4x",   step: 320, delay: 16 }
];

var codeEl = document.getElementById("code");
var codeWrap = document.getElementById("codeWrap");
var listEl = document.getElementById("fileList");
var playBtn = document.getElementById("playBtn");
var restartBtn = document.getElementById("restartBtn");
var speedBtn = document.getElementById("speedBtn");
var statusName = document.getElementById("statusName");
var progressBar = document.getElementById("progress");
var percentEl = document.getElementById("percent");
var copyBtn = document.getElementById("copyBtn");
var downloadBtn = document.getElementById("downloadBtn");

var fileButtons = [];
var timer = null;

function currentFile() { return FILES[state.idx]; }

function renderList() {
  listEl.innerHTML = "";
  FILES.forEach(function (f, i) {
    var b = document.createElement("button");
    b.className = "file" + (i === state.idx ? " selected" : "");
    b.innerHTML = (i === 0 ? "▣ " : "◇ ") + f.name + (f.kind === "Script" ? "" : "") +
      "<small>" + f.path + "</small>";
    b.addEventListener("click", function () { selectFile(i); });
    listEl.appendChild(b);
    fileButtons[i] = b;
  });
}

function refreshSelection() {
  fileButtons.forEach(function (b, i) {
    b.classList.toggle("selected", i === state.idx);
  });
}

function selectFile(i) {
  if (timer) { clearInterval(timer); timer = null; }
  state.idx = i;
  state.pos = 0;
  state.token++;
  state.playing = true;
  playBtn.textContent = "⏸ Pause";
  statusName.textContent = currentFile().name;
  codeEl.textContent = "";
  var cur = document.createElement("span");
  cur.id = "cursor";
  cur.className = "";
  codeEl.appendChild(cur);
  refreshSelection();
  startTicker();
}

function startTicker() {
  if (timer) clearInterval(timer);
  var token = state.token;
  var file = currentFile();
  var speed = SPEEDS[state.speedIdx];
  timer = setInterval(function () {
    if (!state.playing || token !== state.token) { return; }
    var full = file.source;
    if (state.pos >= full.length) { finish(token, file); return; }
    state.pos = Math.min(state.pos + speed.step, full.length);
    renderProgress(full.length);
    var cursor = document.getElementById("cursor");
    if (cursor) {
      cursor.insertAdjacentText("beforebegin", full.slice(state.pos - speed.step, state.pos));
      if (state.pos >= full.length) { finish(token, file); }
    }
    codeWrap.scrollTop = codeWrap.scrollHeight;
  }, speed.delay);
}

function renderProgress(len) {
  var pct = len === 0 ? 100 : Math.round(state.pos / len * 100);
  progressBar.style.width = pct + "%";
  percentEl.textContent = pct + "%";
}

function finish(token, file) {
  if (timer) { clearInterval(timer); timer = null; }
  if (token !== state.token) return;
  state.playing = false;
  playBtn.textContent = "▶ Play";
  statusName.textContent = "Complete — " + file.name;
  renderProgress(file.source.length);
  var cursor = document.getElementById("cursor");
  if (cursor) cursor.className = "cursor-done";
  codeWrap.scrollTop = 0;
}

playBtn.addEventListener("click", function () {
  var file = currentFile();
  if (!file) return;
  if (state.playing) {
    state.playing = false;
    playBtn.textContent = "▶ Play";
    statusName.textContent = "Paused — " + file.name;
  } else {
    if (state.pos >= file.source.length) {
      state.pos = 0;
      codeEl.textContent = "";
      var cur = document.createElement("span");
      cur.id = "cursor";
      codeEl.appendChild(cur);
    }
    state.token++;
    state.playing = true;
    playBtn.textContent = "⏸ Pause";
    statusName.textContent = "JARVIS is writing " + file.name;
    startTicker();
  }
});

restartBtn.addEventListener("click", function () { selectFile(state.idx); });

speedBtn.addEventListener("click", function () {
  state.speedIdx = (state.speedIdx + 1) % SPEEDS.length;
  speedBtn.textContent = SPEEDS[state.speedIdx].label;
  if (timer) { clearInterval(timer); timer = null; }
  if (state.playing) startTicker();
});

function copyText(text, okMsg) {
  function fallback() {
    var ta = document.createElement("textarea");
    ta.value = text;
    ta.style.position = "fixed"; ta.style.opacity = "0";
    document.body.appendChild(ta);
    ta.select();
    try { document.execCommand("copy"); alert(okMsg); }
    catch (e) { alert("Copy failed — select and copy manually."); }
    document.body.removeChild(ta);
  }
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).then(function () { alert(okMsg); }, fallback);
  } else fallback();
}

copyBtn.addEventListener("click", function () {
  var f = currentFile();
  copyText(f.source, "Copied \"" + f.name + "\" (" + f.source.length.toLocaleString() + " chars) to clipboard.");
});

downloadBtn.addEventListener("click", function () {
  var f = currentFile();
  var blob = new Blob([f.source], { type: "text/plain;charset=utf-8" });
  var url = URL.createObjectURL(blob);
  var a = document.createElement("a");
  a.href = url;
  a.download = f.name.replace(/[^\w.\- ]/g, "_") + ".lua";
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  setTimeout(function () { URL.revokeObjectURL(url); }, 2000);
});

renderList();
selectFile(0);
</script>
</body>
</html>
"""

html = html.replace('__PAYLOAD__', payload_b64)

import os
os.makedirs('web', exist_ok=True)
with io.open(OUT, 'w', encoding='utf-8') as f:
    f.write(html)

print('written', OUT, len(html.splitlines()), 'lines,', len(html)//1024, 'KB')
print('files embedded:', len(file_list))
