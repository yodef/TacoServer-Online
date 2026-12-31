-- TacoServer Visual Bank UI (Extended Opcode 224) + !bank command
-- Works alongside existing !balance / !deposit / !withdraw / !transfer talkactions.

local OPCODE_BANK = 224

local function jsonEscape(str)
	str = tostring(str or "")
	return str:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n")
end

local function formatComma(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	while true do
		local k
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function sendBankState(player, statusMsg, isError)
	local bank = player:getBankBalance() or 0
	local cash = player:getMoney() or 0
	local payload = string.format(
		'{"action":"state","bank":%d,"cash":%d,"msg":"%s","err":%s}',
		bank, cash, jsonEscape(statusMsg or ""), isError and "true" or "false"
	)
	player:sendExtendedOpcode(OPCODE_BANK, payload)
end

local function handleDeposit(player, rawAmount)
	local cash = player:getMoney() or 0
	local amount = (rawAmount == "all") and cash or math.floor(tonumber(rawAmount) or 0)
	if amount <= 0 then
		sendBankState(player, "Enter a valid amount to deposit.", true)
		return
	end
	if amount > cash then
		sendBankState(player, "You don't have that much gold on hand.", true)
		return
	end
	if player:removeMoney(amount) then
		player:setBankBalance(player:getBankBalance() + amount)
		sendBankState(player, string.format("Deposited %s gp.", formatComma(amount)), false)
	else
		sendBankState(player, "Could not complete deposit.", true)
	end
end

local function handleWithdraw(player, rawAmount)
	local bank = player:getBankBalance() or 0
	local amount = (rawAmount == "all") and bank or math.floor(tonumber(rawAmount) or 0)
	if amount <= 0 then
		sendBankState(player, "Enter a valid amount to withdraw.", true)
		return
	end
	if amount > bank then
		sendBankState(player, "You don't have that much gold in your bank.", true)
		return
	end
	if amount > 1000000000 then
		sendBankState(player, "Maximum single withdraw is 1,000,000,000 gp.", true)
		return
	end
	player:setBankBalance(bank - amount)
	player:addMoney(amount)
	sendBankState(player, string.format("Withdrew %s gp.", formatComma(amount)), false)
end

local function handleTransfer(player, targetName, rawAmount)
	targetName = tostring(targetName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local amount = math.floor(tonumber(rawAmount) or 0)
	if targetName == "" then
		sendBankState(player, "Enter a recipient player name.", true)
		return
	end
	if targetName:lower() == player:getName():lower() then
		sendBankState(player, "You cannot transfer gold to yourself.", true)
		return
	end
	if amount <= 0 then
		sendBankState(player, "Enter a valid amount to transfer.", true)
		return
	end
	local bank = player:getBankBalance() or 0
	if amount > bank then
		sendBankState(player, "You don't have that much gold in your bank.", true)
		return
	end

	local target = Player(targetName)
	if target then
		player:setBankBalance(bank - amount)
		target:setBankBalance(target:getBankBalance() + amount)
		target:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			string.format("You received %s gp from %s via bank transfer.", formatComma(amount), player:getName()))
		sendBankState(player, string.format("Transferred %s gp to %s.", formatComma(amount), target:getName()), false)
		return
	end

	-- Offline transfer via DB
	local res = db.storeQuery("SELECT `id`, `name` FROM `players` WHERE LOWER(`name`) = LOWER(" .. db.escapeString(targetName) .. ") LIMIT 1")
	if not res then
		sendBankState(player, "Player '" .. targetName .. "' does not exist.", true)
		return
	end
	local targetId = result.getNumber(res, "id")
	local realName = result.getString(res, "name") or targetName
	result.free(res)

	player:setBankBalance(bank - amount)
	db.query(string.format("UPDATE `players` SET `balance` = `balance` + %d WHERE `id` = %d", amount, targetId))
	sendBankState(player, string.format("Transferred %s gp to %s.", formatComma(amount), realName), false)
end

local bankOpcode = CreatureEvent("TacoBankOpcode")
function bankOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_BANK or not player or not buffer then
		return
	end
	if buffer == "open" or buffer == "refresh" then
		sendBankState(player, "", false)
		return
	end
	local parts = {}
	for p in string.gmatch(buffer, "[^|]+") do
		table.insert(parts, p)
	end
	local act = parts[1]
	if act == "deposit" then
		handleDeposit(player, parts[2] or "0")
	elseif act == "withdraw" then
		handleWithdraw(player, parts[2] or "0")
	elseif act == "transfer" then
		handleTransfer(player, parts[2] or "", parts[3] or "0")
	end
end
bankOpcode:type("extendedopcode")
bankOpcode:register()

local bankLogin = CreatureEvent("TacoBankLogin")
function bankLogin.onLogin(player)
	player:registerEvent("TacoBankOpcode")
	return true
end
bankLogin:register()

local bankCmd = TalkAction("!bank")
function bankCmd.onSay(player, words, param)
	sendBankState(player, "", false)
	return true
end
bankCmd:groupType("normal")
bankCmd:register()
