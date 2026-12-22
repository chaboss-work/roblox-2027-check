--!strict
--[[
	Check2027: find the scripts in your place that Roblox changes in 2027 can break.

	  15 Jan 2027  PlayerOwnsBundleAsync: client checks of another player can fail with HTTP 403
	  21 Jan 2027  GetProductInfoAsync: ProductId becomes 0 for assets and game passes
	  18 Feb 2027  Avatar Joint Upgrade: R15 avatars no longer have Motor6D joints, the opt-out is removed
	  May 2027     Chat: Player.Chatted and OnIncomingMessage give no text, phrases sent by scripts are not delivered

	Use it in Studio, in Edit mode. Put this ModuleScript into ReplicatedStorage, then run in the Command Bar:
		require(game.ReplicatedStorage.Check2027).run()
	It only reads your scripts and prints a report. Delete the module when you are done.

	The check looks at the text of each line. It can't follow values between scripts, so read every line
	it reports, and test the game even if the report is empty.
	MIT license. https://github.com/chaboss-work/roblox-2027-check
]]

export type Finding = { rule: string, line: number, text: string, advice: string }

local Check2027 = {}

Check2027.Rules = {
	bundle = { date = "15 Jan 2027", title = "PlayerOwnsBundleAsync respects inventory privacy" },
	productId = { date = "21 Jan 2027", title = "ProductId is 0 for assets and game passes" },
	joints = { date = "18 Feb 2027", title = "R15 avatars use AnimationConstraint instead of Motor6D" },
	chat = { date = "May 2027", title = "Chat text and scripted phrases" },
}
local ORDER = { "bundle", "productId", "joints", "chat" }

-- Replaces comments with spaces, keeps strings and line numbers.
function Check2027.stripComments(source: string): string
	local out: { string } = {}
	local i, n = 1, #source
	local function keep(last: number)
		table.insert(out, string.sub(source, i, last))
		i = last + 1
	end
	while i <= n do
		local char = string.sub(source, i, i)
		if char == "-" and string.sub(source, i, i + 1) == "--" then
			local equals = string.match(source, "^%-%-%[(=*)%[", i)
			local last
			if equals then
				local _, stop = string.find(source, "]" .. equals .. "]", i, true)
				last = stop or n
			else
				last = (string.find(source, "\n", i, true) or n + 1) - 1
			end
			table.insert(out, (string.gsub(string.sub(source, i, last), "[^\n]", " ")))
			i = last + 1
		elseif char == '"' or char == "'" or char == "`" then
			local j = i + 1
			while j <= n do
				local c = string.sub(source, j, j)
				if c == "\\" then
					j += 1
				elseif c == char or (c == "\n" and char ~= "`") then
					break
				end
				j += 1
			end
			keep(math.min(j, n))
		elseif string.match(source, "^%[=*%[", i) then
			local equals = string.match(source, "^%[(=*)%[", i) :: string
			local _, stop = string.find(source, "]" .. equals .. "]", i, true)
			keep(stop or n)
		else
			local nextStop = string.find(source, "[%-\"'`%[]", i + 1) or n + 1
			keep(nextStop - 1)
		end
	end
	return table.concat(out)
end

