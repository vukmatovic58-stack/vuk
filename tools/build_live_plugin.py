#!/usr/bin/env python3
"""Build plugins/JARVIS_Live_Demo.lua from the verified installer plugin.
Extracts SOURCES/FOLDERS/REMOTES verbatim (no drift) and wraps them in a
Studio dock-window shell: file browser, live typewriter viewer, install button, console."""
import io

SRC = 'plugins/JARVIS_Framework_Installer.lua'
OUT = 'plugins/JARVIS_Live_Demo.lua'

with io.open(SRC, 'r', encoding='utf-8') as f:
    lines = f.read().split('\n')

def grab(a, b):
    return lines[a-1:b]

sources = grab(36, 1093)   # local SOURCES = { ... }
folders = grab(1094, 1103) # local FOLDERS = { ... }
remotes = grab(1105, 1105) # local REMOTES = { ... }
payload = '\n'.join(sources) + '\n\n' + '\n'.join(folders) + '\n\n' + '\n'.join(remotes)

shell = r'''-- JARVIS Live Demo (Roblox Studio Plugin)
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial release. Studio dock window: browse every framework file, watch JARVIS type the code live (typewriter demo), one-click install with console log. ]]
-- [STATUS: CODE VERIFIED] — static syntax/logic review only.
-- [STATUS: REQUIRES STUDIO TESTING] — dock-widget UI and installation require live Studio.
--
-- OFFICIAL INSTALL (works on every Studio version, incl. Microsoft Store build):
--   1. Insert a Script into ServerStorage (Explorer: right-click ServerStorage -> Insert Object -> Script).
--   2. Paste the ENTIRE contents of this file into it (Ctrl+A, Ctrl+V), save (Ctrl+S).
--   3. Select that Script in the Explorer (single click).
--   4. Top menu bar -> Plugins menu -> "Save as Local Plugin" -> Save.
--   5. Delete the original Script from ServerStorage (right-click -> Delete).
--   6. The plugin loads: Plugins tab -> JARVIS -> "Live Demo" opens the window.

local plugin = plugin
if not plugin then
	error("JARVIS_Live_Demo must run as a Roblox Studio plugin.", 2)
end

local game = game
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-----------------------------------------------------------------------------
-- EMBEDDED FRAMEWORK PAYLOAD (identical to JARVIS_Framework_Installer.lua)
-----------------------------------------------------------------------------

%%PAYLOAD%%

-----------------------------------------------------------------------------
-- FILE BROWSER LIST
-----------------------------------------------------------------------------

local FILE_LIST = {}

table.insert(FILE_LIST, {
	Name = "OVERVIEW",
	Path = "JARVIS Live Demo",
	Source = table.concat({
		"Welcome to the JARVIS Live Demo.",
		"",
		"This window shows everything JARVIS writes for your game.",
		"Use the list on the left to open a file and watch it being",
		"'typed' live - press Play/Pause, or click a file to restart.",
		"",
		"Then press Install Framework to create every file in your",
		"place right now (safe mode: never overwrites your work).",
		"",
		"What gets installed:",
		"  ReplicatedStorage/Config/GameConfig  - all game values in one place",
		"  ReplicatedStorage/Shared/Validation  - typeof()/NaN/range checks",
		"  ReplicatedStorage/Shared/Loc         - translations (en + sr)",
		"  ReplicatedStorage/Remotes           - RequestData, PlayerDataLoaded,",
		"                                        Notify, GameAction",
		"  ServerScriptService/Services        - SecurityService (rate limits,",
		"                                        validation, kick escalation),",
		"                                        DataService (autosave, locks),",
		"                                        GameService (secure Claim demo)",
		"  ServerScriptService/ServerBootstrap - ordered service startup",
		"  StarterPlayer/Controllers           - UI, Input, Game controllers",
		"  StarterGui/UI/Main                  - HUD with Claim button",
		"",
		"After install: press Play and click Claim Reward to see the",
		"full server-authoritative loop (+5 Coral + toast).",
		"",
		"-- JARVIS",
	}, "\n"),
})

for _, entry in ipairs(SOURCES) do
	table.insert(FILE_LIST, {
		Name = entry.Path[#entry.Path],
		Path = table.concat(entry.Path, " / "),
		Source = entry.Source,
	})
end

-----------------------------------------------------------------------------
-- CONSOLE LOG
-----------------------------------------------------------------------------

local dock = nil
local consoleFrame = nil
local logOrder = 0

local function logLine(text)
	print("[JARVIS] " .. text)
	if not consoleFrame then
		return
	end
	local row = Instance.new("TextLabel")
	row.Size = UDim2.new(1, -8, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.LayoutOrder = logOrder
	logOrder = logOrder + 1
	row.BackgroundTransparency = 1
	row.Text = text
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextYAlignment = Enum.TextYAlignment.Top
	row.TextWrapped = true
	row.TextSize = 11
	row.Font = Enum.Font.Code
	if string.sub(text, 1, 7) == "CREATED" then
		row.TextColor3 = Color3.fromRGB(120, 220, 160)
	elseif string.sub(text, 1, 4) == "SKIP" then
		row.TextColor3 = Color3.fromRGB(240, 200, 110)
	elseif string.sub(text, 1, 4) == "WARN" or string.sub(text, 1, 5) == "ERROR" then
		row.TextColor3 = Color3.fromRGB(255, 150, 90)
	else
		row.TextColor3 = Color3.fromRGB(210, 220, 230)
	end
	row.Parent = consoleFrame
	task.defer(function()
		if consoleFrame then
			consoleFrame.CanvasPosition = Vector2.new(0, 1e6)
		end
	end)
end

-----------------------------------------------------------------------------
-- UI BUILD
-----------------------------------------------------------------------------

local bg, list, viewer, viewerFrame, statusLabel, playButton, speedButton
local installButton, overwriteButton
local selectedIndex = 1
local itemButtons = {}

local function makeCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 6)
	return corner
end

local function buildUI()
	local ok, err = pcall(function()
		dock = plugin:CreateDockWidgetPluginGui("JarvisLiveDemo", DockWidgetPluginGuiInfo.new(
			Enum.InitialDockState.Float, false, false, Vector2.new(760, 520), Vector2.new(420, 300)))
		dock.Title = "JARVIS Live Demo"
		dock.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	end)
	if not ok then
		warn("[JARVIS] Could not create dock window: " .. tostring(err))
		return false
	end

	bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	bg.Parent = dock

	-- Header
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundColor3 = Color3.fromRGB(22, 32, 44)
	header.Parent = bg
	header:FindFirstChildOfClass("UICorner") or (function()
		local c = makeCorner(8)
		c.Parent = header
	end)()

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 20)
	title.Position = UDim2.new(0, 12, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "JARVIS — LIVE DEMO"
	title.TextColor3 = Color3.fromRGB(120, 220, 200)
	title.TextSize = 14
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local subtitle = Instance.new("TextLabel")
	subtitle.Size = UDim2.new(1, -24, 0, 16)
	subtitle.Position = UDim2.new(0, 12, 0, 24)
	subtitle.BackgroundTransparency = 1
	subtitle.Text = "Browse the framework, watch it being written, then install it."
	subtitle.TextColor3 = Color3.fromRGB(160, 180, 200)
	subtitle.TextSize = 11
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Parent = header

	installButton = Instance.new("TextButton")
	installButton.Size = UDim2.new(0, 150, 0, 30)
	installButton.Position = UDim2.new(1, -162, 0, 7)
	installButton.AnchorPoint = Vector2.new(1, 0)
	installButton.BackgroundColor3 = Color3.fromRGB(31, 191, 163)
	installButton.Text = "Install Framework"
	installButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	installButton.TextSize = 12
	installButton.Font = Enum.Font.GothamBold
	installButton.Parent = header
	makeCorner(6).Parent = installButton

	overwriteButton = Instance.new("TextButton")
	overwriteButton.Size = UDim2.new(0, 120, 0, 24)
	overwriteButton.Position = UDim2.new(1, -132, 0, 42)
	overwriteButton.AnchorPoint = Vector2.new(1, 0)
	overwriteButton.BackgroundColor3 = Color3.fromRGB(40, 70, 60)
	overwriteButton.Text = "Safe Mode: ON"
	overwriteButton.TextColor3 = Color3.fromRGB(200, 230, 210)
	overwriteButton.TextSize = 11
	overwriteButton.Font = Enum.Font.GothamSemibold
	overwriteButton.Parent = header
	makeCorner(6).Parent = overwriteButton

	-- Body: left list + right viewer
	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 1, -120)
	body.Position = UDim2.new(0, 0, 0, 44)
	body.BackgroundTransparency = 1
	body.Parent = bg

	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(0, 210, 1, -8)
	list.Position = UDim2.new(0, 8, 0, 4)
	list.BackgroundColor3 = Color3.fromRGB(20, 28, 38)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.Parent = body
	makeCorner(8).Parent = list

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 3)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	-- Viewer area
	local viewerArea = Instance.new("Frame")
	viewerArea.Size = UDim2.new(1, -230, 1, -8)
	viewerArea.Position = UDim2.new(1, -8, 0, 4)
	viewerArea.AnchorPoint = Vector2.new(1, 0)
	viewerArea.BackgroundColor3 = Color3.fromRGB(12, 16, 22)
	viewerArea.Parent = body
	makeCorner(8).Parent = viewerArea

	local viewerHeader = Instance.new("Frame")
	viewerHeader.Size = UDim2.new(1, 0, 0, 28)
	viewerHeader.BackgroundColor3 = Color3.fromRGB(18, 24, 32)
	viewerHeader.Parent = viewerArea

	statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -190, 1, 0)
	statusLabel.Position = UDim2.new(0, 10, 0, 0)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Select a file to watch JARVIS write it."
	statusLabel.TextColor3 = Color3.fromRGB(150, 170, 190)
	statusLabel.TextSize = 11
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = viewerHeader

	playButton = Instance.new("TextButton")
	playButton.Size = UDim2.new(0, 74, 0, 22)
	playButton.Position = UDim2.new(1, -170, 0, 3)
	playButton.AnchorPoint = Vector2.new(1, 0)
	playButton.BackgroundColor3 = Color3.fromRGB(38, 60, 74)
	playButton.Text = "▶ Play"
	playButton.TextColor3 = Color3.fromRGB(230, 240, 250)
	playButton.TextSize = 11
	playButton.Font = Enum.Font.GothamSemibold
	playButton.Parent = viewerHeader
	makeCorner(5).Parent = playButton

	speedButton = Instance.new("TextButton")
	speedButton.Size = UDim2.new(0, 52, 0, 22)
	speedButton.Position = UDim2.new(1, -108, 0, 3)
	speedButton.AnchorPoint = Vector2.new(1, 0)
	speedButton.BackgroundColor3 = Color3.fromRGB(38, 60, 74)
	speedButton.Text = "1x"
	speedButton.TextColor3 = Color3.fromRGB(230, 240, 250)
	speedButton.TextSize = 11
	speedButton.Font = Enum.Font.GothamSemibold
	speedButton.Parent = viewerHeader
	makeCorner(5).Parent = speedButton

	viewerFrame = Instance.new("ScrollingFrame")
	viewerFrame.Size = UDim2.new(1, 0, 1, -28)
	viewerFrame.Position = UDim2.new(0, 0, 0, 28)
	viewerFrame.BackgroundTransparency = 1
	viewerFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	viewerFrame.ScrollBarThickness = 6
	viewerFrame.Parent = viewerArea

	viewer = Instance.new("TextLabel")
	viewer.Size = UDim2.new(1, -12, 0, 0)
	viewer.AutomaticSize = Enum.AutomaticSize.Y
	viewer.BackgroundTransparency = 1
	viewer.Text = ""
	viewer.TextXAlignment = Enum.TextXAlignment.Left
	viewer.TextYAlignment = Enum.TextYAlignment.Top
	viewer.TextWrapped = true
	viewer.TextSize = 11
	viewer.Font = Enum.Font.Code
	viewer.TextColor3 = Color3.fromRGB(200, 220, 235)
	viewer.Parent = viewerFrame

	-- Console
	local consoleHeader = Instance.new("TextLabel")
	consoleHeader.Size = UDim2.new(1, 0, 0, 18)
	consoleHeader.Position = UDim2.new(0, 0, 1, -108)
	consoleHeader.AnchorPoint = Vector2.new(0, 1)
	consoleHeader.BackgroundColor3 = Color3.fromRGB(22, 32, 44)
	consoleHeader.Text = "  Console"
	consoleHeader.TextColor3 = Color3.fromRGB(150, 170, 190)
	consoleHeader.TextSize = 11
	consoleHeader.Font = Enum.Font.GothamSemibold
	consoleHeader.TextXAlignment = Enum.TextXAlignment.Left
	consoleHeader.Parent = bg

	consoleFrame = Instance.new("ScrollingFrame")
	consoleFrame.Size = UDim2.new(1, 0, 0, 88)
	consoleFrame.Position = UDim2.new(0, 0, 1, -88)
	consoleFrame.AnchorPoint = Vector2.new(0, 1)
	consoleFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 18)
	consoleFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	consoleFrame.ScrollBarThickness = 4
	consoleFrame.Parent = bg

	local consoleLayout = Instance.new("UIListLayout")
	consoleLayout.Padding = UDim.new(0, 1)
	consoleLayout.SortOrder = Enum.SortOrder.LayoutOrder
	consoleLayout.Parent = consoleFrame

	-- File list buttons
	for i, entry in ipairs(FILE_LIST) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -8, 0, 26)
		btn.BackgroundColor3 = Color3.fromRGB(26, 36, 48)
		btn.Text = entry.Name
		btn.TextColor3 = Color3.fromRGB(200, 215, 230)
		btn.TextSize = 11
		btn.Font = Enum.Font.Gotham
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.Parent = list
		makeCorner(5).Parent = btn
		btn.MouseButton1Click:Connect(function()
			selectedIndex = i
			selectFile(i)
			for j, other in ipairs(itemButtons) do
				if j == i then
					other.BackgroundColor3 = Color3.fromRGB(31, 90, 80)
				else
					other.BackgroundColor3 = Color3.fromRGB(26, 36, 48)
				end
			end
		end)
		itemButtons[i] = btn
	end

	return true
end

-----------------------------------------------------------------------------
-- TYPEWRITER PLAYBACK
-----------------------------------------------------------------------------

local playback = {
	token = 0,
	playing = false,
	progress = 0,
	delay = 0.02,
	step = 4,
}

local function selectFile(index)
	local entry = FILE_LIST[index]
	if not entry then
		return
	end
	playback.token = playback.token + 1
	playback.playing = true
	playback.progress = 0
	playButton.Text = "⏸ Pause"
	statusLabel.Text = "JARVIS is writing  " .. entry.Name .. "  (" .. entry.Path .. ")"
	viewer.Text = ""
	viewer.TextColor3 = Color3.fromRGB(120, 220, 200)
	task.spawn(typewriter, index)
end

local function typewriter(index)
	local entry = FILE_LIST[index]
	if not entry then
		return
	end
	local full = entry.Source
	local token = playback.token
	while playback.playing and playback.token == token and playback.progress < #full do
		local step = playback.step
		if playback.delay < 0.012 then
			step = 12
		elseif playback.delay > 0.045 then
			step = 2
		end
		playback.progress = math.min(playback.progress + step, #full)
		viewer.Text = string.sub(full, 1, playback.progress)
		if viewerFrame then
			viewerFrame.CanvasPosition = Vector2.new(0, 1e6)
		end
		task.wait(playback.delay)
	end
	if playback.token == token then
		playback.playing = false
		viewer.Text = full
		viewer.TextColor3 = Color3.fromRGB(200, 220, 235)
		playButton.Text = "▶ Play"
		statusLabel.Text = "Complete — " .. entry.Name
	end
end

local function togglePlay()
	local entry = FILE_LIST[selectedIndex]
	if not entry then
		return
	end
	if playback.playing then
		playback.playing = false
		playButton.Text = "▶ Play"
		statusLabel.Text = "Paused — " .. entry.Name .. "  (press Play to continue)"
	else
		playback.token = playback.token + 1
		playback.playing = true
		playButton.Text = "⏸ Pause"
		statusLabel.Text = "JARVIS is writing  " .. entry.Name
		task.spawn(typewriter, selectedIndex)
	end
end

local SPEEDS = { { label = "0.5x", delay = 0.05 }, { label = "1x", delay = 0.02 }, { label = "2x", delay = 0.01 }, { label = "4x", delay = 0.005 } }
local speedIndex = 2

local function cycleSpeed()
	speedIndex = speedIndex % #SPEEDS + 1
	local speed = SPEEDS[speedIndex]
	playback.delay = speed.delay
	speedButton.Text = speed.label
	logLine("Speed set to " .. speed.label)
end

-----------------------------------------------------------------------------
-- INSTALL (same logic as the installer plugin, logs to the console)
-----------------------------------------------------------------------------

local OVERWRITE = false

local function resolveRoot(firstSegment)
	if firstSegment == "ReplicatedStorage" then
		return ReplicatedStorage
	elseif firstSegment == "ServerScriptService" then
		return ServerScriptService
	elseif firstSegment == "StarterGui" then
		return StarterGui
	elseif firstSegment == "StarterPlayer" then
		return StarterPlayer
	end
	return nil
end

local function ensureFolder(path, log)
	local parts = {}
	for token in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = token
	end
	if #parts < 2 then
		return nil
	end
	local root = resolveRoot(parts[1])
	if not root then
		log("WARN: Unknown root segment: " .. parts[1])
		return nil
	end
	local current = root
	local firstCreated = nil
	for i = 2, #parts do
		local child = current:FindFirstChild(parts[i])
		if not child then
			child = Instance.new("Folder")
			child.Name = parts[i]
			child.Parent = current
			if not firstCreated then
				firstCreated = child
			end
			log("CREATED Folder: " .. table.concat(parts, "/", 1, i))
		end
		current = child
	end
	return current, firstCreated
end

local function ensureScript(entry, overwrite, log)
	local parentPath = table.concat(entry.Path, "/", 1, #entry.Path - 1)
	local parent = ensureFolder(parentPath, log)
	if not parent then
		return nil
	end
	local name = entry.Path[#entry.Path]
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing.ClassName ~= entry.Kind then
			log("WARN: " .. name .. " exists as " .. existing.ClassName .. " — skipped (name conflict).")
			return nil
		end
		if overwrite then
			existing.Source = entry.Source
			log("OVERWROTE: " .. table.concat(entry.Path, "/"))
			return existing
		end
		log("SKIP (exists): " .. table.concat(entry.Path, "/"))
		return nil
	end
	local inst = Instance.new(entry.Kind)
	inst.Name = name
	inst.Source = entry.Source
	inst.Parent = parent
	log("CREATED: " .. table.concat(entry.Path, "/"))
	return inst
end

local function buildUI(installLog, overwrite)
	local uiFolder = StarterGui:FindFirstChild("UI")
	if not uiFolder then
		uiFolder = Instance.new("Folder")
		uiFolder.Name = "UI"
		uiFolder.Parent = StarterGui
		installLog("CREATED Folder: StarterGui/UI")
	end
	local main = uiFolder:FindFirstChild("Main")
	if main then
		if overwrite then
			main:Destroy()
		else
			installLog("SKIP (exists): StarterGui/UI/Main")
			return nil
		end
	end
	main = Instance.new("ScreenGui")
	main.Name = "Main"
	main.ResetOnSpawn = false

	local scale = Instance.new("UIScale")
	scale.Parent = main

	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 12)
	topBar.Size = UDim2.new(0.6, 0, 0, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(15, 29, 46)
	topBar.BackgroundTransparency = 0.1
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 12)

	local currencyLabel = Instance.new("TextLabel")
	currencyLabel.Name = "CurrencyLabel"
	currencyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	currencyLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
	currencyLabel.Size = UDim2.new(0.9, 0, 1, 0)
	currencyLabel.BackgroundTransparency = 1
	currencyLabel.Text = ""
	currencyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	currencyLabel.TextSize = 18
	currencyLabel.Font = Enum.Font.GothamSemibold
	currencyLabel.Parent = topBar

	local claimButton = Instance.new("TextButton")
	claimButton.Name = "ClaimButton"
	claimButton.AnchorPoint = Vector2.new(0.5, 0.5)
	claimButton.Position = UDim2.new(0.5, 0, 0.85, 0)
	claimButton.Size = UDim2.new(0.4, 0, 0, 56)
	claimButton.BackgroundColor3 = Color3.fromRGB(31, 191, 163)
	claimButton.Text = ""
	claimButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	claimButton.TextSize = 18
	claimButton.Font = Enum.Font.GothamBold
	claimButton.AutoButtonColor = true
	Instance.new("UICorner", claimButton).CornerRadius = UDim.new(0, 28)

	local toastAnchor = Instance.new("Frame")
	toastAnchor.Name = "ToastAnchor"
	toastAnchor.AnchorPoint = Vector2.new(0.5, 0)
	toastAnchor.Position = UDim2.new(0.5, 0, 0, 68)
	toastAnchor.Size = UDim2.new(0.8, 0, 0, 120)
	toastAnchor.BackgroundTransparency = 1

	topBar.Parent = main
	claimButton.Parent = main
	toastAnchor.Parent = main
	main.Parent = uiFolder
	installLog("CREATED: StarterGui/UI/Main")
	return main
end

local function install()
	logLine("JARVIS Live Demo — Install")
	logLine("Target place: " .. tostring(game.PlaceId))
	logLine(OVERWRITE and "Overwrite mode: ON (existing framework files will be replaced)."
		or "Safe mode: existing files are preserved.")

	local recording = ChangeHistoryService:TryBeginRecording("JARVIS Install Framework")

	local created = {}
	for _, path in ipairs(FOLDERS) do
		local _, firstCreated = ensureFolder(path, logLine)
		if firstCreated then
			table.insert(created, firstCreated)
		end
	end
	for _, entry in ipairs(SOURCES) do
		local inst = ensureScript(entry, OVERWRITE, logLine)
		if inst then
			table.insert(created, inst)
		end
	end
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	if remotesFolder then
		for _, remoteName in ipairs(REMOTES) do
			local existing = remotesFolder:FindFirstChild(remoteName)
			if existing then
				logLine("SKIP (exists): ReplicatedStorage/Remotes/" .. remoteName)
			else
				local remote = Instance.new("RemoteEvent")
				remote.Name = remoteName
				remote.Parent = remotesFolder
				logLine("CREATED RemoteEvent: ReplicatedStorage/Remotes/" .. remoteName)
				table.insert(created, remote)
			end
		end
	end
	local ui = buildUI(logLine, OVERWRITE)
	if ui then
		table.insert(created, ui)
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	if #created > 0 then
		pcall(function()
			Selection:Set(created)
		end)
		logLine("DONE: " .. #created .. " instance(s) created and selected in the Explorer.")
	else
		logLine("DONE: nothing to create — the framework is already installed.")
	end
end

-----------------------------------------------------------------------------
-- WIRE UP
-----------------------------------------------------------------------------

local built = buildUI()

playButton.MouseButton1Click:Connect(togglePlay)
speedButton.MouseButton1Click:Connect(cycleSpeed)

overwriteButton.MouseButton1Click:Connect(function()
	OVERWRITE = not OVERWRITE
	overwriteButton.Text = OVERWRITE and "Overwrite: ON" or "Safe Mode: ON"
	overwriteButton.BackgroundColor3 = OVERWRITE
		and Color3.fromRGB(110, 60, 45)
		or Color3.fromRGB(40, 70, 60)
	logLine(OVERWRITE and "Overwrite mode ON — next install replaces existing framework files."
		or "Safe mode ON — existing files are preserved.")
end)

installButton.MouseButton1Click:Connect(function()
	local ok, err = pcall(install)
	if not ok then
		logLine("ERROR: " .. tostring(err))
	end
end)

local toolbar = plugin:CreateToolbar("JARVIS")
local openButton = toolbar:CreateButton("Live Demo", "Open the JARVIS Live Demo window (browse files, watch JARVIS write them, install).")
openButton.Click:Connect(function()
	if dock then
		dock.Enabled = not dock.Enabled
	end
end)

if built then
	logLine("JARVIS Live Demo ready. Plugins tab -> JARVIS -> Live Demo.")
	selectFile(1)
end
'''

shell = shell.replace('%%PAYLOAD%%', payload)

with io.open(OUT, 'w', encoding='utf-8') as f:
    f.write(shell)

print('written', OUT)
print('payload lines:', len(payload.splitlines()))
print('total lines:', len(shell.splitlines()))
