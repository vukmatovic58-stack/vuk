#!/usr/bin/env python3
"""Builds plugin/IronholdAll.plugin.lua from the readable sources in src/.

The plugin is a build artifact. Edit files in src/, then re-run this script.
Keeping the sources outside the plugin means they can be read, diffed and reviewed
without scrolling through a 4000-line installer.
"""
import io
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (install path, class, source file)
MANIFEST = [
    ("ReplicatedStorage/Ironhold/Config/GameConfig", "ModuleScript", "src/shared/GameConfig.lua"),
    ("ReplicatedStorage/Ironhold/Shared/Validators", "ModuleScript", "src/shared/Validators.lua"),
    ("ReplicatedStorage/Ironhold/Shared/RateLimiter", "ModuleScript", "src/shared/RateLimiter.lua"),
    ("ReplicatedStorage/Ironhold/Shared/Grid", "ModuleScript", "src/shared/Grid.lua"),
    ("ReplicatedStorage/Ironhold/Shared/Progression", "ModuleScript", "src/shared/Progression.lua"),

    ("ServerScriptService/Ironhold/Services/EconomyService", "ModuleScript", "src/server/EconomyService.lua"),
    ("ServerScriptService/Ironhold/Services/PlotService", "ModuleScript", "src/server/PlotService.lua"),
    ("ServerScriptService/Ironhold/Services/BuildingService", "ModuleScript", "src/server/BuildingService.lua"),
    ("ServerScriptService/Ironhold/Services/ProductionService", "ModuleScript", "src/server/ProductionService.lua"),
    ("ServerScriptService/Ironhold/Services/ProgressionService", "ModuleScript", "src/server/ProgressionService.lua"),
    ("ServerScriptService/Ironhold/Services/EnemyService", "ModuleScript", "src/server/EnemyService.lua"),
    ("ServerScriptService/Ironhold/Services/WaveDirector", "ModuleScript", "src/server/WaveDirector.lua"),
    ("ServerScriptService/Ironhold/Services/CombatService", "ModuleScript", "src/server/CombatService.lua"),
    ("ServerScriptService/Ironhold/Services/PersistenceService", "ModuleScript", "src/server/PersistenceService.lua"),
    ("ServerScriptService/Ironhold/Services/PrestigeService", "ModuleScript", "src/server/PrestigeService.lua"),
    ("ServerScriptService/Ironhold/Services/TradeService", "ModuleScript", "src/server/TradeService.lua"),
    ("ServerScriptService/Ironhold/Services/MonetizationService", "ModuleScript", "src/server/MonetizationService.lua"),
    ("ServerScriptService/Ironhold/Services/LiveService", "ModuleScript", "src/server/LiveService.lua"),
    ("ServerScriptService/Ironhold/Systems/RemoteGate", "ModuleScript", "src/server/RemoteGate.lua"),
    ("ServerScriptService/Ironhold/ServerBootstrap", "Script", "src/server/ServerBootstrap.lua"),

    ("StarterPlayerScripts/Ironhold/Controllers/HudController", "ModuleScript", "src/client/HudController.lua"),
    ("StarterPlayerScripts/Ironhold/Controllers/BuildController", "ModuleScript", "src/client/BuildController.lua"),
    ("StarterPlayerScripts/Ironhold/Controllers/SiegeController", "ModuleScript", "src/client/SiegeController.lua"),
    ("StarterPlayerScripts/Ironhold/ClientBootstrap", "LocalScript", "src/client/ClientBootstrap.lua"),
]

REMOTES = [
    ("PlaceBuilding", "C2S"), ("UpgradeBuilding", "C2S"), ("RemoveBuilding", "C2S"),
    ("RepairCore", "C2S"), ("ClaimOfflineEarnings", "C2S"), ("RegisterHit", "C2S"),
    ("RequestTrade", "C2S"), ("RespondTrade", "C2S"), ("RequestPrestige", "C2S"),
    ("ClaimDaily", "C2S"),
    ("StateSync", "S2C"), ("WaveEvent", "S2C"), ("OfflineReport", "S2C"), ("NotifyTrade", "S2C"),
]

