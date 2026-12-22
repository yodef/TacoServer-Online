-- TacoServer Boosted Hunting Zones (Shared across Classic & Rebirth)
-- Every 2 hours, rotates 2 active hunting zones (1 Mid-Level + 1 High/Endgame)
-- granting +25% EXP and +25% chance for an extra Loot roll on monsters in those zones.

BoostedZones = BoostedZones or {}

BoostedZones.Config = {
	rotationSeconds = 2 * 60 * 60, -- 2 hours
	expBonusPercent = 25,          -- +25% EXP
	extraLootChance = 25,          -- +25% chance for an extra loot roll
}

BoostedZones.MidZones = {
	{
		name = "Edron Old Fortress (Heroes)",
		monsters = { "hero", "vicious squire", "renegade knight", "vile grandmaster", "bonebeast" },
	},
	{
		name = "Werehyenas (Darashia)",
		monsters = { "werehyaena", "werehyaena shaman" },
	},
	{
		name = "Werelions (Darashia)",
		monsters = { "werelion", "werelioness", "white lion" },
	},
	{
		name = "Feyrist & Weakened Frazzlemaws",
		monsters = { "weakened frazzlemaw", "enfeebled silencer", "boogy", "dark faun", "faun", "nymph", "pixie", "pooka", "swan maiden", "twisted pooka" },
	},
	{
		name = "Deeper Banuta",
		monsters = { "medusa", "serpent spawn", "hydra", "eternal guardian", "souleater", "lizard chosen" },
	},
	{
		name = "Grimvale & Werecreatures",
		monsters = { "werewolf", "wereboar", "werebadger", "werebear", "werefox" },
	},
	{
		name = "Asura Palace & Mirror",
		monsters = { "dawnfire asura", "midnight asura", "frost flower asura", "hellspawn", "true dawnfire asura", "true midnight asura", "true frost flower asura" },
	},
	{
		name = "Oramond West & Catacombs",
		monsters = { "quara predator scout", "quara pincher scout", "quara hydromancer scout", "rot elemental", "devourer", "glooth blob", "dark torturer", "grim reaper", "destroyer", "hellhound", "juggernaut", "demon" },
	},
	{
		name = "Lower Roshamuul",
		monsters = { "frazzlemaw", "guzzlemaw", "silencer", "choking fear", "retching horror", "sight of surrender", "terrorsleep", "feversleep" },
	},
	{
		name = "Summer & Winter Courts",
		monsters = { "crazed winter vanguard", "crazed winter rearguard", "soul-broken harbinger", "arachnophobica", "thanatursus", "crazed summer vanguard", "crazed summer rearguard", "insane siren", "lacewing moth", "hibernal moth" },
	},
}

BoostedZones.HighZones = {
	{
		name = "Roshamuul Prison",
		monsters = { "demon outcast", "dark torturer", "hellhound", "juggernaut", "betrayed wraith", "blightwalker", "lost soul", "plaguesmith" },
	},
	{
		name = "Falcon Bastion",
		monsters = { "falcon knight", "falcon paladin" },
	},
	{
		name = "Cobra Bastion",
		monsters = { "cobra assassin", "cobra scout", "cobra vizier" },
	},
	{
		name = "Issavi & Goannas",
		monsters = { "adult goanna", "young goanna", "lamassu", "sphinx", "ogre rowdy", "ogre ruffian", "ogre sage", "feral sphinx", "manticore", "crypt warden", "burning gladiator", "black sphinx acolyte", "priestess of the wild sun" },
	},
	{
		name = "Secret Library",
		monsters = { "burning book", "rage squid", "guardian of tales", "ink blob", "biting book", "cursed book", "animated feather", "energetic book", "brain squid", "knowledge elemental", "icecold book", "squid warden", "flying book" },
	},
	{
		name = "Ingol",
		monsters = { "carnivostrich", "crape man", "harpy", "liodile", "rhindeer" },
	},
	{
		name = "Gnomprona (Primal Menace)",
		monsters = { "emerald tortoise", "gore horn", "headpecker", "hulking prehemoth", "mantosaurus", "mercurial menace", "nighthunter", "noxious ripptor", "sabretooth", "shrieking cry-stal", "sulphider", "sulphur spouter", "undertaker" },
	},
	{
		name = "Soul War",
		monsters = { "bony sea devil", "brachiodemon", "branchy crawler", "capricious phantom", "cloak of terror", "courageous leech", "distorted phantom", "druid's apparition", "hazardous phantom", "infernal demon", "infernal phantom", "knight's apparition", "many faces", "mean lost soul", "mould phantom", "paladin's apparition", "rotten golem", "sorcerer's apparition", "turbulent elemental", "vibrant phantom" },
	},
	{
		name = "Rotten Blood",
		monsters = { "bloated man-maggot", "converter", "darklight construct", "darklight emitter", "darklight matter", "darklight source", "darklight striker", "mycobiontic beetle", "oozing carcass", "oozing corpus", "rotten man-maggot", "sopping carcass", "sopping corpus", "walking pillar", "wandering pillar" },
	},
	{
		name = "Nimmersatt's Breeding Ground",
		monsters = { "mega dragon", "wardragon", "dragolisk" },
	},
}

