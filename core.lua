local _, MissingPower = ...
MissingPower.DEBUG = false
local SECRET_COUNTER_CAP = 20
local WHITE_TEX = "Interface\\Buttons\\WHITE8X8"
local MIPOActionBars = {"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton", "MultiBarBottomLeftActionButton", "MultiBarBottomRightActionButton", "MultiBarRightActionButton", "MultiBarLeftActionButton", "StanceButton", "AB", "DominosActionButton", "BT4", "ElvUI_Bar1Button", "ElvUI_Bar2Button", "ElvUI_Bar3Button", "ElvUI_Bar4Button", "ElvUI_Bar5Button", "ElvUI_Bar6Button", "ElvUI_StanceBar", "ActionBar1", "ActionBar2", "ActionBar3", "ActionBar4", "ActionBar5", "ActionBar6", "ActionBar7", "ActionBar8", "ActionBar9", "ActionBar10", "MAActionBar1", "MAActionBar2", "MAActionBar3", "MAActionBar4", "MAActionBar5", "MAActionBar6", "MAActionBar7", "MAActionBar8", "MAActionBar9", "MAActionBar10", "MAIStance", "MultiBar1", "MultiBar2", "MultiBar3", "MultiBar4", "MultiBar5", "MultiBar6", "MultiBar7", "MultiBar8", "MultiBar9", "MultiBar10", "DragonflightUIMultiactionBar1Button", "DragonflightUIMultiactionBar2Button", "DragonflightUIMultiactionBar3Button", "DragonflightUIMultiactionBar4Button", "DragonflightUIMultiactionBar5Button", "DragonflightUIMultiactionBar6Button", "DragonflightUIMultiactionBar7Button", "DragonflightUIMultiactionBar8Button"}
local setup = true
local ready = false
local loaded = false
local ActionButtons = {}
local MIPOActionButtons = {}
local buttonMeta = {}
local hookedBtns = {}
local spellCostCache = {}
local knownMaxPower = {}
local valueCurveCache = {}
local alphaCurveCache = {}
local color = {}
color.r = 0.45
color.g = 0.78
color.b = 1.0
color.a = 1
local _ActionButton_GetPagedID = getglobal("ActionButton_GetPagedID")
local _ActionButton_CalculateAction = getglobal("ActionButton_CalculateAction")

local function CanAccess(value)
	return MissingPower:CanAccessValue(value)
end

local function CanAccess2(a, b)
	return MissingPower:CanAccessValues(a, b)
end

local function GetSafeNumber(value)
	if CanAccess(value) and type(value) == "number" then
		return value
	end

	return nil
end

local function IsFrameAccessible(frame)
	if not CanAccess(frame) or type(frame) ~= "table" then return false end
	if frame.IsForbidden then
		local ok, forbidden = pcall(frame.IsForbidden, frame)
		if not ok or not CanAccess(forbidden) or forbidden then return false end
	end

	return true
end

local function GetSafeFrameSize(frame)
	if not IsFrameAccessible(frame) then return nil, nil end
	local okW, w = pcall(frame.GetWidth, frame)
	local okH, h = pcall(frame.GetHeight, frame)
	w = okW and GetSafeNumber(w) or nil
	h = okH and GetSafeNumber(h) or nil
	if w and w > 0 and h and h > 0 then
		return w, h
	end

	return nil, nil
end

local function GetSafeFrameStrata(frame)
	if not IsFrameAccessible(frame) or not frame.GetFrameStrata then return nil end
	local ok, strata = pcall(frame.GetFrameStrata, frame)
	if ok and CanAccess(strata) and type(strata) == "string" then
		return strata
	end

	return nil
end

local function GetSafeFrameLevel(frame)
	if not IsFrameAccessible(frame) or not frame.GetFrameLevel then return nil end
	local ok, level = pcall(frame.GetFrameLevel, frame)
	if ok then
		return GetSafeNumber(level)
	end

	return nil
end

local function GetPersistentCostCache()
	if type(MIPOPC) ~= "table" then return nil end
	if type(MIPOPC["COSTCACHE"]) ~= "table" then
		MIPOPC["COSTCACHE"] = {}
	end

	return MIPOPC["COSTCACHE"]
end

local function GetPersistentMaxPowerCache()
	if type(MIPOPC) ~= "table" then return nil end
	if type(MIPOPC["MAXPOWERCACHE"]) ~= "table" then
		MIPOPC["MAXPOWERCACHE"] = {}
	end

	return MIPOPC["MAXPOWERCACHE"]
end

local function GetKnownMaxPower(typ)
	local ptyp = GetSafeNumber(typ)
	if not ptyp then return nil end
	if UnitPowerMax then
		local ok, rawMax = pcall(UnitPowerMax, "player", ptyp)
		local plainMax = ok and GetSafeNumber(rawMax) or nil
		if plainMax and plainMax > 0 then
			knownMaxPower[ptyp] = plainMax
			local persist = GetPersistentMaxPowerCache()
			if persist and persist[ptyp] ~= plainMax then
				persist[ptyp] = plainMax
			end

			return plainMax
		end
	end

	local cached = knownMaxPower[ptyp]
	if type(cached) == "number" and cached > 0 then
		return cached
	end

	local persist = GetPersistentMaxPowerCache()
	if persist then
		local saved = GetSafeNumber(persist[ptyp])
		if saved and saved > 0 then
			knownMaxPower[ptyp] = saved

			return saved
		end
	end

	return nil
end

local function HasCurveApi()
	return UnitPowerPercent ~= nil and C_CurveUtil ~= nil and C_CurveUtil.CreateCurve ~= nil and Enum ~= nil and Enum.LuaCurveType ~= nil and Enum.LuaCurveType.Linear ~= nil and Enum.LuaCurveType.Step ~= nil
end

