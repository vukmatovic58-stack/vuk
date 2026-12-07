# BLUFF — the lie duel

**One sentence:** two players, one question, one number — and only one of them is telling the truth.

**The clip:** *"He wrote 41. The real answer was 9. I picked 41."* Then the loser is thrown out of their chair.

---

## The rules

1. A question goes up that has a real number answer. **Only the LIAR sees the truth.**
2. The liar builds a fake number with `-10 / -1 / +1 / +10` and sends it. (20 seconds.)
3. The reader sees **two cards** — the truth and the lie, shuffled on the server — and taps one. (12 seconds.)
4. Reader picks the truth → reader scores. Reader picks the lie → liar scores.
5. Roles swap every round. **First to 5 points** wins, 9 rounds maximum.
6. The loser of each round is launched out of their seat. That is the punchline, and it is the thing a phone camera catches.

Solo works: with one player in the server, **the empty chair is taken by the house** — it writes believable lies and reads you slightly better than coin-flip. So you can practice alone, and a real second player always beats a bot.

---

## What makes it different from the "guess" games

Every game on that shelf asks *"what is the value?"*. BLUFF asks *"can you read this person?"*.

- The value is irrelevant. **The lie is written by the other player**, so the answer is a human, not a fact.
- That means the skill is real and learnable: liars avoid the true number by a *round* distance, they pick numbers that "feel like facts", they panic and drift toward 0 or 100. You learn to spot it. That's the pattern the brain gets to eat.
- Failure is always attributable — you picked wrong, not the game. Nobody blames the dice.

## Design checklist it was built against

| Rule (from `docs/RESEARCH.md`) | How BLUFF does it |
|---|---|
| Loop in one breath | question → lie → pick → reveal → score |
| First reward under 2 minutes | first round starts 4s after you sit |
| Session complete at 5 min | one duel is ~3–5 minutes |
| Sawtooth difficulty | the liar gets better as you learn them; roles alternate |
| Visible persistent status | "LIES READ: 62%" and a win/loss record, saved |
| HUD in the top third | question card top, actions centre, toast under it |
| 44px+ touch targets | smallest button is 128×72 |
| Every tap answers | sound + colour on every press |
| Money = expression only | planned: titles/table skins. Nothing that decides a duel |

---

## Installing it (one time, new place)

**Do not paste this into the ECHO place.** Two games in one place fight over the camera and the HUD. Make a new place.

1. Studio → **New** → **Baseplate** → save it under a new name (e.g. *Bluff*).
2. **Home → Game Settings → Security → Allow HTTP Requests** → on.
3. **View → Command Bar**, paste this, press **Enter**:

```lua
local Http = game:GetService("HttpService")
local URL = "https://raw.githubusercontent.com/vukmatovic58-stack/vuk/arena/1cb90539-vuk/live/bluff.json"

local function parentFor(path)
	if string.find(string.lower(path), "starterplayer") then
		return game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	end
	return game:GetService("ServerScriptService")
end

local function apply(bundle)
	local n = 0
	for _, item in ipairs(bundle.scripts or {}) do
		local parent = parentFor(item.parent or "")
		local target = parent and parent:FindFirstChild(item.name)
		if target and target:IsA("LuaSourceContainer") then
			if target.Source ~= item.source then
				target.Source = item.source
				n = n + 1
			end
		elseif parent then
			local inst = Instance.new(item.class or "Script")
			inst.Name = item.name
			inst.Source = item.source
			inst.Parent = parent
			n = n + 1
		end
	end
	return n
end

local ok0, first = pcall(function() return Http:GetAsync(URL, true) end)
if not ok0 then
	warn("[BLUFF LIVE] FAILED: " .. tostring(first))
	warn("[BLUFF LIVE] -> Game Settings > Security > Allow HTTP Requests")
else
	print("[BLUFF LIVE] connected")
	local n = apply(Http:JSONDecode(first))
	print("[BLUFF LIVE] first sync: " .. n .. " script(s) written")
	while true do
		task.wait(5)
		local ok, body = pcall(function() return Http:GetAsync(URL, true) end)
		if ok then
			local ok2, b = pcall(function() return Http:JSONDecode(body) end)
			if ok2 then
				local c = apply(b)
				if c > 0 then print("[BLUFF LIVE] " .. c .. " script(s) updated") end
			end
		end
	end
end
```

4. Output should say `[BLUFF LIVE] connected` then `first sync: 3 script(s) written`.
5. Press **Play**.

From then on the same pipe we already use updates BLUFF too — I push, your place follows.

---

## Fastest install: the port 8099 page (no files, no HTTP setting)

`python3 tools/serve8099.py` serves a page on **port 8099** with the three JSON blocks pre-filled:

1. Open the live preview for port **8099** (the page titled *BLUFF — build files*).
2. Plugins tab → **Arena Builder**.
3. Click **Copy** on block 1 → click in the plugin box → **Ctrl+A**, **Ctrl+V** → **Build into Game**.
4. Same for blocks 2 and 3. Then **Play**.

This route never touches disk and does not need *Allow HTTP Requests* — the plugin only writes scripts.

---

## Testing it

- **Alone:** press Play, sit down, you'll be the liar half the time and the reader half the time. The house takes the other chair.
- **Two players:** open **Test → Clients and Servers → 2 players**, press Start. One device is the liar, one is the reader.
- **Phone:** Test → Device → iPhone. The step buttons are 128×72; the cards are 320×200.

## Known limits (v1)

- Rooms are not paired — everyone in the place shares one table (2 seats). A queue system is the next step if it's ever full.
- The bot does not learn your tells. A "house that remembers how you play" is the obvious v2.
- Questions are about the room we build, so they're all answerable by looking. Real-world trivia needs a data source and a licence.
- No audio beyond UI clicks — no voice, no music. Deliberate: silence makes the reveal land.
