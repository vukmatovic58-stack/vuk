import json, os, sys
from minify import minify

try:
    import exportsync
except Exception:
    exportsync = None

SRC = "scripts"
OUT = "build"
FILES = [
    ("1_EchoWorld",   "EchoWorld",   "ServerScriptService",                     "Script"),
    ("2_EchoManager", "EchoManager", "ServerScriptService",                     "Script"),
    ("3_EchoClient",  "EchoClient",  "StarterPlayer/StarterPlayerScripts",      "LocalScript"),
    ("4_EchoEffects", "EchoEffects", "StarterPlayer/StarterPlayerScripts",      "LocalScript"),
]

def compact(text):
    out = []
    for line in text.split("\n"):
        s = line.strip()
        if not s:
            continue
        if s.startswith("--"):
            continue
        out.append(line.rstrip())
    return "\n".join(out) + "\n"

os.makedirs(OUT, exist_ok=True)

for stem, name, parent, cls in FILES:
    path = os.path.join(SRC, name + ".lua")
    if not os.path.exists(path):
        continue
    raw = open(path).read()
    lua = minify(compact(raw))
    open(os.path.join(OUT, stem + ".lua"), "w").write(lua)
    bundle = {"scripts": [{"parent": parent, "name": name, "class": cls, "source": lua}]}
    with open(stem + ".json", "w") as f:
        json.dump(bundle, f, indent=1, ensure_ascii=True)
        f.write("\n")
    print(stem, "lua", len(lua), "bytes |", "json", os.path.getsize(stem + ".json"), "bytes")

# keep the Script Sync tree in step with the bundles
if exportsync:
    exportsync.main()

# one combined bundle, served straight to a running Studio by the live-link snippet
live_dir = "live"
os.makedirs(live_dir, exist_ok=True)
combined = []
for stem, name, parent, cls in FILES:
    path = os.path.join(SRC, name + ".lua")
    if not os.path.exists(path):
        continue
    lua = open(os.path.join(OUT, stem + ".lua")).read()
    combined.append({"parent": parent, "name": name, "class": cls, "source": lua})
with open(os.path.join(live_dir, "bundle.json"), "w") as f:
    json.dump({"scripts": combined}, f, indent=1, ensure_ascii=True)
    f.write("\n")
print("live/bundle.json", os.path.getsize(os.path.join(live_dir, "bundle.json")), "bytes")