-- Checks one script. `isClient` is true for a LocalScript, false for a server Script, nil if unknown (a module).
function Check2027.scanSource(source: string, isClient: boolean?): { Finding }
	local findings: { Finding } = {}
	local clean = Check2027.stripComments(source)
	local lines = string.split(clean, "\n")
	local original = string.split(source, "\n")

	local function add(rule: string, line: number, advice: string)
		local text = string.match(original[line] or "", "^%s*(.-)%s*$") or ""
		table.insert(findings, { rule = rule, line = line, text = string.sub(text, 1, 120), advice = advice })
	end

	-- GetProductInfo for an asset or a pass: any call that does not say Product or Subscription
	local asksAssetOrPass = false
	for index, line in lines do
		if string.find(line, "GetProductInfo", 1, true) then
			local call = line .. (lines[index + 1] or "") .. (lines[index + 2] or "")
			if not string.find(call, "InfoType%.Product") and not string.find(call, "InfoType%.Subscription") then
				asksAssetOrPass = true
			end
		end
	end
	local knowsNewJoints = string.find(clean, "AnimationConstraint", 1, true) ~= nil

	for index, line in lines do
		if isClient ~= false and string.find(line, "PlayerOwnsBundle", 1, true) and not string.find(line, "LocalPlayer", 1, true) then
			add("bundle", index, "If this checks another player, move it to a server Script and wrap it in pcall.")
		end

		if asksAssetOrPass and string.find(line, "%.ProductId%f[%W]") and not string.find(string.lower(line), "receipt", 1, true) then
			add("productId", index, "If this comes from an asset or a game pass, use the id you passed into the call.")
		end

		if string.find(line, "[%.%]]C[01]%s*[%+%-%*]?=[^=]") then
			add("joints", index, "C0 and C1 are read-only on the new avatar joints. Change Transform in RunService.PreSimulation.")
		elseif string.find(line, "Motor6D", 1, true) and not knowsNewJoints and not string.find(line, "Instance%.new") then
			add("joints", index, "New R15 joints are not Motor6D. Look for AnimationConstraint first, then Motor6D.")
		elseif string.find(line, "AccessoryWeld", 1, true) and not string.find(clean, "AccessoryRigidConstraint", 1, true) then
			add("joints", index, "Rigid R15 accessories use AccessoryRigidConstraint instead of AccessoryWeld.")
		end

		if string.find(line, "%.Chatted%f[%W]") then
			add("chat", index, "Chatted gives no message text. Use TextChatCommand for commands.")
		elseif string.find(line, "OnIncomingMessage", 1, true) then
			add("chat", index, "OnIncomingMessage gives no message text. Move commands to TextChatCommand.")
		elseif string.find(line, ":SendAsync%s*%(") then
			add("chat", index, "Phrases sent by a script are not delivered. Use Quick Words from Creator Hub.")
		end
	end
	return findings
end

local function isClientScript(script: Instance): boolean?
	if script:IsA("LocalScript") then
		return true
	elseif script:IsA("Script") then
		local context = script.RunContext
		if context == Enum.RunContext.Client then
			return true
		elseif context == Enum.RunContext.Server or context == Enum.RunContext.Legacy then
			return false
		end
	end
	return nil
end

-- Checks every script under `root`. Returns { { script = Instance, findings = {...} } } and the number of scripts read.
-- `readSource` is only needed by the tests: game scripts can't read Source, the Command Bar and plugins can.
function Check2027.scan(root: Instance, readSource: ((Instance) -> string)?): ({ { script: Instance, findings: { Finding } } }, number)
	local read = readSource or function(item: Instance): string
		return (item :: any).Source
	end
	local results, count = {}, 0
	for _, item in root:GetDescendants() do
		-- some services can't be read, that is fine
		local ok, isScript = pcall(item.IsA, item, "LuaSourceContainer")
		if ok and isScript and item.Name ~= "Check2027" then
			local readable, source = pcall(read, item)
			if readable and type(source) == "string" then
				count += 1
				local findings = Check2027.scanSource(source, isClientScript(item))
				if #findings > 0 then
					table.insert(results, { script = item, findings = findings })
				end
			end
		end
	end
	return results, count
end

function Check2027.run(root: Instance?)
	local results, count = Check2027.scan(root or game)
	if count == 0 then
		warn("[Check2027] No scripts could be read. Run this from the Command Bar, in Edit mode.")
		return
	end
	local total = 0
	for _, rule in ORDER do
		local printed = false
		for _, result in results do
			for _, finding in result.findings do
				if finding.rule == rule then
					if not printed then
						printed = true
						local info = Check2027.Rules[rule]
						warn(`[Check2027] {info.date}: {info.title}`)
					end
					total += 1
					print(`   {result.script:GetFullName()}:{finding.line}  {finding.text}`)
					print(`      -> {finding.advice}`)
				end
			end
		end
	end
	print(`[Check2027] {count} scripts read, {total} lines to look at.`)
	-- scripts can't read this setting, so it stays a reminder
	print("[Check2027] Also select StarterPlayer and set AvatarJointUpgrade to Enabled in Properties, then play your game.")
end

return Check2027