FOLDERS = [
    "ReplicatedStorage/Ironhold",
    "ReplicatedStorage/Ironhold/Config",
    "ReplicatedStorage/Ironhold/Shared",
    "ReplicatedStorage/Ironhold/Remotes",
    "ServerScriptService/Ironhold",
    "ServerScriptService/Ironhold/Services",
    "ServerScriptService/Ironhold/Systems",
    "ServerStorage/Ironhold",
    "ServerStorage/Ironhold/Assets",
    "ServerStorage/Ironhold/Modules",
    "StarterPlayerScripts/Ironhold",
    "StarterPlayerScripts/Ironhold/Controllers",
    "StarterGui/Ironhold",
    "StarterGui/Ironhold/UI",
]

ROOTS = [
    "ReplicatedStorage/Ironhold",
    "ServerScriptService/Ironhold",
    "ServerStorage/Ironhold",
    "StarterPlayerScripts/Ironhold",
    "StarterGui/Ironhold",
]

HEADER = '''--[[
	IronholdAll.plugin.lua  --  GENERATED FILE, DO NOT EDIT BY HAND

	Edits belong in src/. Rebuild with:  python3 tools/build_plugin.py

	Installs the COMPLETE IRONHOLD game into the currently open place:
	plots, placement, economy, production, the siege, persistence with session locking
	and offline earnings, prestige, daily rewards, trading (kill-switched) and
	monetization (disabled until product ids are set).

	INSTALL
	    1. Insert a Script into ServerStorage and rename it IronholdAll.
	    2. Paste this whole file into it.
	    3. With it selected: Plugins menu -> Save as Local Plugin -> Save.
	    4. Delete the original script from ServerStorage.
	    5. Click "Install Everything" in the Ironhold toolbar section.

	WHY A PLUGIN
	    Writing the Source property of a Script requires the PluginOrOpenCloud
	    capability, so only a plugin can generate script files.

	PANEL
	    Adds an IRONHOLD section to the Plugins tab and a dockable side panel with
	    Install / Remove buttons and a live status readout.

	SAFETY
	    - Undoable: every change is recorded through ChangeHistoryService.
	    - Surgical: only instances carrying the IronholdScaffold attribute are
	      overwritten or removed. Your own content is never touched.

	BEFORE PERSISTENCE WORKS
	    The place must be published, and Studio needs Game Settings -> Security ->
	    "Enable Studio Access to API Services" turned on. Without that the game still
	    plays, but every player joins read-only and nothing is saved.
]]
'''

