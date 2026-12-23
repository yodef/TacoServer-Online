-- TacoServer Hybrid OTClient Redemption Backend for !task (ExtendedOpcode 210)
-- Sends structured JSON task data to OTClient Redemption while keeping ModalWindow
-- intact for official Tibia 15.25 clients.

dofile(CORE_DIRECTORY .. "/scripts/lib/task_lib.lua")

TaskSystem = TaskSystem or {}
TaskSystem.OTC_OPCODE = 210
TaskSystem.otcPlayers = TaskSystem.otcPlayers or {}

-- Lightweight, dependency-free JSON encoder
local function jsonEscape(str)
	str = tostring(str or "")
	str = str:gsub("\\", "\\\\")
	str = str:gsub('"', '\\"')
	str = str:gsub("\n", "\\n")
	str = str:gsub("\r", "\\r")
	str = str:gsub("\t", "\\t")
	return '"' .. str .. '"'
end

local function jsonEncode(val)
	local t = type(val)
	if t == "nil" then
		return "null"
	elseif t == "boolean" then
		return val and "true" or "false"
	elseif t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return "0"
		end
		return tostring(val)
	elseif t == "string" then
		return jsonEscape(val)
	elseif t == "table" then
		-- Detect array vs object
		local isArray = true
		local maxIdx = 0
		for k, _ in pairs(val) do
			if type(k) ~= "number" or k <= 0 or math.floor(k) ~= k then
				isArray = false
				break
			end
			if k > maxIdx then
				maxIdx = k
			end
		end
		if isArray and maxIdx > 0 then
			local parts = {}
			for i = 1, maxIdx do
				parts[i] = jsonEncode(val[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		elseif isArray and next(val) == nil then
			return "[]"
		else
			local parts = {}
			for k, v in pairs(val) do
				table.insert(parts, jsonEscape(tostring(k)) .. ":" .. jsonEncode(v))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return "null"
end

local function isActualOtClient(player)
	if not player or not player:isPlayer() then
		return false
	end
	local client = player:getClient()
	local osId = client and tonumber(client.os) or 0
	return osId >= (CLIENTOS_OTCLIENT_LINUX or 10)
end

local function sendExtendedOpcode(player, opcode, payload)
	if not isActualOtClient(player) then
		return
	end
	local msg = NetworkMessage()
	msg:addByte(0x32)
	msg:addByte(opcode)
	msg:addString(payload)
	msg:sendToPlayer(player)
end

local function formatMonsters(creatures, fallback)
	if not creatures or #creatures == 0 then
		return fallback or ""
	end
	local out = {}
	for _, name in ipairs(creatures) do
		local formatted = name:gsub("(%a)([%w_']*)", function(a, b) return a:upper() .. b:lower() end)
		table.insert(out, formatted)
	end
	return table.concat(out, ", ")
end

local function isInBattle(player)
	return player ~= nil and player:hasCondition(CONDITION_INFIGHT)
end

function TaskSystem.isOtcPlayer(player)
	return isActualOtClient(player) and TaskSystem.otcPlayers[player:getGuid()] == true
end

function TaskSystem.sendOtcState(player, openWindow, statusMessage, statusType)
	if not player then
		return
	end

	-- Auto-migrate legacy Bounty Points if present
	local oldBp = tonumber(player:getStorageValue(65420)) or 0
	if oldBp > 0 then
		player:setStorageValue(65420, 0)
		player:addTaskHuntingPoints(oldBp)
	end

	local lvl = player:getLevel()
	local activeRaw = player:getActiveTasks()
	local activeList = {}
	for _, a in ipairs(activeRaw) do
		table.insert(activeList, {
			slotId = a.slotId,
			taskId = a.taskId,
			name = a.task.name,
			current = a.count or a.current or 0,
			required = a.task.count,
			completed = (a.completed or a.isCompleted) and true or false,
			points = a.task.rewards and a.task.rewards.points or 0,
			monsters = formatMonsters(a.task.creatures, a.task.name),
		})
	end

	local categories = {}
	for catId, cat in ipairs(TaskSystem.Categories or {}) do
		table.insert(categories, {
			id = catId,
			name = cat.name,
			minLevel = cat.minLevel or 1,
			unlocked = lvl >= (cat.minLevel or 1),
		})
	end

	local tasks = {}
	for tid, t in pairs(TaskSystem.Tasks or {}) do
		table.insert(tasks, {
			id = tid,
			categoryId = t.categoryId or 1,
			name = t.name,
			level = t.level or 1,
			count = t.count or 100,
			points = t.rewards and t.rewards.points or 0,
			active = player:isTaskActive(tid),
			locked = lvl < (t.level or 1),
			monsters = formatMonsters(t.creatures, t.name),
		})
	end
	table.sort(tasks, function(a, b)
		if a.categoryId ~= b.categoryId then return a.categoryId < b.categoryId end
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end)

	local payload = {
		action = "state",
		openWindow = openWindow == true,
		inBattle = isInBattle(player),
		inPz = not isInBattle(player),
		htp = player:getTaskHuntingPoints(),
		completedTotal = math.max(0, player:getStorageValue(TaskSystem.Storages.ranking)),
		maxActive = TaskSystem.Config.maxActiveTasks or 3,
		playerLevel = lvl,
		ringEquipped = player.hasBountyRingEquipped and player:hasBountyRingEquipped() or false,
		amuletEquipped = player.hasBountyAmuletEquipped and player:hasBountyAmuletEquipped() or false,
		message = statusMessage or "",
		messageType = statusType or "info",
		categories = categories,
		active = activeList,
		tasks = tasks,
	}

	sendExtendedOpcode(player, TaskSystem.OTC_OPCODE, jsonEncode(payload))
end

local pendingProgressPush = {}

function TaskSystem.pushOtcKillProgress(player)
	if not TaskSystem.isOtcPlayer(player) then
		return
	end
	local pid = player:getId()
	if pendingProgressPush[pid] then
		return
	end
	pendingProgressPush[pid] = true
	addEvent(function(playerId)
		pendingProgressPush[playerId] = nil
		local p = Player(playerId)
		if not p or not TaskSystem.isOtcPlayer(p) then
			return
		end
		local active = {}
		for slotId, slot in ipairs(TaskSystem.Storages.slots) do
			local taskId = p:getStorageValue(slot.task)
			if taskId and taskId > 0 and TaskSystem.Tasks[taskId] then
				local task = TaskSystem.Tasks[taskId]
				local cur = math.max(0, p:getStorageValue(slot.count))
				local monsters = {}
				if task.creatures then
					for _, c in ipairs(task.creatures) do
						table.insert(monsters, c)
					end
				end
				table.insert(active, {
					slot = slotId,
					taskId = taskId,
					name = task.name,
					current = cur,
					required = task.count,
					reward = task.rewards and task.rewards.points or 0,
					completed = cur >= task.count,
					monsters = monsters,
				})
			end
		end
		sendExtendedOpcode(p, TaskSystem.OTC_OPCODE, jsonEncode({
			action = "progress",
			active = active,
		}))
	end, 350, pid)
end

-- =============================================================================
-- EXTENDED OPCODE HANDLER (OPCODE 210)
-- =============================================================================
local otcOpcodeEvent = CreatureEvent("TacoTaskExtendedOpcode")
otcOpcodeEvent:type("extendedopcode")

function otcOpcodeEvent.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= TaskSystem.OTC_OPCODE then
		return true
	end

	buffer = tostring(buffer or "")
	local parts = {}
	for part in buffer:gmatch("[^|]+") do
		table.insert(parts, part)
	end
	local cmd = (parts[1] or ""):lower()
	local arg1 = tonumber(parts[2])

	-- Mark this player as running TacoClient (OTClient Redemption)
	TaskSystem.otcPlayers[player:getGuid()] = true
	player:registerEvent("CustomTaskKill")

	if cmd == "hello" then
		TaskSystem.sendOtcState(player, false, "", "info")
	elseif cmd == "open" or cmd == "refresh" then
		TaskSystem.sendOtcState(player, cmd == "open", "", "info")
	elseif cmd == "accept" and arg1 then
		if isInBattle(player) then
			TaskSystem.sendOtcState(player, true, "You cannot accept a task while in battle. Wait until the battle sign disappears.", "error")
			return true
		end
		local ok, reasonOrSlot, taskObj = player:startTask(arg1)
		if ok then
			player:registerEvent("CustomTaskKill")
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			local msg = string.format("Accepted task: %s (%d kills for +%d HTP)!", taskObj.name, taskObj.count, taskObj.rewards.points or 0)
			player:sendTextMessage(MESSAGE_LOOK, "[Tasks] " .. msg)
			TaskSystem.sendOtcState(player, true, msg, "success")
		else
			TaskSystem.sendOtcState(player, true, tostring(reasonOrSlot or "Cannot start task."), "error")
		end
	elseif cmd == "claim" and arg1 then
		if isInBattle(player) then
			TaskSystem.sendOtcState(player, true, "You cannot claim rewards while in battle. Wait until the battle sign disappears.", "error")
			return true
		end
		local ok, taskOrErr = player:claimTask(arg1)
		if ok then
			local pts = taskOrErr.rewards and taskOrErr.rewards.points or 0
			player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
			local msg = string.format("Completed %s! Received +%d HTP!", taskOrErr.name, pts)
			player:sendTextMessage(MESSAGE_LOOK, "[Tasks] " .. msg)
			TaskSystem.sendOtcState(player, true, msg, "success")
		else
			TaskSystem.sendOtcState(player, true, tostring(taskOrErr or "Cannot claim task."), "error")
		end
	elseif cmd == "cancel" and arg1 then
		if isInBattle(player) then
			TaskSystem.sendOtcState(player, true, "You cannot cancel a task while in battle. Wait until the battle sign disappears.", "error")
			return true
		end
		local ok, taskOrErr = player:cancelTask(arg1)
		if ok then
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			local msg = string.format("Canceled task: %s.", taskOrErr.name)
			player:sendTextMessage(MESSAGE_LOOK, "[Tasks] " .. msg)
			TaskSystem.sendOtcState(player, true, msg, "info")
		else
			TaskSystem.sendOtcState(player, true, tostring(taskOrErr or "Cannot cancel task."), "error")
		end
	end

	return true
end

otcOpcodeEvent:register()

-- Register extendedopcode event on login & clean up on logout
local otcLogin = CreatureEvent("TacoTaskOtcLogin")
otcLogin:type("login")

function otcLogin.onLogin(player)
	TaskSystem.otcPlayers[player:getGuid()] = nil
	if isActualOtClient(player) then
		player:registerEvent("TacoTaskExtendedOpcode")
	end
	return true
end

otcLogin:register()

local otcLogout = CreatureEvent("TacoTaskOtcLogout")
otcLogout:type("logout")

function otcLogout.onLogout(player)
	if player then
		TaskSystem.otcPlayers[player:getGuid()] = nil
	end
	return true
end

otcLogout:register()