local function GetSecretValueCurve(maxCasts)
	local key = string.format("%.6f", maxCasts)
	local curve = valueCurveCache[key]
	if curve == nil then
		curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Linear)
		curve:AddPoint(0, 0)
		curve:AddPoint(1, maxCasts)
		valueCurveCache[key] = curve
	end

	return curve
end

local function GetSecretAlphaCurve(maxPower, cost, decimals, displayLimit)
	local limit = tonumber(displayLimit) or 0
	local key = maxPower .. ":" .. cost .. ":" .. decimals .. ":" .. limit
	local curve = alphaCurveCache[key]
	if curve == nil then
		local minCasts = decimals >= 2 and 0.005 or 0.05
		local minFrac = (minCasts * cost) / maxPower
		local maxFrac = nil
		if limit > 0 then
			maxFrac = (limit * cost) / maxPower
		end

		curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, 0)
		if minFrac < 1 and (maxFrac == nil or maxFrac > minFrac) then
			curve:AddPoint(minFrac, 1)
			if maxFrac ~= nil and maxFrac < 1 then
				curve:AddPoint(maxFrac, 0)
			end
		end

		alphaCurveCache[key] = curve
	end

	return curve
end

local function ApplyTextStyle(fs, fontsize)
	if fs._mpFont ~= fontsize then
		fs._mpFont = fontsize
		fs:SetFont(STANDARD_TEXT_FONT, fontsize, "OUTLINE")
		if fs.SetShadowColor then
			fs:SetShadowColor(0, 0, 0, 1)
		end

		if fs.SetShadowOffset then
			fs:SetShadowOffset(1, -1)
		end
	end
end

local function CopyCostList(list)
	if not CanAccess(list) or type(list) ~= "table" then return nil end
	local copy = {}
	for i = 1, #list do
		local entry = list[i]
		if CanAccess(entry) and type(entry) == "table" then
			local c = GetSafeNumber(entry.cost)
			local t = GetSafeNumber(entry.type)
			if c and c > 0 and t then
				copy[#copy + 1] = {
					cost = c,
					type = t
				}
			end
		end
	end

	if #copy > 0 then
		return copy
	end

	return nil
end

local function CostsEqual(a, b)
	if a == nil or b == nil then return a == b end
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i].cost ~= b[i].cost or a[i].type ~= b[i].type then return false end
	end

	return true
end

local function ReadPlainSpellCosts(spellId)
	local sid = GetSafeNumber(spellId)
	if not sid then return nil, false end
	local ok, rawCosts = pcall(MissingPower.GetSpellPowerCost, MissingPower, sid)
	local unreadable = not ok or not CanAccess(rawCosts)
	local plain = nil
	if not unreadable and type(rawCosts) == "table" then
		local list = {}
		for i = 1, #rawCosts do
			local c = rawCosts[i]
			if not CanAccess(c) or type(c) ~= "table" then
				unreadable = true
				break
			end

			if not CanAccess2(c.cost, c.type) then
				unreadable = true
				break
			end

			if type(c.cost) == "number" and c.cost > 0 and type(c.type) == "number" then
				list[#list + 1] = {
					cost = c.cost,
					type = c.type
				}
			end
		end

		if not unreadable and #list > 0 then
			plain = list
		end
	elseif not unreadable and rawCosts ~= nil then
		unreadable = true
	end

	local persist = GetPersistentCostCache()
	if not unreadable then
		if plain ~= nil then
			spellCostCache[sid] = plain
			if persist and not CostsEqual(persist[sid], plain) then
				persist[sid] = CopyCostList(plain)
			end

			return plain, false
		end

		if not (InCombatLockdown and InCombatLockdown()) then
			spellCostCache[sid] = false
			if persist then
				persist[sid] = nil
			end

			return nil, false
		end

		unreadable = true
	end

	local cached = spellCostCache[sid]
	if type(cached) == "table" then
		return cached, true
	end

	if cached == false then
		return nil, false
	end

	if persist and persist[sid] ~= nil then
		local restored = CopyCostList(persist[sid])
		if restored ~= nil then
			spellCostCache[sid] = restored

			return restored, true
		end
	end

	return nil, unreadable
end

local function CreateGateBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetAllPoints(parent)
	bar:SetStatusBarTexture(WHITE_TEX)
	local tex = bar:GetStatusBarTexture()
	if tex then
		tex:SetAlpha(0)
	end

	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)

	return bar
end

local function SetOOMSecretMode(OOM, useSecret)
	if OOM.secretClipActive == useSecret then return end
	OOM.secretClipActive = useSecret
	OOM.clipBox:ClearAllPoints()
	if useSecret then
		local gateTex = OOM.affordGate:GetStatusBarTexture()
		if gateTex then
			OOM.clipBox:SetPoint("TOPLEFT", gateTex, "TOPRIGHT", 0, 0)
			OOM.clipBox:SetPoint("BOTTOMRIGHT", OOM, "BOTTOMRIGHT", 0, 0)
		else
			OOM.clipBox:SetAllPoints(OOM)
		end
	else
		OOM.clipBox:SetAllPoints(OOM)
	end
end

local function EnsureSecretGate(secretBox, index)
	local gate = secretBox.gates[index]
	if gate == nil then
		gate = CreateGateBar(secretBox)
		secretBox.gates[index] = gate
	end

	return gate
end

