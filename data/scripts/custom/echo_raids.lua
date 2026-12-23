-- TacoServer Echo Raids System (Shared across Classic & Rebirth)
-- Randomly spawns an Echo Raid rift on eligible monster kills (3% chance).
-- Stepping into the rift triggers one of 3 waves of the same creature:
--   40% Swarm:      15 normal creatures
--   40% Influenced:  8 Influenced creatures (random stack 1..10)
--   20% Fiendish:    5 Fiendish creatures, 1 Black-Skulled Leader (+15 Charm Points on kill)

EchoRaids = EchoRaids or {}

EchoRaids.Config = {
	spawnChance = 1,                 -- 1% chance per eligible kill
	playerCooldownSeconds = 60,      -- Cooldown per player between rift spawns
	riftItemId = 27658,              -- energy portal (tall vertical glowing portal, renders above corpses)
	riftActionId = 54789,            -- Valid uint16_t (< 65535) unused Action ID
	riftLifetimeSeconds = 60,        -- Rift expires if not stepped on within 60s
	spawnDelaySeconds = 3,           -- Countdown delay before creatures spawn
	waveDespawnSeconds = 300,        -- Auto-clean abandoned Echo Raid monsters after 5 min
	-- Wave weights (total = 100)
	weights = {
		swarm = 40,
		influenced = 40,
		fiendish = 20,
	},
	-- Wave sizes & settings
	swarmCount = 15,
	influencedCount = 8,
	influencedMinStack = 1,
	influencedMaxStack = 10,         -- Canary supports Influenced stacks 1..14 (15 = Fiendish)
	fiendishCount = 5,
	fiendishLeaderCharmPoints = 15,
	sliverItemId = 37109,
	partyShareDistance = 30,
}

EchoRaids.activeRifts = EchoRaids.activeRifts or {}
EchoRaids.spawnedMonsters = EchoRaids.spawnedMonsters or {}
EchoRaids.fiendishLeaders = EchoRaids.fiendishLeaders or {}
EchoRaids.playerCooldowns = EchoRaids.playerCooldowns or {}

local function posKey(pos)
	return string.format("%d:%d:%d", pos.x, pos.y, pos.z)
end

local function sendOrangeTextAt(pos, text)
	local spectators = Game.getSpectators(pos, false, true, 9, 9, 7, 7)
	if not spectators then
		return
	end
	for _, spectator in ipairs(spectators) do
		spectator:say(text, TALKTYPE_MONSTER_SAY, false, spectator, pos)
	end
end

local function sendYellowSparkleEffect(pos)
	pos:sendMagicEffect(CONST_ME_SPARKLING)
	pos:sendMagicEffect(CONST_ME_HOLYAREA)
	pos:sendMagicEffect(CONST_ME_YELLOW_ENERGY_SPARK)
end

local function isWalkableNonPzTile(pos)
	local tile = Tile(pos)
	if not tile then
		return false
	end
	if tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_HOUSE) or tile:hasFlag(TILESTATE_NOLOGOUT) then
		return false
	end
	if not tile:getGround() then
		return false
	end
	if tile:hasProperty(CONST_PROP_IMMOVABLEBLOCKSOLID) or tile:hasProperty(CONST_PROP_BLOCKPATH) then
		return false
	end
	if tile:getTopCreature() then
		return false
	end
	return true
end

