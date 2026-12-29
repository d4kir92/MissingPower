local _, MissingPower = ...
local mpset = nil
local DEFAULT_WIDTH = 660
local DEFAULT_HEIGHT = 500
local ADDED = "2026-12-28"
local ADDED_COLORS = "2026-12-29"
function MissingPower:ToggleSettings()
	if mpset == nil then return end
	mpset:Toggle()
end

local function GetCollapsed(key)
	if key == nil then return nil end
	if type(MIPOPC) ~= "table" then return nil end
	if type(MIPOPC["COLLAPSED"]) ~= "table" then return nil end
	return MIPOPC["COLLAPSED"][key]
end

local function SetCollapsed(key, collapsed)
	if key == nil then return end
	if type(MIPOPC) ~= "table" then return end
	if type(MIPOPC["COLLAPSED"]) ~= "table" then MIPOPC["COLLAPSED"] = {} end
	if collapsed then
		MIPOPC["COLLAPSED"][key] = true
	else
		MIPOPC["COLLAPSED"][key] = nil
	end
end

local function AddCategory(key, level, navIcon, navSection)
	mpset:AddCategory({
		["label"] = "LID_" .. key,
		["key"] = key,
		["search"] = key,
		["level"] = level,
		["navIcon"] = navIcon,
		["navSection"] = navSection
	})
end

local function AddCheckbox(key, default, func)
	return mpset:AddCheckbox({
		["label"] = "LID_" .. key,
		["search"] = key,
		["value"] = MissingPower:GetConfig(key, default),
		["func"] = function(value)
			MissingPower:SV(MIPOPC, key, value)
			if func then func() end
			mpset:UpdateDependencies()
		end
	})
end

local function AddSlider(key, default, min, max, step, decimals, func)
	mpset:AddSlider({
		["label"] = "LID_" .. key,
		["search"] = key,
		["value"] = MissingPower:GetConfig(key, default),
		["min"] = min,
		["max"] = max,
		["step"] = step,
		["decimals"] = decimals,
		["func"] = function(value)
			MissingPower:SV(MIPOPC, key, value)
			if func then func() end
		end
	})
end

local function AddDropdown(key, default, choices, func)
	mpset:AddDropdown({
		["label"] = "LID_" .. key,
		["search"] = key,
		["value"] = MissingPower:GetConfig(key, default),
		["choices"] = choices,
		["func"] = function(value)
			MissingPower:SV(MIPOPC, key, value)
			if func then func() end
		end
	})
end

local function AnchorChoices()
	local choices = {}
	local anchors = MissingPower:GetAnchorTab()
	for id = 0, 8 do
		if anchors[id] then
			tinsert(choices, {
				["value"] = id,
				["label"] = "LID_" .. anchors[id]
			})
		end
	end
	return choices
end

local function AddColorPicker(key, default, func, added)
	if MIPOPC[key .. "_R"] == nil then MissingPower:SetColor(key, default.R, default.G, default.B, default.A) end
	local r, g, b, a = MissingPower:GetColor(key, "AddColorPicker")
	return mpset:AddColorPicker({
		["label"] = "LID_" .. key,
		["search"] = key,
		["added"] = added,
		["value"] = {
			["r"] = r,
			["g"] = g,
			["b"] = b,
			["a"] = a
		},
		["func"] = function(newR, newG, newB, newA)
			MissingPower:SetColor(key, newR, newG, newB, newA)
			if func then func() end
		end
	})
end