local function EnsureSecretTier(secretBox, index)
	local tier = secretBox.tiers[index]
	if tier == nil then
		local gateSelf = EnsureSecretGate(secretBox, index)
		local gateAbove = EnsureSecretGate(secretBox, index + 1)
		local clip = CreateFrame("Frame", nil, secretBox)
		if clip.SetClipsChildren then
			clip:SetClipsChildren(true)
		end

		local aboveTex = gateAbove:GetStatusBarTexture()
		local selfTex = gateSelf:GetStatusBarTexture()
		if aboveTex and selfTex then
			clip:SetPoint("TOPLEFT", aboveTex, "TOPRIGHT", 0, 0)
			clip:SetPoint("BOTTOMRIGHT", selfTex, "BOTTOMRIGHT", 0, 0)
		else
			clip:SetAllPoints(secretBox)
		end

		local fs = clip:CreateFontString(nil, "OVERLAY")
		fs:SetPoint("CENTER", secretBox, "CENTER", 0, 0)
		tier = {
			clip = clip,
			text = fs
		}
		secretBox.tiers[index] = tier
	end

	return tier
end

local function EnsureSecretBox(counter)
	local box = counter.secretBox
	if box == nil then
		box = CreateFrame("Frame", nil, counter)
		box:EnableMouse(false)
		box.gates = {}
		box.tiers = {}
		box:Hide()
		counter.secretBox = box
	end

	return box
end

local function HideSecretBox(counter)
	if counter and counter.secretBox then
		counter.secretBox:Hide()
	end
end

local function ComputeSecretBounds(displayLimit)
	local limit = tonumber(displayLimit) or 0
	if limit > 0 then
		if limit <= 1 then
			return 0, nil, false
		end

		if limit - 1 <= SECRET_COUNTER_CAP then
			return math.floor(limit - 1), limit, false
		end

		return SECRET_COUNTER_CAP, limit, true
	end

	return SECRET_COUNTER_CAP, nil, true
end

local function UpdateSecretCounter(ab, counter, ABTN, currentPower, cost, cfg, wantR, wantG, wantB, wantA)
	local maxTier, cutoffCasts, usePlus = ComputeSecretBounds(cfg.displayiflowerthanx)
	if not cfg.showamountcounter or maxTier < 1 then
		HideSecretBox(counter)

		return
	end

	local box = EnsureSecretBox(counter)
	local btnW = ab.cachedWidth or 36
	local btnH = ab.cachedHeight or 36
	local fontsize = cfg.fontsize
	local anchor = cfg.anchor or "CENTER"
	local offsetX = cfg.offsetX or 0
	local offsetY = cfg.offsetY or 0
	local layoutKey = btnW .. ":" .. btnH .. ":" .. fontsize .. ":" .. anchor .. ":" .. offsetX .. ":" .. offsetY
	if box._layoutKey ~= layoutKey then
		box._layoutKey = layoutKey
		local boxW = math.max(btnW, fontsize * 3.5 + 16)
		local boxH = math.max(btnH, fontsize * 2 + 12)
		box:SetSize(boxW, boxH)
		box:ClearAllPoints()
		box:SetPoint("CENTER", ABTN, anchor, offsetX, offsetY)
	end

	local eps = cost >= 1 and 1 or (cost * 0.01)
	for k = 1, maxTier do
		local tier = EnsureSecretTier(box, k)
		local fs = tier.text
		ApplyTextStyle(fs, fontsize)

		if fs._mpR ~= wantR or fs._mpG ~= wantG or fs._mpB ~= wantB or fs._mpA ~= wantA then
			fs._mpR = wantR
			fs._mpG = wantG
			fs._mpB = wantB
			fs._mpA = wantA
			fs:SetTextColor(wantR, wantG, wantB, wantA)
		end

		local label = (k == maxTier and usePlus) and (k .. "+") or tostring(k)
		if fs._mpLabel ~= label then
			fs._mpLabel = label
			fs:SetText(label)
		end

		tier.clip:Show()
		local threshold = k * cost
		local gate = box.gates[k]
		gate:SetMinMaxValues(threshold - eps, threshold)
		gate:SetValue(currentPower)
	end

	local topGate = EnsureSecretGate(box, maxTier + 1)
	if cutoffCasts ~= nil then
		local cutoff = cutoffCasts * cost
		topGate:SetMinMaxValues(cutoff - eps, cutoff)
		topGate:SetValue(currentPower)
	else
		topGate:SetMinMaxValues(0, 1)
		topGate:SetValue(0)
	end

	for k = maxTier + 1, #box.tiers do
		box.tiers[k].clip:Hide()
	end

	box:Show()
end

function MissingPower:GetActionFromButton(button, action, isMAI)
	if not IsFrameAccessible(button) then return nil, nil end
	if isMAI then
		local id = button.sbsid or button.spellid
		if CanAccess(id) then
			return id, "spell"
		end

		return nil, nil
	end

	local abslot = GetSafeNumber(action)
	if abslot == nil then
		abslot = GetSafeNumber(button.action)
	end

	if abslot == nil and button.GetAttribute then
		local ok, attr = pcall(button.GetAttribute, button, "action")
		if ok then
			abslot = GetSafeNumber(attr)
		end
	end

	if abslot == nil and button.CalculateAction then
		local ok, calc = pcall(button.CalculateAction, button)
		if ok then
			abslot = GetSafeNumber(calc)
		end
	end

	if abslot == nil and _ActionButton_GetPagedID then
		local ok, paged = pcall(_ActionButton_GetPagedID, button)
		if ok then
			abslot = GetSafeNumber(paged)
		end
	end

	if abslot == nil and _ActionButton_CalculateAction then
		local ok, calc = pcall(_ActionButton_CalculateAction, button)
		if ok then
			abslot = GetSafeNumber(calc)
		end
	end

	if abslot ~= nil then
		if HasAction and HasAction(abslot) then
			local at, id = GetActionInfo(abslot)
			if CanAccess2(at, id) then
				return id, at
			end

			return nil, nil
		end

		local at, id
		if button.GetAction then
			local ok, bAt, bId = pcall(button.GetAction, button)
			if ok and CanAccess2(bAt, bId) then
				at, id = bAt, bId
			end
		end

		if id == nil and button.GetID then
			local ok, bId = pcall(button.GetID, button)
			if ok then
				id = GetSafeNumber(bId)
			end
		end

		return id, at
	end

	if button.GetID then
		local ok, bId = pcall(button.GetID, button)
		if ok then
			return GetSafeNumber(bId), nil
		end
	end

	return nil, nil