HARNESS = r'''
local SCAFFOLD_ATTRIBUTE = "IronholdScaffold"
local OWNED_ATTRIBUTE = "IronholdScaffoldScript"
local BUILD_VERSION = {version}

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
if not StarterPlayerScripts then
	StarterPlayerScripts = Instance.new("Folder")
	StarterPlayerScripts.Name = "StarterPlayerScripts"
	StarterPlayerScripts.Parent = StarterPlayer
end

{sources}

local CONTAINERS = {{
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	ServerStorage = ServerStorage,
	StarterGui = StarterGui,
	StarterPlayerScripts = StarterPlayerScripts,
}}

local FOLDER_PATHS = {{
{folder_list}
}}

local ROOT_PATHS = {{
{root_list}
}}

local REMOTES = {{
{remote_list}
}}

local TARGETS = {{
{target_list}
}}

local function splitPath(path)
	local parts = {{}}
	for part in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = part
	end
	return parts
end

local function resolve(path)
	local parts = splitPath(path)
	local containerName = table.remove(parts, 1)
	local container = CONTAINERS[containerName]
	if not container then
		return nil
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			return nil
		end
		current = child
	end
	return current
end

local function resolveOrCreate(path)
	local parts = splitPath(path)
	local containerName = table.remove(parts, 1)
	local container = CONTAINERS[containerName]
	if not container then
		return nil, "unknown container: " .. tostring(containerName)
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			child = Instance.new("Folder")
			child.Name = name
			child.Parent = current
		end
		current = child
	end
	return current, nil
end

local function installAll()
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install everything")

	local problems = {{}}
	local folders = 0

	for _, folderPath in ipairs(FOLDER_PATHS) do
		local folder, err = resolveOrCreate(folderPath)
		if folder then
			folders = folders + 1
		else
			table.insert(problems, folderPath .. ": " .. tostring(err))
		end
	end

	for _, rootPath in ipairs(ROOT_PATHS) do
		local rootFolder = resolve(rootPath)
		if rootFolder then
			rootFolder:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
		end
	end

	local remotesFolder = resolve("ReplicatedStorage/Ironhold/Remotes")
	local remoteCount = 0
	if remotesFolder then
		for _, spec in ipairs(REMOTES) do
			local existing = remotesFolder:FindFirstChild(spec.Name)
			if not existing then
				local remote = Instance.new("RemoteEvent")
				remote.Name = spec.Name
				remote:SetAttribute("Direction", spec.Direction)
				remote.Parent = remotesFolder
				remoteCount = remoteCount + 1
			end
		end
	else
		table.insert(problems, "Remotes folder could not be resolved")
	end

	local created, updated = 0, 0
	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))
		if not parent then
			table.insert(problems, spec.Path .. ": parent not found")
		else
			local existing = parent:FindFirstChild(leafName)
			if existing then
				if existing:GetAttribute(OWNED_ATTRIBUTE) then
					existing.Source = SOURCES[spec.SourceKey]
					existing:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
					updated = updated + 1
				else
					table.insert(problems, spec.Path .. ": exists but is not plugin-owned, left untouched")
				end
			else
				local ok, err = pcall(function()
					local newScript = Instance.new(spec.Class)
					newScript.Name = leafName
					newScript.Source = SOURCES[spec.SourceKey]
					newScript:SetAttribute(OWNED_ATTRIBUTE, true)
					newScript:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
					newScript.Parent = parent
				end)
				if ok then
					created = created + 1
				else
					table.insert(problems, spec.Path .. ": " .. tostring(err))
				end
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print(("[Ironhold] Installed (build %d): %d folders, %d remotes, %d scripts created, %d updated."):format(
		BUILD_VERSION, folders, remoteCount, created, updated))

	if #problems > 0 then
		warn("[Ironhold] Completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end

	return true
end

local function removeAll()
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove everything")
	local removed = 0

	for _, rootPath in ipairs(ROOT_PATHS) do
		local existing = resolve(rootPath)
		if existing then
			if existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
				existing:Destroy()
				removed = removed + 1
			else
				warn("[Ironhold] Skipped " .. rootPath .. ": not created by this plugin.")
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print("[Ironhold] Removed " .. tostring(removed) .. " root folder(s).")
	return removed > 0
end

----------------------------------------------------------------
-- Panel (the RoPilot / Lemon style side panel)
----------------------------------------------------------------

local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Right,
	false,
	false,
	320, 460,
	280, 380
)

-- CreateDockWidgetPluginGuiAsync is the current API; the older sync method is kept as
-- a fallback so the plugin still loads on a Studio build that lacks it.
local widget = nil
do
	local ok, result = pcall(function()
		return plugin:CreateDockWidgetPluginGuiAsync("IronholdPanel", widgetInfo)
	end)
	if ok and result then
		widget = result
	else
		local ok2, result2 = pcall(function()
			return plugin:CreateDockWidgetPluginGui("IronholdPanel", widgetInfo)
		end)
		if ok2 then
			widget = result2
		end
	end
end

local statusLabel
local logLabel

local function logLine(text)
	print("[Ironhold] " .. text)
	if logLabel then
		if logLabel.Text == "" then
			logLabel.Text = text
		else
			logLabel.Text = logLabel.Text .. "\n" .. text
		end
	end
end

local function installedVersion()
	local existing = ReplicatedStorage:FindFirstChild("Ironhold")
	if existing and existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
		return existing:GetAttribute(SCAFFOLD_ATTRIBUTE)
	end
	return nil
end

local function refreshStatus()
	if not statusLabel then
		return
	end
	local version = installedVersion()
	if version then
		statusLabel.Text = "Installed in this place (build " .. tostring(version) .. ")"
		statusLabel.TextColor3 = Color3.fromRGB(126, 211, 140)
	else
		statusLabel.Text = "Not installed in this place"
		statusLabel.TextColor3 = Color3.fromRGB(230, 176, 96)
	end
end

local function buildPanel()
	if not widget then
		warn("[Ironhold] Could not create the dock panel; use the toolbar buttons instead.")
		return
	end

	widget.Name = "IronholdPanel"
	widget.Title = "IRONHOLD"

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	root.BorderSizePixel = 0
	root.Parent = widget

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = root

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = root

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 245, 245)
	title.Text = "IRONHOLD"
	title.LayoutOrder = 1
	title.Parent = root

	statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextSize = 14
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = ""
	statusLabel.LayoutOrder = 2
	statusLabel.Parent = root

	local function makeButton(order, text, color)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, 0, 0, 38)
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextSize = 15
		button.TextColor3 = Color3.fromRGB(250, 250, 250)
		button.Text = text
		button.AutoButtonColor = true
		button.LayoutOrder = order
		button.Parent = root

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = button
		return button
	end

	local installButton = makeButton(3, "Install IRONHOLD", Color3.fromRGB(56, 128, 84))
	local removeButton = makeButton(4, "Remove IRONHOLD", Color3.fromRGB(140, 62, 58))

	local logScroll = Instance.new("ScrollingFrame")
	logScroll.BackgroundTransparency = 1
	logScroll.Size = UDim2.new(1, 0, 1, -170)
	logScroll.BorderSizePixel = 0
	logScroll.ScrollBarThickness = 4
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	logScroll.LayoutOrder = 5
	logScroll.Parent = root

	logLabel = Instance.new("TextLabel")
	logLabel.BackgroundTransparency = 1
	logLabel.Size = UDim2.new(1, 0, 0, 0)
	logLabel.AutomaticSize = Enum.AutomaticSize.Y
	logLabel.Font = Enum.Font.Code
	logLabel.TextSize = 12
	logLabel.TextXAlignment = Enum.TextXAlignment.Left
	logLabel.TextYAlignment = Enum.TextYAlignment.Top
	logLabel.TextWrapped = true
	logLabel.TextColor3 = Color3.fromRGB(168, 176, 190)
	logLabel.Text = "Ready."
	logLabel.Parent = logScroll

	installButton.Activated:Connect(function()
		logLine("Installing...")
		local ok, err = pcall(installAll)
		if ok then
			logLine("Done. Press Play to test.")
		else
			logLine("Failed: " .. tostring(err))
		end
		refreshStatus()
	end)

	removeButton.Activated:Connect(function()
		logLine("Removing...")
		local ok, err = pcall(removeAll)
		if ok then
			logLine("Removed.")
		else
			logLine("Failed: " .. tostring(err))
		end
		refreshStatus()
	end)

	refreshStatus()
end

buildPanel()

----------------------------------------------------------------
-- Toolbar
----------------------------------------------------------------

local toolbar = plugin:CreateToolbar("IRONHOLD")

local panelButton = toolbar:CreateButton("IRONHOLD", "Open or close the IRONHOLD panel", "")
local quickInstall = toolbar:CreateButton("Install", "Install IRONHOLD into this place", "")

panelButton.ClickableWhenViewportHidden = true
quickInstall.ClickableWhenViewportHidden = true

panelButton.Click:Connect(function()
	if widget then
		widget.Enabled = not widget.Enabled
	else
		warn("[Ironhold] Panel unavailable on this Studio build; use the Install button.")
	end
end)

quickInstall.Click:Connect(function()
	local ok, err = pcall(installAll)
	if not ok then
		warn("[Ironhold] Install failed: " .. tostring(err))
	end
	refreshStatus()
end)

print("[Ironhold] Installer loaded. Build " .. tostring(BUILD_VERSION) .. ".")
'''