function MissingPower:InitSetting()
	MIPOPC = MIPOPC or {}
	MissingPower:SetVersion()
	MissingPower:SetAppendTab(MIPOPC)
	MissingPower:InitLanguage({
		["getDB"] = function()
			MIPOPC = MIPOPC or {}
			return MIPOPC
		end
	})
	MissingPower:InitAddonDesign({
		["getDB"] = function()
			MIPOPC = MIPOPC or {}
			return MIPOPC
		end,
		["default"] = "modern"
	})
	local title = format("|T%s:16:16:0:0|t Missing|rPower|r v%s", MissingPower:GetAddonIcon(), MissingPower:GetVersion())
	mpset = MissingPower:CreateUIWindow({
		["name"] = "MissingPowerSettings",
		["pTab"] = {"CENTER"},
		["navigation"] = "pages",
		["navWidth"] = 192,
		["design"] = MissingPower:GetDesign(),
		["width"] = math.max(MissingPower:GetConfig("WINDOWWIDTH", DEFAULT_WIDTH), 580),
		["height"] = MissingPower:GetConfig("WINDOWHEIGHT", DEFAULT_HEIGHT),
		["minWidth"] = 580,
		["minHeight"] = 300,
		["onResize"] = function(width, height)
			MissingPower:SV(MIPOPC, "WINDOWWIDTH", width)
			MissingPower:SV(MIPOPC, "WINDOWHEIGHT", height)
		end,
		["getCollapsed"] = function(key) return GetCollapsed(key) end,
		["setCollapsed"] = function(key, collapsed) SetCollapsed(key, collapsed) end,
		["title"] = title
	})

	MIPOPC["WHATSNEW"] = MIPOPC["WHATSNEW"] or {}
	MissingPower.WhatsNew = MissingPower:CreateUIWhatsNew({
		["name"] = "MissingPowerWhatsNew",
		["title"] = title,
		["db"] = MIPOPC["WHATSNEW"],
		["since"] = ADDED,
		["getSettings"] = function() return mpset end
	})

	mpset:SuspendLayout()
	mpset:AddSearch()
	mpset:AddDiscordFooter("https://discord.gg/ZyES2uX8Tp")
	AddCategory("POWERCOST", 1, "Interface\\Icons\\INV_Potion_76", "LID_NAV_FEATURES")
	AddCheckbox("showamountcounter", true, function() MissingPower:UpdateUi("showamountcounter") end)
	AddCheckbox("hideoverlap", true, function() MissingPower:UpdateUi("hideoverlap") end)
	AddSlider("displayiflowerthanx", 10, 0, 99, 1, 0, function() MissingPower:UpdateUi("lowerthenx") end)
	AddSlider("poweralpha", 0.7, 0.0, 1.0, 0.02, 2, function() MissingPower:UpdateUi("poweralpha") end)
	AddCategory("TEXT", 1, "Interface\\Icons\\INV_Scroll_03", "LID_NAV_DISPLAY")
	AddSlider("fontsize", 12, 6, 16, 1, 0, function() MissingPower:UpdateUi("fontsize") end)
	AddSlider("decimals", 1, 0.0, 2.0, 1, 0, function() MissingPower:UpdateUi("decimals") end)
	MissingPower:SV(MIPOPC, "fontanchor", tonumber(MissingPower:GetConfig("fontanchor", 0)) or 0)
	AddDropdown("fontanchor", 0, AnchorChoices(), function() MissingPower:UpdateUi("fontanchor") end)
	AddSlider("textoffsetx", 1, -100, 100, 1, 0, function() MissingPower:UpdateUi("x") end)
	AddSlider("textoffsety", 1, -100, 100, 1, 0, function() MissingPower:UpdateUi("y") end)
	AddCategory("COLORS", 1, "Interface\\Icons\\INV_Misc_Gem_Variety_01", "LID_NAV_APPEARANCE")
	local customColorCB = AddCheckbox("customcolor", false, function() MissingPower:UpdateUi("customcolor") end)
	local cmpColor = AddColorPicker("CMPCol", {
		["R"] = 1,
		["G"] = 1,
		["B"] = 1,
		["A"] = 1
	}, function() MissingPower:UpdateUi("CMPCol") end)
	mpset:AddRequirement(cmpColor, customColorCB)
	mpset:AddDependency(cmpColor, function() return MissingPower:GetConfig("customcolor", false) == true end)

	AddCategory("POWERTYPECOLORS", 2)
	local powerDefs = MissingPower:GetPowerColorDefs()
	local powerPickers = {}
	for i = 1, #powerDefs do
		local def = powerDefs[i]
		if MIPOPC[def.key .. "_R"] == nil then
			MissingPower:SetColor(def.key, def.r, def.g, def.b, def.a)
		end

		local pr, pg, pb, pa = MissingPower:GetColor(def.key, def.key)
		local picker = mpset:AddColorPicker({
			["label"] = def.label,
			["search"] = def.key,
			["added"] = ADDED_COLORS,
			["value"] = {
				["r"] = pr,
				["g"] = pg,
				["b"] = pb,
				["a"] = pa
			},
			["func"] = function(newR, newG, newB, newA)
				MissingPower:SetColor(def.key, newR, newG, newB, newA)
				MissingPower:UpdateUi(def.key)
			end
		})
		mpset:AddDependency(picker, function() return MissingPower:GetConfig("customcolor", false) ~= true end)
		powerPickers[i] = {
			def = def,
			picker = picker
		}
	end

	local resetRow = mpset:AddActionRow({
		["search"] = "RESETCOLORS",
		["added"] = ADDED_COLORS,
		["buttons"] = {
			{
				["label"] = "LID_RESETCOLORS",
				["func"] = function()
					for i = 1, #powerPickers do
						local entry = powerPickers[i]
						local def = entry.def
						MissingPower:SetColor(def.key, def.r, def.g, def.b, def.a)
						entry.picker:SetValue(def.r, def.g, def.b, def.a)
					end

					MissingPower:UpdateUi("RESETCOLORS")
				end
			}
		}
	})
	mpset:AddDependency(resetRow, function() return MissingPower:GetConfig("customcolor", false) ~= true end)

	if MissingPower:GetWoWBuild() == "CLASSIC" or MissingPower:GetWoWBuild() == "TBC" then
		AddCategory("REGENERATION", 1, "Interface\\Icons\\Spell_Nature_ManaRegenTotem", "LID_NAV_BARS")
		AddCategory("FIVESECONDRULE", 2)
		local tickBarCB = AddCheckbox("showtickbar", true, function() MissingPower:UpdateUi("showtickbar") end)
		local tickBarBg = AddCheckbox("showtickbarbg", true)
		local tickColor = AddColorPicker("TickbarColor", {
			["R"] = 1,
			["G"] = 1,
			["B"] = 1,
			["A"] = 1
		})
		local tickBorderColor = AddColorPicker("TickbarBorderColor", {
			["R"] = 0,
			["G"] = 0,
			["B"] = 0,
			["A"] = 1
		})
		for _, dep in ipairs({tickBarBg, tickColor, tickBorderColor}) do
			mpset:AddRequirement(dep, tickBarCB)
			mpset:AddDependency(dep, function() return MissingPower:GetConfig("showtickbar", true) == true end)
		end

		AddCategory("ENERGYTICKS", 2)
		local energyCB = AddCheckbox("showenergyticks", true)
		local energyBg = AddCheckbox("showenergyticksbg", true)
		local energyColor = AddColorPicker("EnergyTickbarColor", {
			["R"] = 1,
			["G"] = 1,
			["B"] = 1,
			["A"] = 1
		})
		local energyBorderColor = AddColorPicker("EnergyTickbarBorderColor", {
			["R"] = 0,
			["G"] = 0,
			["B"] = 0,
			["A"] = 1
		})
		for _, dep in ipairs({energyBg, energyColor, energyBorderColor}) do
			mpset:AddRequirement(dep, energyCB)
			mpset:AddDependency(dep, function() return MissingPower:GetConfig("showenergyticks", true) == true end)
		end

		AddCategory("HEALTHREGEN", 2)
		AddCheckbox("showhealthreg", false, function() MissingPower:UpdateUi("showhealthreg") end)
		AddCategory("SWINGTIMERS", 1, "Interface\\Icons\\Ability_MeleeDamage", "LID_NAV_COMBAT")
		AddCheckbox("showswingtimer", false)
	end

	AddCategory("GENERAL", 1, "Interface\\Icons\\Trade_Engineering", "LID_NAV_ADDON")
	mpset:AddAddonGeneralSettings({
		["getDB"] = function()
			MIPOPC = MIPOPC or {}
			return MIPOPC
		end,
		["designAdded"] = ADDED,
		["mmBtnName"] = "MissingPower",
		["mmBtnKey"] = "MMBTN",
		["compAdded"] = ADDED,
		["whatsNew"] = MissingPower.WhatsNew,
		["whatsNewAdded"] = ADDED
	})
	mpset:UpdateDependencies()
	mpset:ResumeLayout()
	MissingPower:CreateMinimapButton({
		["name"] = "MissingPower",
		["icon"] = MissingPower:GetAddonIcon(),
		["dbtab"] = MIPOPC,
		["vTT"] = {{format("|T%s:16:16:0:0|t Missing|rPower|r", MissingPower:GetAddonIcon()),"v" .. MissingPower:GetVersion()}, {MissingPower:Trans("LID_LEFTCLICK"), MissingPower:Trans("LID_OPENSETTINGS")}, {MissingPower:Trans("LID_RIGHTCLICK"), MissingPower:Trans("LID_OPENSETTINGS")}, {MissingPower:Trans("LID_SHIFTRIGHTCLICK"), MissingPower:Trans("LID_HIDEMINIMAPBUTTON")}},
		["funcL"] = function() MissingPower:ToggleSettings() end,
		["funcR"] = function() MissingPower:ToggleSettings() end,
		["funcSR"] = function()
			MissingPower:SV(MIPOPC, "MMBTN", false)
			MissingPower:MSG("Minimap Button is now hidden.")
			MissingPower:HideMMBtn("MissingPower")
		end,
		["dbkey"] = "MMBTN",
		["addoncompEnabled"] = MIPOPC["ADDONCOMPARTMENT"] ~= false
	})

	MissingPower:AddSlash("mp", MissingPower.ToggleSettings)
	MissingPower:AddSlash("MissingPower", MissingPower.ToggleSettings)
	MissingPower:After(2, function()
		if not InCombatLockdown() and MissingPower.WhatsNew then MissingPower.WhatsNew:ShowIfNew() end
	end, "MPWhatsNew")
end
