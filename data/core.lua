DATA_DIRECTORY = configManager.getString(configKeys.DATA_DIRECTORY)
CORE_DIRECTORY = configManager.getString(configKeys.CORE_DIRECTORY)

dofile(CORE_DIRECTORY .. "/global.lua")
dofile(CORE_DIRECTORY .. "/libs/libs.lua")
dofile(CORE_DIRECTORY .. "/stages.lua")

-- Sync runtime worldType on SIGHUP config reload
if Game and Game.setWorldType and configManager and configKeys and configKeys.WORLD_TYPE then
	local wt = tostring(configManager.getString(configKeys.WORLD_TYPE) or ""):lower()
	if wt == "no-pvp" and WORLD_TYPE_NO_PVP then
		Game.setWorldType(WORLD_TYPE_NO_PVP)
	elseif (wt == "pvp" or wt == "retro-pvp" or wt == "expert-pvp") and WORLD_TYPE_PVP then
		Game.setWorldType(WORLD_TYPE_PVP)
	elseif wt == "pvp-enforced" and WORLD_TYPE_PVP_ENFORCED then
		Game.setWorldType(WORLD_TYPE_PVP_ENFORCED)
	end
end

local triggerFile = "/tmp/trigger_reload_scripts"
local f = io.open(triggerFile, "r")
if f then
	f:close()
	os.remove(triggerFile)
	if Game and Game.reload and RELOAD_TYPE_SCRIPTS then
		if logger and logger.info then
			logger.info("[HOTRELOAD] Triggering Game.reload(RELOAD_TYPE_SCRIPTS)...")
		end
		Game.reload(RELOAD_TYPE_SCRIPTS)
	end
end

local modTrigger = "/tmp/trigger_reload_modules"
local mf = io.open(modTrigger, "r")
if mf then
	mf:close()
	os.remove(modTrigger)
	rawset(_G, "Taskboard", nil)
	if Game and Game.reload and RELOAD_TYPE_MODULES then
		if logger and logger.info then
			logger.info("[HOTRELOAD] Triggering Game.reload(RELOAD_TYPE_MODULES)...")
		end
		Game.reload(RELOAD_TYPE_MODULES)
	end
end
