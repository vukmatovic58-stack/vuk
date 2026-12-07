"""Export the four scripts as a Roblox Script Sync tree.

Roblox Studio has Script Sync built in (File -> Beta Features -> Script Sync,
then right-click a service -> Sync to...). Point it at the `sync` folder and
every change written here lands in the open place on disk, with no copy-paste.

Suffixes matter (Studio decides the class from the file name):

    sync/ServerScriptService/EchoWorld.server.luau        -> Script      "EchoWorld"
    sync/ServerScriptService/EchoManager.server.luau      -> Script      "EchoManager"
    sync/StarterPlayerScripts/EchoClient.local.luau       -> LocalScript "EchoClient"
    sync/StarterPlayerScripts/EchoEffects.local.luau      -> LocalScript "EchoEffects"

The files are byte-identical to scripts/*.lua on purpose: the sync tree is a
view of the source, never a second copy that can drift.
"""

import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "scripts")
OUT = os.path.join(ROOT, "sync")

# (source file, folder inside sync/, file name inside that folder)
FILES = [
    ("EchoWorld.lua", "ServerScriptService", "EchoWorld.server.luau"),
    ("EchoManager.lua", "ServerScriptService", "EchoManager.server.luau"),
    ("EchoClient.lua", "StarterPlayerScripts", "EchoClient.local.luau"),
    ("EchoEffects.lua", "StarterPlayerScripts", "EchoEffects.local.luau"),
]


def main():
    for folder in ("ServerScriptService", "StarterPlayerScripts"):
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    # anything that is not one of the four is stale (a renamed or deleted script)
    keep = set()
    total = 0
    for src, folder, name in FILES:
        path = os.path.join(SRC, src)
        if not os.path.exists(path):
            print("missing source:", src)
            continue
        text = open(path, encoding="utf-8").read()
        dest = os.path.join(OUT, folder, name)
        with open(dest, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        keep.add(os.path.normpath(dest))
        total += 1
        print("sync/%-20s %-24s %6d bytes" % (folder + "/", name, len(text)))

    for folder in ("ServerScriptService", "StarterPlayerScripts"):
        for name in os.listdir(os.path.join(OUT, folder)):
            full = os.path.normpath(os.path.join(OUT, folder, name))
            if name.endswith((".luau", ".lua")) and full not in keep:
                os.remove(full)
                print("removed stale sync/", name)

    print("script sync tree: %d files in sync/" % total)


if __name__ == "__main__":
    main()
