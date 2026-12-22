-- Put this into ServerScriptService and press Play. It prints PASS or FAIL for every case.
local Check2027 = require(game:GetService("ReplicatedStorage"):WaitForChild("Check2027"))

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passed += 1
		print("[Check2027Test] PASS", name)
	else
		failed += 1
		warn("[Check2027Test] FAIL", name, detail)
	end
end

local function rulesOf(source: string, isClient: boolean?): string
	local list = {}
	for _, finding in Check2027.scanSource(source, isClient) do
		table.insert(list, finding.rule .. ":" .. finding.line)
	end
	return table.concat(list, " ")
end
local function expect(name: string, source: string, wanted: string, isClient: boolean?)
	local got = rulesOf(source, isClient)
	check(name, got == wanted, `expected "{wanted}", got "{got}"`)
end

-- comments and strings
expect("line comment", "-- neck.C0 = x\nlocal a = 1", "")
expect("block comment", "--[[ Motor6D\nneck.C0 = x ]] local a\n--[==[ .Chatted ]] ]==]", "")
expect("two dashes inside a string", 'local s = "--"; neck.C0 = CFrame.new()', "joints:1")
expect("escaped quote", 'local s = "\\"--"; neck.C0 = CFrame.new()', "joints:1")
expect("long string is kept, lines stay right", "local s = [[\n--\n]]\nneck.C1 = x", "joints:4")
check("length and lines are kept", #Check2027.stripComments("a --b\nc") == 7)

-- 18 February
expect("write to C0", "neck.C0 = original * turn", "joints:1")
expect("write with *=", "neck.C0 *= turn", "joints:1")
expect("write by name", 'joints["Neck"].C0 = turn', "joints:1")
expect("read C0", "local original = neck.C0\nif neck.C0 == original then end", "")
expect("find Motor6D", 'for _, m in rig:GetDescendants() do\n\tif m:IsA("Motor6D") then end\nend', "joints:2")
expect("handles both kinds", 'if m:IsA("Motor6D") or m:IsA("AnimationConstraint") then end', "")
expect("own Motor6D for a weapon", 'local grip = Instance.new("Motor6D")', "")
expect("accessory weld", 'handle:FindFirstChild("AccessoryWeld")', "joints:1")

-- 21 January
expect("asset", "local info = Market:GetProductInfoAsync(id, Enum.InfoType.Asset)\nowned[info.ProductId] = true", "productId:2")
expect("no type means asset", "local info = Market:GetProductInfo(id)\nprint(info.ProductId)", "productId:2")
expect("developer product", "local info = Market:GetProductInfoAsync(id, Enum.InfoType.Product)\nprint(info.ProductId)", "")
expect("type on the next line", "local info = Market:GetProductInfoAsync(\n\tid,\n\tEnum.InfoType.Product)\nprint(info.ProductId)", "")
expect("receipt", "Market:GetProductInfo(id)\nlocal give = products[receiptInfo.ProductId]", "")
expect("other field", "local info = Market:GetProductInfo(id)\nprint(info.ProductIdText, info.Name)", "")

-- 15 January
expect("bundle, client, other player", "Market:PlayerOwnsBundleAsync(other, 1)", "bundle:1", true)
expect("bundle, client, own player", "Market:PlayerOwnsBundleAsync(Players.LocalPlayer, 1)", "", true)
expect("bundle, server", "Market:PlayerOwnsBundleAsync(other, 1)", "", false)
expect("bundle, module", "Market:PlayerOwnsBundleAsync(other, 1)", "bundle:1")

-- May
expect("Chatted", "player.Chatted:Connect(run)", "chat:1")
expect("other event", "player.ChattedCount += 1", "")
expect("incoming message", "TextChatService.OnIncomingMessage = f", "chat:1")
expect("phrase", 'channel:SendAsync("Hello")', "chat:1")

-- the walk over a place
local folder = Instance.new("Folder")
local a = Instance.new("ModuleScript"); a.Name = "A"; a.Parent = folder
local b = Instance.new("LocalScript"); b.Name = "B"; b.Parent = a
local c = Instance.new("Script"); c.Name = "C"; c.Parent = folder
local sources = { A = "neck.C0 = x", B = "Market:PlayerOwnsBundleAsync(p, 1)", C = "Market:PlayerOwnsBundleAsync(p, 1)" }
local results, count = Check2027.scan(folder, function(item) return sources[item.Name] end)
check("reads every script", count == 3, count)
check("reports two of them", #results == 2 and results[1].script == a and results[2].script == b, #results)
local _, none = Check2027.scan(folder)
check("game scripts can't read Source, no error", none == 0, none)

print(`[Check2027Test] DONE passed={passed} failed={failed}`)