BoostedZones.activeMid = BoostedZones.activeMid or nil
BoostedZones.activeHigh = BoostedZones.activeHigh or nil
BoostedZones.activeMonsterMap = BoostedZones.activeMonsterMap or {}
BoostedZones.nextRotationAt = BoostedZones.nextRotationAt or 0

local function pickDifferent(pool, current)
	if #pool == 0 then
		return nil
	end
	if #pool == 1 then
		return pool[1]
	end
	local candidates = {}
	for _, z in ipairs(pool) do
		if not current or z.name ~= current.name then
			table.insert(candidates, z)
		end
	end
	return candidates[math.random(#candidates)]
end

local function rebuildMonsterMap()
	local map = {}
	for _, zone in ipairs({ BoostedZones.activeMid, BoostedZones.activeHigh }) do
		if zone and zone.monsters then
			for _, mName in ipairs(zone.monsters) do
				map[mName:lower()] = zone.name
			end
		end
	end
	BoostedZones.activeMonsterMap = map
end

function BoostedZones.isMonsterBoosted(monsterName)
	if not monsterName or monsterName == "" then
		return false
	end
	return BoostedZones.activeMonsterMap[monsterName:lower()] ~= nil
end

function BoostedZones.getRemainingText()
	local rem = math.max(0, (BoostedZones.nextRotationAt or 0) - os.time())
	local hours = math.floor(rem / 3600)
	local mins = math.floor((rem % 3600) / 60)
	if hours > 0 then
		return string.format("%dh %dm", hours, mins)
	end
	return string.format("%dm", math.max(1, mins))
end

function BoostedZones.rotate(shouldBroadcast)
	BoostedZones.activeMid = pickDifferent(BoostedZones.MidZones, BoostedZones.activeMid)
	BoostedZones.activeHigh = pickDifferent(BoostedZones.HighZones, BoostedZones.activeHigh)
	BoostedZones.nextRotationAt = os.time() + BoostedZones.Config.rotationSeconds
	rebuildMonsterMap()

	if shouldBroadcast and BoostedZones.activeMid and BoostedZones.activeHigh then
		local cfg = BoostedZones.Config
		Game.broadcastMessage(
			string.format(
				"[Boosted Zones] Active for the next 2 hours (+%d%% EXP & +%d%% Extra Loot): [Mid] %s | [Endgame] %s. Use !zone for details!",
				cfg.expBonusPercent,
				cfg.extraLootChance,
				BoostedZones.activeMid.name,
				BoostedZones.activeHigh.name
			),
			MESSAGE_EVENT_ADVANCE
		)
	end
end

-- Initialize on script load
if not BoostedZones.activeMid or not BoostedZones.activeHigh then
	BoostedZones.rotate(false)
end

-- =============================================================================
-- 1. GLOBAL EVENT: ROTATE EVERY 2 HOURS
-- =============================================================================
local rotateEvent = GlobalEvent("BoostedZonesRotation")

function rotateEvent.onThink(interval)
	if os.time() >= (BoostedZones.nextRotationAt or 0) then
		BoostedZones.rotate(true)
	end
	return true
end

rotateEvent:interval(60 * 1000) -- Check every minute so timer stays exact
rotateEvent:register()

-- =============================================================================
-- 2. LOGIN MESSAGE SHOWING CURRENT BOOSTED ZONES
-- =============================================================================
local zoneLogin = CreatureEvent("BoostedZonesLogin")
zoneLogin:type("login")

function zoneLogin.onLogin(player)
	if BoostedZones.activeMid and BoostedZones.activeHigh then
		local cfg = BoostedZones.Config
		player:sendTextMessage(
			MESSAGE_LOOK,
			string.format(
				"[Boosted Zones] (+%d%% EXP & +%d%% Loot | %s left): %s & %s. Type !zone for details.",
				cfg.expBonusPercent,
				cfg.extraLootChance,
				BoostedZones.getRemainingText(),
				BoostedZones.activeMid.name,
				BoostedZones.activeHigh.name
			)
		)
	end
	return true
end

zoneLogin:register()

-- =============================================================================
-- 3. EXTRA LOOT ROLL CALLBACK (+25% CHANCE IN BOOSTED ZONES)
-- =============================================================================
local lootCallback = EventCallback("MonsterOnDropLootBoostedZone")

function lootCallback.monsterOnDropLoot(monster, corpse)
	if not monster or not corpse then
		return
	end

	local player = Player(corpse:getCorpseOwner())
	if not player or not player:canReceiveLoot() then
		return
	end

	if not BoostedZones.isMonsterBoosted(monster:getName()) then
		return
	end

	if math.random(100) > BoostedZones.Config.extraLootChance then
		return
	end

	local mType = monster:getType()
	if not mType then
		return
	end

	local lootTable = mType:generateLootRoll({ factor = 1.0, gut = false }, {}, player)
	if lootTable and next(lootTable) then
		corpse:addLoot(lootTable)
		local existingSuffix = corpse:getAttribute(ITEM_ATTRIBUTE_LOOTMESSAGE_SUFFIX) or ""
		local msgSuffix = (string.len(existingSuffix) > 0 and ", " or "") .. "boosted zone bonus loot"
		corpse:setAttribute(ITEM_ATTRIBUTE_LOOTMESSAGE_SUFFIX, existingSuffix .. msgSuffix)
	end
end

lootCallback:register()

-- =============================================================================
-- 4. PLAYER COMMAND: !zone / !boostedzone
-- =============================================================================
local zoneTalk = TalkAction("!zone", "/zone", "!boostedzone")

function zoneTalk.onSay(player, words, param)
	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "zones", true)
		return true
	end
	if not BoostedZones.activeMid or not BoostedZones.activeHigh then
		BoostedZones.rotate(false)
	end

	local cfg = BoostedZones.Config
	local function formatMonsters(list)
		local out = {}
		for _, m in ipairs(list) do
			table.insert(out, (m:gsub("(%a)([%w_']*)", function(a, b) return a:upper() .. b end)))
		end
		return table.concat(out, ", ")
	end

	local msg = string.format(
		"=== BOOSTED HUNTING ZONES ===\n\n" ..
		"Active Bonuses: +%d%% EXP & +%d%% Extra Loot Roll\n" ..
		"Time Remaining: %s\n\n" ..
		"[1] Mid-Level Zone: %s\n" ..
		"Creatures: %s\n\n" ..
		"[2] High/Endgame Zone: %s\n" ..
		"Creatures: %s",
		cfg.expBonusPercent,
		cfg.extraLootChance,
		BoostedZones.getRemainingText(),
		BoostedZones.activeMid.name,
		formatMonsters(BoostedZones.activeMid.monsters),
		BoostedZones.activeHigh.name,
		formatMonsters(BoostedZones.activeHigh.monsters)
	)

	player:showTextDialog(2815, msg)
	return true
end

zoneTalk:separator(" ")
zoneTalk:groupType("normal")
zoneTalk:register()

-- =============================================================================
-- 5. GOD COMMAND: !rotatezone (Manual Rotation)
-- =============================================================================
local rotateTalk = TalkAction("!rotatezone", "/rotatezone")

function rotateTalk.onSay(player, words, param)
	BoostedZones.rotate(true)
	return true
end

rotateTalk:separator(" ")
rotateTalk:groupType("god")
rotateTalk:register()
