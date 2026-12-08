import json, os, sys
from minify import minify

try:
    import exportsync
except Exception:
    exportsync = None

SRC = "scripts"
OUT = "build"

#// two games, two places, two bundles.  A place gets one of them, never both:
#// the live-link snippet installs whichever JSON it is pointed at.
ECHO = [
    ("1_EchoWorld",   "EchoWorld",   "ServerScriptService",                     "Script"),
    ("2_EchoManager", "EchoManager", "ServerScriptService",                     "Script"),
    ("3_EchoClient",  "EchoClient",  "StarterPlayer/StarterPlayerScripts",      "LocalScript"),
    ("4_EchoEffects", "EchoEffects", "StarterPlayer/StarterPlayerScripts",      "LocalScript"),
]

BLUFF = [
    ("1_BluffWorld",   "BluffWorld",   "ServerScriptService",                "Script"),
    ("2_BluffManager", "BluffManager", "ServerScriptService",                "Script"),
    ("3_BluffClient",  "BluffClient",  "StarterPlayer/StarterPlayerScripts", "LocalScript"),
]

FILES = ECHO  # the Script Sync tree follows the echo game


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


def emit(group, label, live_name):
    scripts = []
    for stem, name, parent, cls in group:
        path = os.path.join(SRC, name + ".lua")
        if not os.path.exists(path):
            print("missing", path)
            continue
        raw = open(path).read()
        lua = minify(compact(raw))
        open(os.path.join(OUT, stem + ".lua"), "w").write(lua)
        with open(stem + ".json", "w") as f:
            json.dump({"scripts": [{"parent": parent, "name": name, "class": cls, "source": lua}]}, f, indent=1, ensure_ascii=True)
            f.write("\n")
        scripts.append({"parent": parent, "name": name, "class": cls, "source": lua})
        print("%-18s %6d bytes" % (stem, len(lua)))
    live_dir = "live"
    os.makedirs(live_dir, exist_ok=True)
    out_path = os.path.join(live_dir, live_name)
    with open(out_path, "w") as f:
        json.dump({"scripts": scripts}, f, indent=1, ensure_ascii=True)
        f.write("\n")
    print("%s: %d script(s), %d bytes" % (out_path, len(scripts), os.path.getsize(out_path)))


os.makedirs(OUT, exist_ok=True)

print("=== ECHO ===")
emit(ECHO, "echo", "bundle.json")

# keep the Script Sync tree in step with the echo bundles
if exportsync:
    exportsync.main()

print("=== BLUFF ===")
emit(BLUFF, "bluff", "bluff.json")

# one block that builds the whole game: the plugin takes a scripts array,
# so a single paste can create all three - no ordering, nothing to forget
print("=== BLUFF (one paste) ===")
combined = []
for stem, name, parent, cls in BLUFF:
    with open(stem + ".json") as f:
        combined.extend(json.load(f)["scripts"])
for target in ("BluffAll.json", os.path.join("live", "bluff-all.json")):
    with open(target, "w") as f:
        json.dump({"scripts": combined}, f, indent=1, ensure_ascii=True)
        f.write("\n")
    print("%-22s %d script(s), %d bytes" % (target, len(combined), os.path.getsize(target)))
