#!/usr/bin/env python3
"""Executes the IRONHOLD Studio plugin against the mock Roblox runtime and clicks its
buttons, asserting on what actually appears in the DataModel.
"""
import io
import sys

from lupa import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(io.open("tools/mock_roblox.lua", encoding="utf-8").read())

lua.execute(r"""
_G.statusText = function()
    local w = _G.widgets[1]
    if not w then return nil end
    local result
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._class == "TextLabel" and c.Size and c.Text and
                   (c.Text:find("Installed") or c.Text:find("Not installed")) then
                    result = c.Text
                end
                walk(c)
            end
        end
    end
    walk(w)
    return result
end

_G.logText = function()
    local w = _G.widgets[1]
    if not w then return nil end
    local result
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._class == "ScrollingFrame" then
                    for _, g in ipairs(c._children) do
                        if g._class == "TextLabel" then result = g.Text end
                    end
                end
                walk(c)
            end
        end
    end
    walk(w)
    return result
end

_G.screenGuisInsideWidget = function()
    local w = _G.widgets[1]
    if not w then return 0 end
    local n = 0
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if c._class == "ScreenGui" then n = n + 1 end
            walk(c)
        end
    end
    walk(w)
    return n
end

_G.countRemotes = function()
    local root = game:GetService("ReplicatedStorage"):FindFirstChild("Ironhold")
    local remotes = root and root:FindFirstChild("Remotes")
    if not remotes then return 0 end
    local n = 0
    for _, c in ipairs(remotes._children) do
        if not c._destroyed and c._class == "RemoteEvent" then n = n + 1 end
    end
    return n
end

_G.countOwnedChildren = function(node, name)
    local n = 0
    for _, c in ipairs(node._children or {}) do
        if not c._destroyed and c.Name == name and c:GetAttribute("IronholdOwned") then
            n = n + 1
        end
    end
    return n
end

_G.countNamedChildren = function(node, name)
    local n = 0
    for _, c in ipairs(node._children or {}) do
        if not c._destroyed and c.Name == name then n = n + 1 end
    end
    return n
end

_G.makeForeignFolder = function()
    local f = newInstance("Folder")
    f.Name = "Ironhold"
    f.Parent = game:GetService("ReplicatedStorage")
    return f
end
""")

# Start from an empty place: the mock pre-creates ReplicatedStorage/Ironhold for the
# server tests, which would make the plugin see a pre-existing unowned folder.
lua.execute("_G.resetPlace()")

plugin_src = io.open("plugin/Ironhold.plugin.lua", encoding="utf-8").read()

passed = failed = 0
errors = []


def check(label, condition, detail=""):
    global passed, failed
    if condition:
        passed += 1
        print("  PASS  %s" % label)
    else:
        failed += 1
        print("  FAIL  %s  %s" % (label, detail))
    return condition


def guard(label, fn):
    try:
        return fn(), None
    except Exception as exc:
        errors.append((label, str(exc)))
        return None, str(exc)


print("=== plugin load ===")
res, err = guard("execute plugin", lambda: lua.execute(plugin_src))
if not check("plugin script executes without error", err is None, err or ""):
    sys.exit(1)

g = lua.globals()

print("\n=== panel ===")
check("dock widget created", len(g.widgets) == 1, "widgets=%s" % len(g.widgets))
w = g.widgets[1] if len(g.widgets) else None
if w:
    check("widget titled IRONHOLD", w.Title == "IRONHOLD", "title=%r" % w.Title)
    check("widget starts enabled", w.Enabled is True, "enabled=%r" % w.Enabled)
    check("widget has UI children", g.countDescendants(w) >= 6,
          "children=%s" % g.countDescendants(w))
    check("no ScreenGui wrapped inside the widget", g.screenGuisInsideWidget() == 0)
    check("initial status is 'not installed'", g.statusText() == "Not installed in this place",
          "status=%r" % g.statusText())

print("\n=== toolbar ===")
check("one toolbar created", len(g.toolbars) == 1, "toolbars=%s" % len(g.toolbars))
if len(g.toolbars):
    names = [b.Text for b in g.toolbars[1]._buttons.values()]
    check("toolbar has IRONHOLD and Install buttons", names == ["IRONHOLD", "Install"],
          "buttons=%s" % names)

print("\n=== install ===")
check("Install button found", g.clickButton("Install IRONHOLD") is True)

rs = g.game.GetService(g.game, "ReplicatedStorage")
sss = g.game.GetService(g.game, "ServerScriptService")
sp = g.game.GetService(g.game, "StarterPlayer")

root = rs.FindFirstChild(rs, "Ironhold")
if check("ReplicatedStorage/Ironhold created", root is not None):
    check("root marked IronholdOwned", root.GetAttribute(root, "IronholdOwned") is not None)
    for sub in ("Config", "Shared", "Remotes"):
        check("subfolder %s created" % sub, root.FindFirstChild(root, sub) is not None)
