__players = {}
for i = 1, 2 do
	local player = Instance.new("Player", game:GetService("Players"))
	player.Name = "Tester" .. i
	local char = Instance.new("Model", game:GetService("Workspace"))
	local hrp = Instance.new("Part", char)
	hrp.Name = "HumanoidRootPart"
	hrp.Position = Vector3.new(i * 6, 5, -300)
	local hum = Instance.new("Humanoid", char)
	hum.Health = 100
	hum.MaxHealth = 100
	char.__player = player
	player.Character = char
	table.insert(__players, player)
end
__setPlayers(__players)
_players = __players