end

function MissingPower:SetOOMColor(OOM, r, g, b)
	if OOM == nil then return end
	if OOM.fillBar then
		OOM.fillBar:SetStatusBarColor(r, g, b, color.a)

		return
	end

	local tex = OOM.texture
	if tex == nil then return end
	if tex.SetColorTexture then
		tex:SetColorTexture(r, g, b, color.a)
	else
		tex:SetTexture(r, g, b, color.a)
	end
end

function MissingPower:CreateOOM(obtn, name, nr)
	local BTNNAME = name .. "OOM"
	if ActionButtons[BTNNAME] == nil then
		local OOM = CreateFrame("FRAME", nil, obtn)
		OOM:SetAllPoints(obtn)
		OOM:EnableMouse(false)
		OOM:SetFrameStrata("BACKGROUND")
		OOM.affordGate = CreateGateBar(OOM)
		OOM.clipBox = CreateFrame("Frame", nil, OOM)
		OOM.clipBox:SetAllPoints(OOM)
		if OOM.clipBox.SetClipsChildren then
			OOM.clipBox:SetClipsChildren(true)
		end

		OOM.fillBar = CreateFrame("StatusBar", nil, OOM.clipBox)
		OOM.fillBar:SetAllPoints(OOM)
		OOM.fillBar:SetOrientation("VERTICAL")
		OOM.fillBar:SetStatusBarTexture(WHITE_TEX)
		OOM.fillBar:SetMinMaxValues(0, 1)
		OOM.fillBar:SetValue(0)
		OOM.secretClipActive = false
		MissingPower:SetOOMColor(OOM, color.r, color.g, color.b)
		OOM.OldHide = OOM.OldHide or OOM.Hide
		OOM.Hide = function(sel, forced)
			if forced == true then
				sel:SetAlpha(0)
			end
		end

		OOM.OldShow = OOM.OldShow or OOM.Show
		OOM.Show = function(sel, forced)
			if forced == true then
				sel:SetAlpha(0)
			end
		end

		local OOMAmountCounter = CreateFrame("FRAME", nil, obtn)
		OOMAmountCounter:SetAllPoints(obtn)
		OOMAmountCounter:EnableMouse(false)
		OOMAmountCounter.text = OOMAmountCounter:CreateFontString(nil, "OVERLAY")
		ApplyTextStyle(OOMAmountCounter.text, tonumber(MissingPower:GetConfig("fontsize", 12)))
		OOMAmountCounter.text:SetText("")
		OOMAmountCounter.text:SetTextColor(1, 1, 1, 1)
		OOMAmountCounter.text:SetPoint("CENTER", obtn, "CENTER", 0, 0)
		OOMAmountCounter:SetFrameStrata("BACKGROUND")
		OOMAmountCounter.OldHide = OOMAmountCounter.OldHide or OOMAmountCounter.Hide
		OOMAmountCounter.Hide = function(sel, forced)
			if forced == true then
				sel:SetAlpha(0)
			end
		end

		OOMAmountCounter.OldShow = OOMAmountCounter.OldShow or OOMAmountCounter.Show
		OOMAmountCounter.Show = function(sel, forced)
			if forced == true then
				sel:SetAlpha(1)
			end
		end

		OOMAmountCounter:Show(true)
		OOM:Hide(true)
		OOMAmountCounter:Hide(true)

		ActionButtons[BTNNAME] = {}
		ActionButtons[BTNNAME].name = name
		ActionButtons[BTNNAME].btn = OOM
		ActionButtons[BTNNAME].nr = nr
		ActionButtons[BTNNAME].isStance = string.find(name, "StanceButton") ~= nil and string.find(name, "MAIStanceButton") == nil
		ActionButtons[BTNNAME].isMAI = string.find(name, "MAI") ~= nil
		ActionButtons[BTNNAME].frameRef = obtn
		ActionButtons[BTNNAME].oomRef = OOM
		ActionButtons[BTNNAME].counterRef = OOMAmountCounter
	end
end

local _roundMult = {
	[0] = 1,
	[1] = 10,
	[2] = 100,
	[3] = 1000
}

local function SpecialRound(number, decimalPlaces)
	local multiplier = _roundMult[decimalPlaces] or (10 ^ decimalPlaces)

	return math.floor(number * multiplier) / multiplier
end

local MIPOUpdate = true
local pointsNeedReset = false
local powerCache = {}
local powerCacheHas = {}
local hasPendingSpells = false
function MissingPower:UpdateUi(from, init)
	MIPOUpdate = true
	pointsNeedReset = true
	MissingPower:InvalidateConfigCache()
	MissingPower:ShowOOM(init, from)
end

local anchorTab = {
	[0] = "CENTER",
	[1] = "TOPLEFT",
	[2] = "TOP",
	[3] = "TOPRIGHT",
	[4] = "RIGHT",
	[5] = "BOTTOMRIGHT",
	[6] = "BOTTOM",
	[7] = "BOTTOMLEFT",
	[8] = "LEFT",
}

function MissingPower:GetAnchorTab()
	return anchorTab
end

function MissingPower:GetAnchor(id)
	return anchorTab[id]
end

function MissingPower:HideOOM(btnname, from)
	local ab = ActionButtons[btnname]
	local OOM = ab and ab.oomRef or nil
	if OOM == nil then return end
	OOM:Hide(true)
	OOM:SetFrameStrata("BACKGROUND")
	OOM:SetAlpha(0)
	OOM._lastAlpha = nil
	OOM._cachedStrata = nil
	if OOM.fillBar then
		OOM.fillBar:SetMinMaxValues(0, 1)
		OOM.fillBar:SetValue(0)
	end

	ab.lastVisible = false
	ab.lastFillCost = nil
	ab.lastGateLow = nil
	ab.lastGateHigh = nil
