--[[
	IRONHOLD - Roblox Studio plugin.

	A dockable panel in the style of Lemonade: open it from the Plugins tab, click
	Install, and the project structure is created in your place.

	INSTALL (once)
	  1. ServerStorage -> insert a Script -> rename it "Ironhold"
	  2. Paste this whole file into it
	  3. Select it in Explorer, then Plugins menu -> Save as Local Plugin -> Save
	  4. Delete that script from ServerStorage
	  5. An IRONHOLD button appears in the Plugins tab

	The panel is a DockWidgetPluginGui. Its children are parented directly to the
	widget, because a plugin widget already behaves like a ScreenGui - wrapping the
	UI in a ScreenGui would not render.

	SAFETY
	  - Every change is recorded through ChangeHistoryService, so Ctrl+Z undoes it.
	  - Only instances carrying the IronholdOwned attribute are overwritten or removed.
	  - Re-running Install is safe; existing folders and remotes are reused.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")

local ATTR = "IronholdOwned"
local VERSION = 1

local SERVER_STUB = [==[
-- IRONHOLD server entry point.
-- Authoritative game logic belongs here. Nothing in here trusts the client.
print("[IRONHOLD] Server ready.")
]==]

local CLIENT_STUB = [==[
-- IRONHOLD client entry point.
-- Presentation only. The server owns every value shown here.
print("[IRONHOLD] Client ready.")
]==]

local CONTAINERS = {
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	StarterGui = StarterGui,
}

local FOLDER_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ReplicatedStorage/Ironhold/Config",
	"ReplicatedStorage/Ironhold/Shared",
	"ReplicatedStorage/Ironhold/Remotes",
	"ServerScriptService/Ironhold",
	"ServerScriptService/Ironhold/Services",
	"StarterGui/Ironhold",
	"StarterGui/Ironhold/UI",
}

local ROOT_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ServerScriptService/Ironhold",
	"StarterGui/Ironhold",
}

local REMOTES = { "PlaceBuilding", "UpgradeBuilding", "RemoveBuilding", "RegisterHit", "StateSync" }

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------

local function splitPath(path)
	local parts = {}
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
		return nil, "unknown container " .. tostring(containerName)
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

local function playerScriptsFolder()
	local existing = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "StarterPlayerScripts"
	folder.Parent = StarterPlayer
	return folder
end

local function setScript(parent, name, className, source)
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing:GetAttribute(ATTR) then
			existing.Source = source
			return existing, false
		end
		return nil, false
	end
	local script = Instance.new(className)
	script.Name = name
	script.Source = source
	script:SetAttribute(ATTR, VERSION)
	script.Parent = parent
	return script, true
end

----------------------------------------------------------------
-- Install / remove
----------------------------------------------------------------

local function install()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD install")

	local folders, remotes, created, problems = 0, 0, 0, {}

	-- Detect roots that already exist but are not ours BEFORE creating anything.
	-- Adopting one would let Remove later destroy content the user made themselves.
	local foreign = {}
	for _, path in ipairs(ROOT_PATHS) do
		local existing = resolve(path)
		if existing and not existing:GetAttribute(ATTR) then
			foreign[path] = true
		end
	end

	for _, path in ipairs(FOLDER_PATHS) do
		local folder, err = resolveOrCreate(path)
		if folder then
			folders = folders + 1
		else
			table.insert(problems, path .. ": " .. tostring(err))
		end
	end

	for _, path in ipairs(ROOT_PATHS) do
		if foreign[path] then
			table.insert(problems, path
				.. " already existed and is not plugin-owned; left unmanaged so Remove cannot delete it")
		else
			local root = resolve(path)
			if root then
				root:SetAttribute(ATTR, VERSION)
			end
		end
	end

	local remotesFolder = resolve("ReplicatedStorage/Ironhold/Remotes")
	if remotesFolder then
		for _, name in ipairs(REMOTES) do
			if not remotesFolder:FindFirstChild(name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = remotesFolder
				remotes = remotes + 1
			end
		end
	else
		table.insert(problems, "Remotes folder missing")
	end

	local serverFolder = resolve("ServerScriptService/Ironhold")
	if serverFolder then
		local _, wasCreated = setScript(serverFolder, "Server", "Script", SERVER_STUB)
		if wasCreated then
			created = created + 1
		end
	else
		table.insert(problems, "ServerScriptService/Ironhold missing")
	end

	local controllersParent = playerScriptsFolder()
	local controllers = controllersParent:FindFirstChild("Ironhold")
	if not controllers then
		controllers = Instance.new("Folder")
		controllers.Name = "Ironhold"
		controllers:SetAttribute(ATTR, VERSION)
		controllers.Parent = controllersParent
	end
	local _, clientCreated = setScript(controllers, "Client", "LocalScript", CLIENT_STUB)
	if clientCreated then
		created = created + 1
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	return {
		Folders = folders,
		Remotes = remotes,
		Scripts = created,
		Problems = problems,
	}
end

local function uninstall()
	local recording = ChangeHistoryService:TryBeginRecording("IRONHOLD remove")
	local removed = 0

	for _, path in ipairs(ROOT_PATHS) do
		local root = resolve(path)
		if root and root:GetAttribute(ATTR) then
			root:Destroy()
			removed = removed + 1
		end
	end

	local controllersParent = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local controllers = controllersParent and controllersParent:FindFirstChild("Ironhold")
	if controllers and controllers:GetAttribute(ATTR) then
		controllers:Destroy()
		removed = removed + 1
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	return removed
end

local function installedState()
	local hasRemotes = resolve("ReplicatedStorage/Ironhold/Remotes") ~= nil
	local hasServer = false
	local serverFolder = resolve("ServerScriptService/Ironhold")
	if serverFolder and serverFolder:FindFirstChild("Server") then
		hasServer = true
	end
	local controllersParent = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local controllers = controllersParent and controllersParent:FindFirstChild("Ironhold")
	local hasClient = controllers ~= nil and controllers:FindFirstChild("Client") ~= nil
	return hasRemotes and hasServer and hasClient
end

----------------------------------------------------------------
-- Panel
----------------------------------------------------------------

local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Right,
	true,
	false,
	320, 420,
	280, 320
)