local function findSpawnPositions(centerPos, count, maxRadius)
	local positions = {}
	local used = {}
	local candidates = {}

	for radius = 1, maxRadius do
		for dx = -radius, radius do
			for dy = -radius, radius do
				if math.abs(dx) == radius or math.abs(dy) == radius then
					local p = Position(centerPos.x + dx, centerPos.y + dy, centerPos.z)
					local k = posKey(p)
					if not used[k] and isWalkableNonPzTile(p) then
						used[k] = true
						table.insert(candidates, p)
					end
				end
			end
		end
	end

	-- Shuffle candidates for organic spread around the player
	for i = #candidates, 2, -1 do
		local j = math.random(i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end

	for i = 1, math.min(count, #candidates) do
		table.insert(positions, candidates[i])
	end

	while #positions < count do
		if #candidates > 0 then
			table.insert(positions, candidates[math.random(#candidates)])
		else
			table.insert(positions, centerPos)
		end
	end

	return positions
end

local function removeRiftAt(key, expired)
	local rift = EchoRaids.activeRifts[key]
	if not rift then
		return
	end
	EchoRaids.activeRifts[key] = nil

	local tile = Tile(rift.pos)
	if tile then
		local item = tile:getItemById(EchoRaids.Config.riftItemId)
		if item and item:getActionId() == EchoRaids.Config.riftActionId then
			item:remove()
		end
		if expired then
			rift.pos:sendMagicEffect(CONST_ME_POFF)
		end
	end
end

local function createEchoRift(pos, monsterName, forcedWaveType)
	local key = posKey(pos)
	if EchoRaids.activeRifts[key] then
		return false, "An Echo Raid rift already exists on that tile."
	end

	local riftItem = Game.createItem(EchoRaids.Config.riftItemId, 1, pos)
	if not riftItem then
		return false, "Could not create the Echo Raid rift at that position."
	end

	riftItem:setActionId(EchoRaids.Config.riftActionId)
	local riftPos = Position(pos.x, pos.y, pos.z)
	local token = os.time() .. ":" .. math.random(100000, 999999)
	EchoRaids.activeRifts[key] = {
		token = token,
		monsterName = monsterName,
		pos = riftPos,
		forcedWaveType = forcedWaveType,
	}

	-- Play yellow sparkling animation ONCE on spawn, and show floating orange text twice (now + 3.5s)
	sendYellowSparkleEffect(riftPos)
	sendOrangeTextAt(riftPos, string.format("ECHO RAID: %s!", monsterName))

	addEvent(function(k, tok)
		local r = EchoRaids.activeRifts[k]
		if r and r.token == tok then
			sendOrangeTextAt(r.pos, string.format("ECHO RAID: %s!", r.monsterName))
		end
	end, 3500, key, token)

	-- Auto-expire after 60s if nobody steps into it
	addEvent(function(k, tok)
		local r = EchoRaids.activeRifts[k]
		if r and r.token == tok then
			removeRiftAt(k, true)
		end
	end, EchoRaids.Config.riftLifetimeSeconds * 1000, key, token)

	return true
end

local function scheduleDespawn(monsterId)
	addEvent(function(mid)
		EchoRaids.spawnedMonsters[mid] = nil
		EchoRaids.fiendishLeaders[mid] = nil
		local m = Monster(mid)
		if m and not m:isRemoved() then
			m:getPosition():sendMagicEffect(CONST_ME_POFF)
			m:remove()
		end
	end, EchoRaids.Config.waveDespawnSeconds * 1000, monsterId)
end

local function rollWaveType()
	local w = EchoRaids.Config.weights
	local total = w.swarm + w.influenced + w.fiendish
	local roll = math.random(1, total)
	if roll <= w.swarm then
		return "swarm"
	elseif roll <= (w.swarm + w.influenced) then
		return "influenced"
	else
		return "fiendish"
	end
end

local function spawnEchoWave(player, centerPos, monsterName, forcedWaveType)
	local cfg = EchoRaids.Config
	local waveType = forcedWaveType or rollWaveType()
	local count = cfg.swarmCount
	if waveType == "influenced" then
		count = cfg.influencedCount
	elseif waveType == "fiendish" then
		count = cfg.fiendishCount
	end

	local positions = findSpawnPositions(centerPos, count, 6)
	local spawned = 0
	local leaderSpawned = false

	for i = 1, count do
		local spawnPos = positions[i] or centerPos
		local monster = Game.createMonster(monsterName, spawnPos, true, true)
		if monster then
			spawned = spawned + 1
			local mid = monster:getId()
			EchoRaids.spawnedMonsters[mid] = true
			monster:registerEvent("EchoRaidMonsterCleanup")
			scheduleDespawn(mid)

			if waveType == "influenced" then
				local stack = math.random(cfg.influencedMinStack, cfg.influencedMaxStack)
				monster:setForgeStack(stack)
				monster:registerEvent("ForgeSystemMonster")
				monster:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			elseif waveType == "fiendish" then
				monster:setForgeStack(15)
				monster:registerEvent("ForgeSystemMonster")
				monster:registerEvent("EchoRaidFiendishDeath")
				if not leaderSpawned then
					leaderSpawned = true
					EchoRaids.fiendishLeaders[mid] = true
					monster:setSkull(SKULL_BLACK)
					monster:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
					monster:getPosition():sendMagicEffect(CONST_ME_PURPLEENERGY)
					addEvent(function(leaderId)
						local m = Monster(leaderId)
						if m and not m:isRemoved() and EchoRaids.fiendishLeaders[leaderId] then
							m:setSkull(SKULL_BLACK)
						end
					end, 250, mid)
				else
					monster:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
				end
			else
				monster:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
			end
		end
	end

	if spawned == 0 then
		sendOrangeTextAt(centerPos, "The Echo Raid rift collapsed!")
		return
	end

	sendYellowSparkleEffect(centerPos)

	if waveType == "swarm" then
		sendOrangeTextAt(centerPos, string.format("ECHO RAID SWARM! %dx %s!", spawned, monsterName))
	elseif waveType == "influenced" then
		sendOrangeTextAt(centerPos, string.format("ECHO RAID INFLUENCED! %dx %s (Tier %d-%d)!", spawned, monsterName, cfg.influencedMinStack, cfg.influencedMaxStack))
	else
		sendOrangeTextAt(centerPos, string.format("ECHO RAID FIENDISH! %dx %s - Kill the Black-Skull Leader (+%d Charm Pts)!", spawned, monsterName, cfg.fiendishLeaderCharmPoints))
	end
end

-- =============================================================================
-- 1. STEP-IN EVENT ON THE ECHO RAID RIFT
-- =============================================================================
local riftStepIn = MoveEvent()
riftStepIn:type("stepin")

function riftStepIn.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	local itemPos = item and item:getPosition() or position
	local key = posKey(itemPos)
	local rift = EchoRaids.activeRifts[key]
	if not rift then
		key = posKey(position)
		rift = EchoRaids.activeRifts[key]
	end
	if not rift then
		if item then
			item:remove()
		end
		return true
	end

	local monsterName = rift.monsterName
	local forcedWaveType = rift.forcedWaveType
	local riftPos = Position(rift.pos.x, rift.pos.y, rift.pos.z)
	local playerId = player:getId()
	local delaySec = math.max(1, EchoRaids.Config.spawnDelaySeconds or 3)

	EchoRaids.activeRifts[key] = nil
	if item then
		item:remove()
	end

	-- 3-second countdown so players can reposition before the wave spawns
	sendOrangeTextAt(riftPos, string.format("ECHO RAID (%s) in %d...", monsterName, delaySec))
	riftPos:sendMagicEffect(CONST_ME_YELLOW_ENERGY_SPARK)

	for elapsed = 1, delaySec - 1 do
		local remaining = delaySec - elapsed
		addEvent(function(p, rem)
			sendOrangeTextAt(p, string.format("%d...", rem))
			p:sendMagicEffect(CONST_ME_HOLYAREA)
		end, elapsed * 1000, riftPos, remaining)
	end

	addEvent(function(pid, p, mName, fWave)
		spawnEchoWave(Player(pid), p, mName, fWave)
	end, delaySec * 1000, playerId, riftPos, monsterName, forcedWaveType)

	return true
end

riftStepIn:aid(EchoRaids.Config.riftActionId)
riftStepIn:register()

-- =============================================================================
-- 2. CLEANUP EVENT FOR ALL ECHO RAID MONSTERS
-- =============================================================================
local cleanupDeath = CreatureEvent("EchoRaidMonsterCleanup")
cleanupDeath:type("death")

function cleanupDeath.onDeath(creature, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
	if creature then
		EchoRaids.spawnedMonsters[creature:getId()] = nil
	end
	return true
end

cleanupDeath:register()

-- =============================================================================
-- 3. FIENDISH DEATH EVENT (SLIVERS + LEADER +15 CHARM POINTS)
-- =============================================================================
local fiendishDeath = CreatureEvent("EchoRaidFiendishDeath")
fiendishDeath:type("death")

function fiendishDeath.onDeath(creature, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
	if not creature then
		return true
	end

	local mid = creature:getId()
	local isLeader = EchoRaids.fiendishLeaders[mid] == true
	EchoRaids.fiendishLeaders[mid] = nil

	-- Drop Slivers into the corpse (matching Canary native Fiendish sliver drop)
	if corpse and corpse:isContainer() then
		local minSlivers = (configManager and configKeys and configKeys.FORGE_MIN_SLIVERS and configManager.getNumber(configKeys.FORGE_MIN_SLIVERS)) or 3
		local maxSlivers = (configManager and configKeys and configKeys.FORGE_MAX_SLIVERS and configManager.getNumber(configKeys.FORGE_MAX_SLIVERS)) or 7
		if minSlivers <= 0 then minSlivers = 3 end
		if maxSlivers < minSlivers then maxSlivers = minSlivers end
		local sliverCount = math.random(minSlivers, maxSlivers)
		corpse:addItem(EchoRaids.Config.sliverItemId, sliverCount)
	end

	if not isLeader then
		return true
	end

	local killerPlayer = nil
	if killer then
		if killer:isPlayer() then
			killerPlayer = killer
		elseif killer:getMaster() and killer:getMaster():isPlayer() then
			killerPlayer = killer:getMaster()
		end
	end
	if not killerPlayer and mostDamageKiller then
		if mostDamageKiller:isPlayer() then
			killerPlayer = mostDamageKiller
		elseif mostDamageKiller:getMaster() and mostDamageKiller:getMaster():isPlayer() then
			killerPlayer = mostDamageKiller:getMaster()
		end
	end

	if not killerPlayer then
		return true
	end

	local recipients = {}
	local seen = {}
	local deathPos = creature:getPosition()
	local party = killerPlayer:getParty()

	if party and party:isSharedExperienceActive() then
		local leader = party:getLeader()
		if leader and not seen[leader:getGuid()] then
			local lpos = leader:getPosition()
			if lpos.z == deathPos.z and lpos:getDistance(deathPos) <= EchoRaids.Config.partyShareDistance then
				table.insert(recipients, leader)
				seen[leader:getGuid()] = true
			end
		end
		local members = party:getMembers()
		if members then
			for _, member in pairs(members) do
				if member and not seen[member:getGuid()] then
					local mpos = member:getPosition()
					if mpos.z == deathPos.z and mpos:getDistance(deathPos) <= EchoRaids.Config.partyShareDistance then
						table.insert(recipients, member)
						seen[member:getGuid()] = true
					end
				end
			end
		end
	end

	if not seen[killerPlayer:getGuid()] then
		table.insert(recipients, killerPlayer)
	end

	local pts = EchoRaids.Config.fiendishLeaderCharmPoints
	local mName = creature:getName()
	for _, p in ipairs(recipients) do
		p:addCharmPoints(pts)
		p:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
		p:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			string.format("[Echo Raid] You defeated the Fiendish Leader (%s) and received +%d Charm Points!", mName, pts)
		)
	end

	return true
end

fiendishDeath:register()

-- =============================================================================
-- 4. KILL EVENT TO SPAWN ECHO RAID RIFTS (3% CHANCE)
-- =============================================================================
local echoKill = CreatureEvent("EchoRaidKill")
echoKill:type("kill")

function echoKill.onKill(player, target, lastHit)
	if not player or not target or not target:isMonster() then
		return true
	end

	if target:getMaster() ~= nil then
		return true
	end

	if EchoRaids.spawnedMonsters[target:getId()] then
		return true
	end

	local mType = target:getType()
	if not mType or mType:isRewardBoss() or not mType:isForgeCreature() or mType:raceId() <= 0 then
		return true
	end

	local pos = target:getPosition()
	local tile = Tile(pos)
	if not tile or tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_HOUSE) or tile:hasFlag(TILESTATE_NOLOGOUT) then
		return true
	end

	local now = os.time()
	local guid = player:getGuid()
	local cdUntil = EchoRaids.playerCooldowns[guid] or 0
	if now < cdUntil then
		return true
	end

	if math.random(100) > EchoRaids.Config.spawnChance then
		return true
	end

	local monsterName = target:getName()
	local spawnPos = Position(pos.x, pos.y, pos.z)
	EchoRaids.playerCooldowns[guid] = now + EchoRaids.Config.playerCooldownSeconds
	addEvent(function(p, mName)
		createEchoRift(p, mName, nil)
	end, 50, spawnPos, monsterName)
	return true
end

echoKill:register()

-- =============================================================================
-- 5. GOD COMMAND: !echoraid <Monster>[, swarm|influenced|fiendish]
-- =============================================================================
local echoRaidCmd = TalkAction("!echoraid", "/echoraid")

function echoRaidCmd.onSay(player, words, param)
	param = (param or ""):gsub("^%s*(.-)%s*$", "%1")
	if param == "" then
		player:sendCancelMessage("Usage: !echoraid <Monster Name> [, swarm | influenced | fiendish]")
		return true
	end

	local monsterInput = param
	local forcedWave = nil
	local commaPos = param:find(",")
	if commaPos then
		monsterInput = param:sub(1, commaPos - 1):gsub("^%s*(.-)%s*$", "%1")
		local modeInput = param:sub(commaPos + 1):gsub("^%s*(.-)%s*$", "%1"):lower()
		if modeInput == "swarm" or modeInput == "influenced" or modeInput == "fiendish" then
			forcedWave = modeInput
		elseif modeInput ~= "" then
			player:sendCancelMessage("Invalid mode. Use: swarm, influenced, or fiendish.")
			return true
		end
	end

	local mType = MonsterType(monsterInput)
	if not mType then
		player:sendCancelMessage(string.format("Monster '%s' not found.", monsterInput))
		return true
	end

	local targetPos = player:getPosition()
	local frontPos = Position(targetPos.x, targetPos.y, targetPos.z)
	frontPos:getNextPosition(player:getDirection(), 1)

	local tile = Tile(frontPos)
	local spawnPos = (tile and tile:getGround() and not tile:hasProperty(CONST_PROP_IMMOVABLEBLOCKSOLID)) and frontPos or targetPos
	local spawnTile = Tile(spawnPos)
	if spawnTile and spawnTile:hasFlag(TILESTATE_PROTECTIONZONE) then
		player:sendCancelMessage("Step outside Protection Zone first so Echo Raid monsters can spawn.")
		return true
	end

	local ok, err = createEchoRift(spawnPos, mType:getName(), forcedWave)
	if not ok then
		player:sendCancelMessage(err or "Failed to create Echo Raid rift.")
		return true
	end

	local modeLabel = forcedWave and (" [" .. forcedWave .. "]") or " [random 40/40/20]"
	player:sendTextMessage(MESSAGE_STATUS, string.format("[Echo Raid] Spawned rift for %s%s.", mType:getName(), modeLabel))
	return true
end

echoRaidCmd:separator(" ")
echoRaidCmd:groupType("god")
echoRaidCmd:register()

-- =============================================================================
-- 6. AUTO-REGISTER ON LOGIN (AND FOR ONLINE PLAYERS ON RELOAD)
-- =============================================================================
local echoLogin = CreatureEvent("EchoRaidLogin")
echoLogin:type("login")

function echoLogin.onLogin(player)
	player:registerEvent("EchoRaidKill")
	return true
end

echoLogin:register()

if Game and Game.getPlayers then
	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		onlinePlayer:registerEvent("EchoRaidKill")
	end
end