end

local function HideCounter(ab)
	local counter = ab and ab.counterRef or nil
	if counter == nil then return end
	counter:SetAlpha(0)
	if counter.text then
		counter.text:SetText("")
	end

	HideSecretBox(counter)
	ab.lastCounterAlpha = 0
	ab.lastText = ""
end

local offsets = {
	["TOPLEFT"] = {-1, 1},
	["TOP"] = {0, 1},
	["TOPRIGHT"] = {1, 1},
	["RIGHT"] = {1, 0},
	["BOTTOMRIGHT"] = {1, -1},
	["BOTTOM"] = {0, -1},
	["BOTTOMLEFT"] = {-1, -1},
	["LEFT"] = {-1, 0},
	["CENTER"] = {0, 1},
}

function MissingPower:GetOffsetXY(anchor, offset, sw, sh)
	local tab = offsets[anchor]
	local x = tab[1] * offset * sw / 100
	local y = tab[2] * offset * sh / 100

	return x, y
end

local function CheckActionChanged(obtn)
	if not IsFrameAccessible(obtn) then return end
	local meta = buttonMeta[obtn]
	if meta == nil then return end
	local okId, curId = pcall(obtn.GetID, obtn)
	curId = okId and GetSafeNumber(curId) or meta.id
	local actionType, actionID
	if curId ~= nil and GetActionInfo then
		local okInfo, at, aid = pcall(GetActionInfo, curId)
		if okInfo and CanAccess2(at, aid) then
			actionType, actionID = at, aid
		end
	end

	if meta.id ~= curId or meta.actionType ~= actionType or meta.actionID ~= actionID then
		meta.id = curId
		meta.actionType = actionType
		meta.actionID = actionID
		MissingPower:UpdateUi("ID CHANGE")
	end
end

local function GetCachedPower(typ)
	if not powerCacheHas[typ] then
		powerCacheHas[typ] = true
		powerCache[typ] = UnitPower("player", typ)
	end

	return powerCache[typ]
end

local function ResolveActiveCost(costs, playerPowerType)
	local cost = costs[1].cost
	local typ = costs[1].type
	if #costs <= 1 then
		return cost, typ, GetCachedPower(typ)
	end

	local sawSecret = false
	for i = 1, #costs do
		local c = costs[i]
		local cp = GetCachedPower(c.type)
		if not CanAccess(cp) then
			sawSecret = true
		elseif type(cp) == "number" and cp > 0 and c.cost > 0 then
			cost = c.cost
			typ = c.type
		end
	end

	if sawSecret and playerPowerType ~= nil then
		for i = 1, #costs do
			local c = costs[i]
			if c.type == playerPowerType and c.cost > 0 then
				cost = c.cost
				typ = c.type
				break
			end
		end
	end

	return cost, typ, GetCachedPower(typ)
end

local function SyncOverlayStrataAndLevels(ABTN, OOM, counter, showOOM)
	local abStrata = GetSafeFrameStrata(ABTN)
	local baseLevel = GetSafeFrameLevel(ABTN)
	if abStrata then
		if counter._cachedStrata ~= abStrata then
			counter._cachedStrata = abStrata
			counter:SetFrameStrata(abStrata)
		end

		if showOOM and OOM._cachedStrata ~= abStrata then
			OOM._cachedStrata = abStrata
			OOM:SetFrameStrata(abStrata)
		end
	end

	if baseLevel then
		local wantOOMLevel = baseLevel + 1
		if showOOM and OOM._cachedLevel ~= wantOOMLevel then
			OOM._cachedLevel = wantOOMLevel
			OOM:SetFrameLevel(wantOOMLevel)
		end

		local wantCounterLevel = baseLevel + 5
		if counter._cachedLevel ~= wantCounterLevel then
			counter._cachedLevel = wantCounterLevel
			counter:SetFrameLevel(wantCounterLevel)
		end
	end
end

local function GetPowerTypeColor(typ, cfg, fallbackR, fallbackG, fallbackB)
	local pColors = cfg and cfg.powerColors or nil
	local entry = pColors and pColors[typ] or nil
	if entry ~= nil then
		return entry.r, entry.g, entry.b, entry.a or 1
	end

	local dr, dg, db, da = MissingPower:GetPowerColorDefault(typ)
	if dr ~= nil then
		return dr, dg, db, da or 1
	end

	local pbc = PowerBarColor and PowerBarColor[typ] or nil
	if pbc ~= nil then
		return MissingPower:MathC(pbc.r or 1.0, 0.35, 1.0), MissingPower:MathC(pbc.g or 1.0, 0.35, 1.0), MissingPower:MathC(pbc.b or 1.0, 0.35, 1.0), 1
	end

	return fallbackR, fallbackG, fallbackB, 1
end

local function ApplyButtonCostColor(costs)
	return GetPowerTypeColor(costs[1].type, nil, 1.0, 1.0, 1.0)
end

local function ResolveButtonSpell(ab)
	local ABTN = ab.frameRef
	if not IsFrameAccessible(ABTN) then return nil, nil end
	if ab.isStance then
		if GetShapeshiftFormInfo then
			local ok, _, _, _, stanceSpellId = pcall(GetShapeshiftFormInfo, ab.nr)
			if ok then
				local sid = GetSafeNumber(stanceSpellId)
				if sid then
					return sid, "spell"
				end
			end
		end

		return nil, nil
	end

	local id, at = MissingPower:GetActionFromButton(ABTN, ABTN._state_action, ab.isMAI)
	if id and at == "macro" and GetMacroSpell then
		local ok, ms = pcall(GetMacroSpell, id)
		if ok and CanAccess(ms) and ms then
			id = ms
		end
	end

	return id, at