check("5 remotes created", g.countRemotes() == 5, "remotes=%s" % g.countRemotes())

server_folder = sss.FindFirstChild(sss, "Ironhold")
if check("ServerScriptService/Ironhold created", server_folder is not None):
    server_script = server_folder.FindFirstChild(server_folder, "Server")
    if check("Server script created", server_script is not None):
        check("Server is a Script", server_script._class == "Script", "class=%s" % server_script._class)
        check("Server has source", len(server_script.Source or "") > 10)
        check("Server marked IronholdOwned", server_script.GetAttribute(server_script, "IronholdOwned") is not None)

sps = sp.FindFirstChild(sp, "StarterPlayerScripts")
controllers = sps and sps.FindFirstChild(sps, "Ironhold")
if check("StarterPlayerScripts/Ironhold created", controllers is not None):
    client_script = controllers.FindFirstChild(controllers, "Client")
    if check("Client script created", client_script is not None):
        check("Client is a LocalScript", client_script._class == "LocalScript",
              "class=%s" % client_script._class)
        check("Client marked IronholdOwned", client_script.GetAttribute(client_script, "IronholdOwned") is not None)

check("status flips to installed", g.statusText() == "Installed - press Play",
      "status=%r" % g.statusText())
check("log reports the install", "Done:" in (g.logText() or ""), "log=%r" % g.logText())

chs = g.game.GetService(g.game, "ChangeHistoryService")
check("undo recordings balanced", chs._recordings == chs._finished,
      "begun=%s finished=%s" % (chs._recordings, chs._finished))

print("\n=== re-install is idempotent ===")
remotes_before = g.countRemotes()
desc_before = g.countDescendants(root)
g.clickButton("Install IRONHOLD")
check("no duplicate remotes", g.countRemotes() == remotes_before,
      "before=%s after=%s" % (remotes_before, g.countRemotes()))
check("no duplicate folders", g.countDescendants(root) == desc_before,
      "before=%s after=%s" % (desc_before, g.countDescendants(root)))

print("\n=== toolbar Install button works ===")
res, err = guard("toolbar install", lambda: g.clickToolbar("Install"))
check("toolbar Install does not error", err is None, err or "")

print("\n=== panel toggle ===")
enabled_before = w.Enabled if w else None
g.clickToolbar("IRONHOLD")
check("toggle flips widget.Enabled", w is not None and w.Enabled != enabled_before,
      "before=%s after=%s" % (enabled_before, w.Enabled if w else None))

print("\n=== remove ===")
foreign = g.makeForeignFolder()
g.clickButton("Remove IRONHOLD")
check("plugin-owned ReplicatedStorage/Ironhold removed", g.countOwnedChildren(rs, "Ironhold") == 0)
check("ServerScriptService/Ironhold removed", sss.FindFirstChild(sss, "Ironhold") is None)
check("StarterPlayerScripts/Ironhold removed", sps.FindFirstChild(sps, "Ironhold") is None)
check("status back to not installed", g.statusText() == "Not installed in this place",
      "status=%r" % g.statusText())
check("undo recordings still balanced", chs._recordings == chs._finished)

print("\n=== safety ===")
foreign2 = g.makeForeignFolder()
res, err = guard("remove with foreign folder present", lambda: g.clickButton("Remove IRONHOLD"))
check("removing again does not error", err is None, err or "")
survivors = g.countNamedChildren(rs, "Ironhold")
check("unowned 'Ironhold' folders are never destroyed", survivors >= 2,
      "survivors=%s" % survivors)

res, err = guard("click remove with nothing installed", lambda: g.clickButton("Remove IRONHOLD"))
check("remove with nothing installed is safe", err is None, err or "")


print("\n=== pre-existing unowned folder is never adopted ===")
pre = g.makeForeignFolder()
g.clickButton("Install IRONHOLD")
check("install does not mark a pre-existing folder as owned",
      g.countOwnedChildren(rs, "Ironhold") == 0,
      "owned=%s" % g.countOwnedChildren(rs, "Ironhold"))
check("install warns about the unmanaged folder", "not plugin-owned" in (g.logText() or ""),
      "log=%r" % (g.logText() or "")[:120])
g.clickButton("Remove IRONHOLD")
check("pre-existing folder survives Remove", g.countNamedChildren(rs, "Ironhold") >= 1,
      "survivors=%s" % g.countNamedChildren(rs, "Ironhold"))

print("\n===== %d passed, %d failed, %d runtime errors =====" % (passed, failed, len(errors)))
for label, err in errors:
    print("  ERROR in %s: %s" % (label, err.splitlines()[0]))
sys.exit(0 if failed == 0 and not errors else 1)
