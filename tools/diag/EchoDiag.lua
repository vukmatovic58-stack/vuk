--// ECHO DIAG v4 — compiles EchoManager's own source in front of you and, if it
--// compiles, actually starts it. Panel follows your character.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SSS = game:GetService("ServerScriptService")

local NAMES = { "RoundStateEvent", "EchoEvent", "EchoRevealEvent", "KnockbackEvent", "ShopEvent",
	"PopupEvent", "TutorialEvent", "HeartbeatEvent", "GhostEvent", "NoiseEvent",
	"ClapWaveEvent", "ModifierEvent", "FinaleEvent", "HudEvent", "GrabEvent" }

local status = "not tried yet"
local tried = false

local function nearest()
	local hits, miss = 0, {}
	for _, n in ipairs(NAMES) do
		if RS:FindFirstChild(n) then hits = hits + 1 else table.insert(miss, n) end
	end
	return hits, miss
end

local function attempt()
	tried = true
	local mgr = SSS:FindFirstChild("EchoManager")
	if not mgr then status = "MANAGER IS MISSING"; return end
	local src = ""
	local okSrc = pcall(function() src = mgr.Source end)
	if not okSrc or #src == 0 then status = "SOURCE UNREADABLE / EMPTY"; return end
	local ls = rawget(_G, "loadstring")
	if type(ls) ~= "function" then status = "loadstring OFF, retrying"; return end
	local chunk, err = ls(src, "EchoManagerReload")
	if not chunk then
		status = "COMPILE ERROR: " .. tostring(err):sub(1, 240)
		return
	end
	status = "COMPILES OK - STARTING"
	task.spawn(function()
		local ok, e = pcall(chunk)
		if not ok then
			status = "RUNTIME ERROR: " .. tostring(e):sub(1, 240)
		end
	end)
end

pcall(function() SSS.LoadStringEnabled = true end)

local function report()
	local hits, miss = nearest()
	local out = {}
	table.insert(out, "REMOTES " .. hits .. "/15")
	local mgr = SSS:FindFirstChild("EchoManager")
	if mgr then
		local n = 0
		pcall(function() n = #mgr.Source end)
		table.insert(out, "MGR len=" .. n .. " en=" .. tostring(mgr.Enabled))
	else
		table.insert(out, "MGR MISSING")
	end
	table.insert(out, "STATUS " .. status)
	if #miss > 0 then table.insert(out, "NO " .. table.concat(miss, " ")) end
	for _, p in ipairs(Players:GetPlayers()) do
		local l = p:FindFirstChild("leaderstats")
		local c = l and l:FindFirstChild("Coins")
		table.insert(out, p.Name .. " stats=" .. (l and "yes" or "NO") .. " coins=" .. tostring(c and c.Value or "-"))
	end
	return table.concat(out, "\n")
end

local function attach(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "EchoDiagPanel"
	bb.Adornee = root
	bb.AlwaysOnTop = true
	bb.MaxDistance = 500
	bb.Size = UDim2.fromOffset(760, 300)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	bb.Parent = root
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BackgroundTransparency = UDim2.fromScale(1, 1), Color3.fromRGB(6, 8, 12), 0.05
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	lbl.Font, lbl.TextSize = Enum.Font.Code, 14
	lbl.TextXAlignment, lbl.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	lbl.TextWrapped = true
	lbl.Parent = bb
	task.spawn(function()
		while root.Parent do
			local t = report()
			lbl.Text = t
			local good = string.find(t, "REMOTES 15", 1, true) or string.find(t, "COMPAT", 1, true)
			lbl.TextColor3 = good and Color3.fromRGB(130, 255, 150) or Color3.fromRGB(255, 120, 105)
			task.wait(0.5)
		end
	end)
end

task.spawn(function()
	task.wait(3)
	if not tried then attempt() end
end)

for _, p in ipairs(Players:GetPlayers()) do attach(p.Character) end
Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(attach)
	if p.Character then attach(p.Character) end
end)

task.spawn(function()
	while true do
		print("[EchoDiag] " .. report():gsub("\n", " | "))
		task.wait(2)
	end
end)