end

local function SetupButtons()
	for _, ab in pairs(MIPOActionBars) do
		for i = 1, 120 do
			local NAME = ab .. i
			local obtn = _G[NAME]
			if obtn == nil then
				NAME = ab .. "Button" .. i
				obtn = _G[NAME]
			end

			if IsFrameAccessible(obtn) then
				if hookedBtns[obtn] == nil then
					hookedBtns[obtn] = true
					local okId, curId = pcall(obtn.GetID, obtn)
					curId = okId and GetSafeNumber(curId) or nil
					local atype, aid
					if curId ~= nil and GetActionInfo then
						local okInfo, at, a = pcall(GetActionInfo, curId)
						if okInfo and CanAccess2(at, a) then
							atype, aid = at, a
						end
					end

					buttonMeta[obtn] = {
						id = curId,
						actionType = atype,
						actionID = aid
					}
					if obtn.SetID then
						hooksecurefunc(
							obtn,
							"SetID",
							function()
								CheckActionChanged(obtn)
							end
						)
					end
				end

				MissingPower:CreateOOM(obtn, NAME, i)
			end
		end
	end
end

local function RefreshActiveButtons()
	MIPOActionButtons = {}
	for btnname, ab in pairs(ActionButtons) do
		local resolvedId, at = ResolveButtonSpell(ab)
		local spellId = nil
		local name = nil
		if resolvedId ~= nil and (at == "spell" or at == "macro") then
			if resolvedId == ab._lastResolvedId and at == ab._lastAt and ab.cachedSpellId ~= nil then
				spellId = ab.cachedSpellId
				name = ab.cachedName
			else
				local okInfo, sName, _, _, _, _, _, sId = pcall(MissingPower.GetSpellInfo, MissingPower, resolvedId)
				if okInfo and CanAccess2(sName, sId) then
					name = sName
					spellId = GetSafeNumber(sId) or GetSafeNumber(resolvedId)
				else
					spellId = GetSafeNumber(resolvedId)
				end
			end
		end

		ab._lastResolvedId = resolvedId
		ab._lastAt = at
		local cachedCosts = nil
		local usedFallback = false
		if (name or spellId) and (at == "spell" or at == "macro") then
			cachedCosts, usedFallback = ReadPlainSpellCosts(spellId)
		end

		if usedFallback then
			hasPendingSpells = true
		end

		if cachedCosts ~= nil then
			local r, g, b = ApplyButtonCostColor(cachedCosts)
			ab.cachedAt = at
			ab.cachedName = name
			ab.cachedSpellId = spellId
			ab.cachedCosts = cachedCosts
			ab.cachedR = r
			ab.cachedG = g
			ab.cachedB = b
			MIPOActionButtons[btnname] = ab
		else
			ab.cachedCosts = nil
			ab.cachedSpellId = nil
			ab.cachedName = nil
			if resolvedId ~= nil and (at == "spell" or at == "macro") then
				hasPendingSpells = true
			end

			MissingPower:HideOOM(btnname, "No Costs")
			HideCounter(ab)
		end
	end
end

local function ResetLayoutCaches()
	for _, ab in pairs(ActionButtons) do
		local counter = ab.counterRef
		if counter then
			counter._pointSet = nil
			counter._cachedStrata = nil
			counter._cachedLevel = nil
			if counter.text then
				counter.text._pointSet = nil
			end

			if counter.secretBox then
				counter.secretBox._layoutKey = nil
			end
		end

		local oom = ab.oomRef
		if oom then
			oom._cachedStrata = nil
			oom._cachedLevel = nil
		end

		ab.cachedWidth = nil
		ab.cachedHeight = nil
		ab.lastColorR = nil
	end
end

local function RenderPlainButton(btnname, ab, ABTN, OOM, counter, currentPower, cost, cfg, wantR, wantG, wantB, wantA)
	HideSecretBox(counter)
	local amount = (type(currentPower) == "number" and cost > 0) and (currentPower / cost) or 0
	local amo = SpecialRound(amount, (cfg.decimals == 0 or amount > 99) and 0 or cfg.decimals)
	local wantText = (cfg.displayiflowerthanx <= 0 or amount < cfg.displayiflowerthanx) and amo or ""
	local wantCounterAlpha = (amount > 0 and cfg.showamountcounter and amo ~= 0) and 1 or 0
	if ab.lastCounterAlpha ~= wantCounterAlpha then
		ab.lastCounterAlpha = wantCounterAlpha
		counter:SetAlpha(wantCounterAlpha)
	end

	if ab.lastText ~= wantText then
		ab.lastText = wantText
		counter.text:SetText(wantText)
	end

	if type(currentPower) == "number" and currentPower > 0 and currentPower < cost then
		SetOOMSecretMode(OOM, false)
		if not ab.lastVisible then
			ab.lastVisible = true
			OOM:Show(true)
		end

		SyncOverlayStrataAndLevels(ABTN, OOM, counter, true)
		if OOM._lastAlpha ~= cfg.poweralpha then
			OOM._lastAlpha = cfg.poweralpha
			OOM:SetAlpha(cfg.poweralpha)
		end

		if ab.lastFillCost ~= cost then
			ab.lastFillCost = cost
			OOM.fillBar:SetMinMaxValues(0, cost)
		end

		OOM.fillBar:SetValue(currentPower)
	else
		SyncOverlayStrataAndLevels(ABTN, OOM, counter, false)
		if ab.lastVisible then
			MissingPower:HideOOM(btnname, "No P")
		end
	end
end