local widget = nil
do
	local ok, result = pcall(function()
		return plugin:CreateDockWidgetPluginGui("IronholdPanel", widgetInfo)
	end)
	if ok then
		widget = result
	end
end

local statusLabel
local logLabel
local logScroll

local function logLine(text)
	print("[IRONHOLD] " .. text)
	if logLabel then
		if logLabel.Text == "" then
			logLabel.Text = text
		else
			logLabel.Text = logLabel.Text .. "\n" .. text
		end
	end
	-- The label grows on the next frame, so defer the scroll or the newest line
	-- stays below the fold and it looks like the install never finished.
	if logScroll then
		task.defer(function()
			logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
		end)
	end
end

local function refreshStatus()
	if not statusLabel then
		return
	end
	if installedState() then
		statusLabel.Text = "Installed - press Play"
		statusLabel.TextColor3 = Color3.fromRGB(126, 211, 140)
	else
		statusLabel.Text = "Not installed in this place"
		statusLabel.TextColor3 = Color3.fromRGB(230, 176, 96)
	end
end

local function runInstall()
	logLine("Installing...")
	local ok, result = pcall(install)
	if not ok then
		logLine("Failed: " .. tostring(result))
		refreshStatus()
		return
	end
	logLine(("Done: %d folders, %d remotes, %d scripts."):format(
		result.Folders, result.Remotes, result.Scripts))
	for _, problem in ipairs(result.Problems) do
		logLine("Warning: " .. problem)
	end
	refreshStatus()
end

local function runUninstall()
	logLine("Removing...")
	local ok, result = pcall(uninstall)
	if ok then
		logLine("Removed " .. tostring(result) .. " folder(s).")
	else
		logLine("Failed: " .. tostring(result))
	end
	refreshStatus()
end

local function buildPanel()
	if not widget then
		warn("[IRONHOLD] Could not create the panel; use the toolbar Install button.")
		return
	end
	widget.Name = "IronholdPanel"
	widget.Title = "IRONHOLD"

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Root"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	rootFrame.BorderSizePixel = 0
	rootFrame.Parent = widget

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = rootFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = rootFrame

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 245, 245)
	title.Text = "IRONHOLD"
	title.LayoutOrder = 1
	title.Parent = rootFrame

	statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextSize = 14
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = ""
	statusLabel.LayoutOrder = 2
	statusLabel.Parent = rootFrame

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
		button.Parent = rootFrame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = button
		return button
	end

	local installButton = makeButton(3, "Install IRONHOLD", Color3.fromRGB(56, 128, 84))
	local removeButton = makeButton(4, "Remove IRONHOLD", Color3.fromRGB(140, 62, 58))

	logScroll = Instance.new("ScrollingFrame")
	logScroll.BackgroundTransparency = 1
	logScroll.Size = UDim2.new(1, 0, 1, -170)
	logScroll.BorderSizePixel = 0
	logScroll.ScrollBarThickness = 4
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	logScroll.LayoutOrder = 5
	logScroll.Parent = rootFrame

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

	installButton.Activated:Connect(runInstall)
	removeButton.Activated:Connect(runUninstall)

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
		warn("[IRONHOLD] Panel unavailable; use the Install button.")
	end
end)

quickInstall.Click:Connect(runInstall)

print("[IRONHOLD] Plugin loaded.")