def lua_string_key(path):
    return path.replace("/", "_")


def main():
    missing = [src for _, _, src in MANIFEST if not os.path.exists(os.path.join(ROOT, src))]
    if missing:
        print("missing source files:")
        for m in missing:
            print("  " + m)
        return 1

    source_lines = ["local SOURCES = {}"]
    target_lines = []
    total = 0

    for path, klass, src in MANIFEST:
        rel = os.path.join(ROOT, src)
        body = io.open(rel, encoding="utf-8").read().strip("\n")
        total += len(body.splitlines())
        if "]==]" in body or "[==[" in body:
            print("refusing to embed %s: contains a long-bracket delimiter" % src)
            return 1
        key = lua_string_key(path)
        source_lines.append('SOURCES["%s"] = [==[\n%s\n]==]' % (key, body))
        target_lines.append(
            '\t{ Path = "%s", Class = "%s", SourceKey = "%s" },' % (path, klass, key))

    out = HEADER
    out += HARNESS.format(
        version=1,
        sources="\n".join(source_lines),
        folder_list="\n".join('\t"%s",' % f for f in FOLDERS),
        root_list="\n".join('\t"%s",' % r for r in ROOTS),
        remote_list="\n".join('\t{ Name = "%s", Direction = "%s" },' % r for r in REMOTES),
        target_list="\n".join(target_lines),
    )

    dest = os.path.join(ROOT, "plugin", "IronholdAll.plugin.lua")
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    io.open(dest, "w", encoding="utf-8").write(out)

    print("built %s" % os.path.relpath(dest, ROOT))
    print("  %d modules, %d source lines, %d plugin lines, %d bytes"
          % (len(MANIFEST), total, len(out.splitlines()), len(out)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