local function TryRenderSecretCurveCounter(ab, counter, activeTyp, cost, cfg)
	local decimals = cfg.decimals or 0
	if decimals <= 0 or not HasCurveApi() then return false end
	local maxPower = GetKnownMaxPower(activeTyp)
	if not maxPower or maxPower <= 0 then return false end
	HideSecretBox(counter)
	if not cfg.showamountcounter then
		if ab.lastText ~= "" then
			ab.lastText = ""
			counter.text:SetText("")
		end

		if ab.lastCounterAlpha ~= 0 then
			ab.lastCounterAlpha = 0
			counter:SetAlpha(0)
		end

		return true
	end

	local valueCurve = GetSecretValueCurve(maxPower / cost)
	local alphaCurve = GetSecretAlphaCurve(maxPower, cost, decimals, cfg.displayiflowerthanx)
	local okVal, secretCasts = pcall(UnitPowerPercent, "player", activeTyp, false, valueCurve)
	local okAlpha, secretAlpha = pcall(UnitPowerPercent, "player", activeTyp, false, alphaCurve)
	if not okVal or not okAlpha then return false end
	local fmt = decimals >= 2 and "%.2f" or "%.1f"
	local okFmt, formatted = pcall(string.format, fmt, secretCasts)
	if not okFmt then return false end
	ab.lastText = nil
	ab.lastCounterAlpha = nil
	counter.text:SetText(formatted)
	counter:SetAlpha(secretAlpha)

	return true
end

local function RenderSecretButton(ab, ABTN, OOM, counter, currentPower, cost, activeTyp, cfg, wantR, wantG, wantB, wantA)
	if not TryRenderSecretCurveCounter(ab, counter, activeTyp, cost, cfg) then
		if ab.lastText ~= "" then
			ab.lastText = ""
			counter.text:SetText("")
		end

		local wantCounterAlpha = cfg.showamountcounter and 1 or 0
		if ab.lastCounterAlpha ~= wantCounterAlpha then
			ab.lastCounterAlpha = wantCounterAlpha
			counter:SetAlpha(wantCounterAlpha)
		end

		UpdateSecretCounter(ab, counter, ABTN, currentPower, cost, cfg, wantR, wantG, wantB, wantA)
	end

	SetOOMSecretMode(OOM, true)
	if not ab.lastVisible then
		ab.lastVisible = true
		OOM:Show(true)
	end

	SyncOverlayStrataAndLevels(ABTN, OOM, counter, true)
	if OOM._lastAlpha ~= cfg.poweralpha then
		OOM._lastAlpha = cfg.poweralpha
		OOM:SetAlpha(cfg.poweralpha)
	end

	local eps = cost >= 1 and 1 or (cost * 0.01)
	local gateLow = cost - eps
	if ab.lastGateLow ~= gateLow or ab.lastGateHigh ~= cost then
		ab.lastGateLow = gateLow
		ab.lastGateHigh = cost
		OOM.affordGate:SetMinMaxValues(gateLow, cost)
	end

	OOM.affordGate:SetValue(currentPower)
	if ab.lastFillCost ~= cost then
		ab.lastFillCost = cost
		OOM.fillBar:SetMinMaxValues(0, cost)
	end

	OOM.fillBar:SetValue(currentPower)
end

function MissingPower:ShowOOM(init, from)
	if init then
		loaded = true
	end

	if not loaded then return end
	if setup then
		setup = false
		SetupButtons()
		ready = true
		MissingPower:ShowOOM(nil, "SETUP")

		return
	end

	if not ready then return end
	if UnitInVehicle then
		local okVeh, inVeh = pcall(UnitInVehicle, "PLAYER")
		if okVeh and CanAccess(inVeh) and inVeh then return end
	end

	if MIPOUpdate then
		MIPOUpdate = false
		RefreshActiveButtons()
	end

	if pointsNeedReset then
		pointsNeedReset = false
		ResetLayoutCaches()
	end

	local cfg = MissingPower:GetConfigCache()
	local fontsize = cfg.fontsize
	local anchor = cfg.anchor
	local offsetX = cfg.offsetX
	local offsetY = cfg.offsetY
	local customcolor = cfg.customcolor
	local CMPColR = cfg.CMPColR
	local CMPColG = cfg.CMPColG
	local CMPColB = cfg.CMPColB
	local CMPColA = cfg.CMPColA
	local playerPowerType = nil
	if UnitPowerType then
		local okPt, pt = pcall(UnitPowerType, "player")
		if okPt then
			playerPowerType = GetSafeNumber(pt)
		end
	end

	for k in next, powerCache do
		powerCache[k] = nil
	end

	for k in next, powerCacheHas do
		powerCacheHas[k] = nil
	end

	for btnname, ab in pairs(MIPOActionButtons) do
		local ABTN = ab.frameRef
		if IsFrameAccessible(ABTN) then
			local OOM = ab.oomRef
			local counter = ab.counterRef
			if ab.cachedWidth == nil or ab.cachedHeight == nil then
				local w, h = GetSafeFrameSize(ABTN)
				ab.cachedWidth = w or 36
				ab.cachedHeight = h or 36
			end

			ApplyTextStyle(counter.text, fontsize)

			if not counter._pointSet then
				counter._pointSet = true
				counter:ClearAllPoints()
				counter:SetAllPoints(ABTN)
				counter:Show(true)
				ab.lastCounterAlpha = nil
			end

			if not counter.text._pointSet then
				counter.text._pointSet = true
				counter.text:SetSize(ab.cachedWidth, ab.cachedWidth)
				counter.text:ClearAllPoints()
				counter.text:SetPoint("CENTER", ABTN, anchor, offsetX, offsetY)
			end

			local costs = ab.cachedCosts
			if costs ~= nil and costs[1] ~= nil then
				local cost, activeTyp, currentPower = ResolveActiveCost(costs, playerPowerType)
				local wantR, wantG, wantB, wantA
				if customcolor then
					wantR, wantG, wantB, wantA = CMPColR, CMPColG, CMPColB, CMPColA
				else
					wantR, wantG, wantB, wantA = GetPowerTypeColor(activeTyp, cfg, ab.cachedR, ab.cachedG, ab.cachedB)
				end

				if ab.lastColorR ~= wantR or ab.lastColorG ~= wantG or ab.lastColorB ~= wantB or ab.lastColorA ~= wantA then
					ab.lastColorR = wantR
					ab.lastColorG = wantG
					ab.lastColorB = wantB
					ab.lastColorA = wantA
					counter.text:SetTextColor(wantR, wantG, wantB, wantA)
					MissingPower:SetOOMColor(OOM, wantR, wantG, wantB)
				end

				if not CanAccess(currentPower) then
					RenderSecretButton(ab, ABTN, OOM, counter, currentPower, cost, activeTyp, cfg, wantR, wantG, wantB, wantA)
				else
					GetKnownMaxPower(activeTyp)
					RenderPlainButton(btnname, ab, ABTN, OOM, counter, currentPower, cost, cfg, wantR, wantG, wantB, wantA)
				end
			end
		end
	end
