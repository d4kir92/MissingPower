local _, MissingPower = ...
MissingPower:SetAddonOutput()

local POWER_COLOR_DEFS = {
	{ type = 0, key = "PWRCOL_MANA", label = "LID_POWER_MANA", r = 0.45, g = 0.78, b = 1.0, a = 1, minBuild = 0 },
	{ type = 1, key = "PWRCOL_RAGE", label = "LID_POWER_RAGE", r = 1.0, g = 0.38, b = 0.38, a = 1, minBuild = 0 },
	{ type = 2, key = "PWRCOL_FOCUS", label = "LID_POWER_FOCUS", r = 1.0, g = 0.62, b = 0.32, a = 1, minBuild = 0 },
	{ type = 3, key = "PWRCOL_ENERGY", label = "LID_POWER_ENERGY", r = 1.0, g = 1.0, b = 0.3, a = 1, minBuild = 0 },
	{ type = 4, key = "PWRCOL_COMBOPOINTS", label = "LID_POWER_COMBOPOINTS", r = 1.0, g = 0.96, b = 0.41, a = 1, minBuild = 0 },
	{ type = 6, key = "PWRCOL_RUNICPOWER", label = "LID_POWER_RUNICPOWER", r = 0.3, g = 0.85, b = 1.0, a = 1, minBuild = 30000 },
	{ type = 7, key = "PWRCOL_SOULSHARDS", label = "LID_POWER_SOULSHARDS", r = 0.75, g = 0.5, b = 1.0, a = 1, minBuild = 50000 },
	{ type = 9, key = "PWRCOL_HOLYPOWER", label = "LID_POWER_HOLYPOWER", r = 1.0, g = 0.92, b = 0.45, a = 1, minBuild = 50000 },
	{ type = 12, key = "PWRCOL_CHI", label = "LID_POWER_CHI", r = 0.45, g = 1.0, b = 0.78, a = 1, minBuild = 50000 },
	{ type = 8, key = "PWRCOL_LUNARPOWER", label = "LID_POWER_LUNARPOWER", r = 0.45, g = 0.72, b = 1.0, a = 1, minBuild = 100000 },
	{ type = 11, key = "PWRCOL_MAELSTROM", label = "LID_POWER_MAELSTROM", r = 0.35, g = 0.75, b = 1.0, a = 1, minBuild = 100000 },
	{ type = 13, key = "PWRCOL_INSANITY", label = "LID_POWER_INSANITY", r = 0.72, g = 0.45, b = 1.0, a = 1, minBuild = 100000 },
	{ type = 16, key = "PWRCOL_ARCANECHARGES", label = "LID_POWER_ARCANECHARGES", r = 0.45, g = 0.82, b = 1.0, a = 1, minBuild = 100000 },
	{ type = 17, key = "PWRCOL_FURY", label = "LID_POWER_FURY", r = 0.88, g = 0.45, b = 1.0, a = 1, minBuild = 100000 },
	{ type = 19, key = "PWRCOL_ESSENCE", label = "LID_POWER_ESSENCE", r = 0.4, g = 0.88, b = 0.9, a = 1, minBuild = 100000 },
}

local POWER_COLOR_BY_TYPE = {}
for i = 1, #POWER_COLOR_DEFS do
	local def = POWER_COLOR_DEFS[i]
	POWER_COLOR_BY_TYPE[def.type] = def
end

function MissingPower:GetPowerColorDefs()
	local buildNr = MissingPower.GetWoWBuildNr and MissingPower:GetWoWBuildNr() or 0
	local list = {}
	for i = 1, #POWER_COLOR_DEFS do
		local def = POWER_COLOR_DEFS[i]
		if buildNr == 0 or buildNr >= def.minBuild then
			list[#list + 1] = def
		end
	end

	return list
end

function MissingPower:GetPowerColorDefault(typ)
	local def = POWER_COLOR_BY_TYPE[typ]
	if def then
		return def.r, def.g, def.b, def.a
	end

	return nil
end

function MissingPower:GetConfig(str, val)
	MIPOPC = MIPOPC or {}
	if MIPOPC[str] == nil then
		MIPOPC[str] = val
	end

	return MIPOPC[str]
end

local configCache = {}
local configCacheValid = false

function MissingPower:InvalidateConfigCache()
	configCacheValid = false
end

function MissingPower:GetConfigCache()
	if configCacheValid then return configCache end

	local fontsize = tonumber(MissingPower:GetConfig("fontsize", 12))
	if type(fontsize) ~= "number" then
		MissingPower:SV(MIPOPC, "fontsize", 12)
		fontsize = 12
	end

	if fontsize < 6 then
		MissingPower:SV(MIPOPC, "fontsize", 6)
		fontsize = 6
	end

	configCache.fontsize = fontsize
	configCache.showamountcounter = MissingPower:GetConfig("showamountcounter", true)
	configCache.decimals = MissingPower:GetConfig("decimals", 1)
	configCache.displayiflowerthanx = tonumber(MissingPower:GetConfig("displayiflowerthanx", 10))
	configCache.anchor = MissingPower:GetAnchor(MissingPower:GetConfig("fontanchor", 0))
	configCache.offsetX = MissingPower:GetConfig("textoffsetx", 0)
	configCache.offsetY = MissingPower:GetConfig("textoffsety", 0)
	configCache.poweralpha = MissingPower:GetConfig("poweralpha", 0.7)
	configCache.hideoverlap = MissingPower:GetConfig("hideoverlap", true)
	configCache.customcolor = MissingPower:GetConfig("customcolor", false)
	local cr, cg, cb, ca = MissingPower:GetColor("CMPCol", "CMPCol")
	configCache.CMPColR = cr
	configCache.CMPColG = cg
	configCache.CMPColB = cb
	configCache.CMPColA = ca
	local powerColors = configCache.powerColors or {}
	for k in next, powerColors do
		powerColors[k] = nil
	end

	MIPOPC = MIPOPC or {}
	for i = 1, #POWER_COLOR_DEFS do
		local def = POWER_COLOR_DEFS[i]
		local r, g, b, a = def.r, def.g, def.b, def.a
		if MIPOPC[def.key .. "_R"] ~= nil then
			r, g, b, a = MissingPower:GetColor(def.key, def.key)
		end

		powerColors[def.type] = {
			r = r,
			g = g,
			b = b,
			a = a or 1
		}
	end

	configCache.powerColors = powerColors
	configCacheValid = true

	return configCache
end