end

local frame = CreateFrame("FRAME")
MissingPower:RegisterEvent(frame, "PLAYER_ENTERING_WORLD")
MissingPower:RegisterEvent(frame, "SPELLS_CHANGED")
MissingPower:RegisterEvent(frame, "UNIT_SPELLCAST_START", "player")
MissingPower:RegisterEvent(frame, "ACTIONBAR_PAGE_CHANGED")
MissingPower:RegisterEvent(frame, "UPDATE_BONUS_ACTIONBAR")
MissingPower:RegisterEvent(frame, "SPELL_UPDATE_USABLE")
MissingPower:RegisterEvent(frame, "MODIFIER_STATE_CHANGED")
MissingPower:RegisterEvent(frame, "ACTIONBAR_SLOT_CHANGED")
MissingPower:RegisterEvent(frame, "PLAYER_GAINS_VEHICLE_DATA", "player")
MissingPower:RegisterEvent(frame, "PLAYER_REGEN_ENABLED")
MissingPower:RegisterEvent(frame, "PLAYER_REGEN_DISABLED")
MissingPower:RegisterEvent(frame, "UNIT_MAXPOWER", "player")
if MissingPower:GetWoWBuild() ~= "TBC" then
	MissingPower:RegisterEvent(frame, "UPDATE_SHAPESHIFT_FORM")
end

if MissingPower:GetWoWBuild() ~= "CLASSIC" and MissingPower:GetWoWBuild() ~= "TBC" then
	MissingPower:RegisterEvent(frame, "PLAYER_MOUNT_CHANGED")
end

local MPLoaded = false
local function OnEvent(self, event, unit, powertype, ...)
	if event == "PLAYER_ENTERING_WORLD" and not MPLoaded then
		MissingPower:InitSetting()
		MPLoaded = true
		MissingPower:After(
			1,
			function()
				MissingPower:UpdateUi("PLAYER_ENTERING_WORLD", true)
			end, "PLAYER_ENTERING_WORLD"
		)
	elseif MPLoaded then
		if event == "ACTIONBAR_PAGE_CHANGED" or event == "SPELLS_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR" then
			if not MissingPower._updatePending then
				MissingPower._updatePending = true
				MissingPower:After(
					0.15,
					function()
						MissingPower._updatePending = false
						MissingPower:UpdateUi(event)
					end, "ACTIONBAR_PAGE_CHANGED"
				)
			end
		elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_MOUNT_CHANGED" then
			if not MissingPower._updatePending then
				MissingPower._updatePending = true
				MissingPower:After(
					0.05,
					function()
						MissingPower._updatePending = false
						MissingPower:UpdateUi(event)
					end, "ACTIONBAR_SLOT_CHANGED"
				)
			end
		elseif event == "PLAYER_REGEN_ENABLED" then
			if hasPendingSpells then
				hasPendingSpells = false
				MissingPower:UpdateUi("PLAYER_REGEN_ENABLED")
			else
				MissingPower:ShowOOM(nil, "PLAYER_REGEN_ENABLED")
			end
		elseif event == "PLAYER_REGEN_DISABLED" then
			MissingPower:ShowOOM(nil, "PLAYER_REGEN_DISABLED")
		else
			if not MissingPower._elsePending then
				MissingPower._elsePending = true
				MissingPower:After(
					0.05,
					function()
						MissingPower._elsePending = false
						if hasPendingSpells then
							hasPendingSpells = false
							MissingPower:UpdateUi("SPELL_PENDING")
						else
							MissingPower:ShowOOM(nil, "ELSE")
						end
					end, "MIPO_ELSE"
				)
			end
		end
	end
end

frame:SetScript("OnEvent", OnEvent)
local frame2 = CreateFrame("FRAME")
MissingPower:RegisterEvent(frame2, "UNIT_POWER_UPDATE", "player")
local lastPowerRender = 0
local POWER_RENDER_INTERVAL = 0.05
local function OnEvent2(self, event, unit, powertype, ...)
	if event == "UNIT_POWER_UPDATE" and CanAccess(unit) and unit == "player" and ready then
		local now = GetTime()
		if now - lastPowerRender >= POWER_RENDER_INTERVAL then
			lastPowerRender = now
			MissingPower:ShowOOM(nil, "UNIT_POWER_UPDATE")
		end
	end
end

frame2:SetScript("OnEvent", OnEvent2)
if false then
	MissingPower:After(
		1,
		function()
			MissingPower:SetDebug(true)
			MissingPower:DrawDebug(
				"MissingPower DrawDebug",
				function()
					local text = ""
					for i, v in pairs(MissingPower:GetCountAfter()) do
						if v > 100 then
							text = text .. i .. ": " .. v .. "\n"
						end
					end

					return text
				end, 14, 1440, 1440, "CENTER", UIParent, "CENTER", 400, 0
			)
		end, "DEBUG"
	)
end
