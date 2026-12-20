-- Heal grid: a button for each party or raid member that lights up with a red border when they drop under the
-- threshold (30% by default) and stays faint above it. Each shows their class icon, their name and how much health
-- they are missing ("-600", nothing at full health); the width is a setting. Nine clicks, each changeable in the settings:
-- left Flash Heal, Shift + left Lesser Heal, middle Renew, Shift + middle Power Word: Shield, right Penance,
-- Shift + right the biggest heal, Ctrl + left Dispel Magic, Ctrl + right Abolish Disease and Alt + left a "come close"
-- line to that person (see "Come close" below). Their tooltip (who it is, what each click does) shows only while Alt
-- is held.
--
-- Out of range: the bar turns gray while that person is beyond about 40 yards, your heals' range (see "Range" below).
--
-- Debuffs you can dispel: a glow around the button in the debuff type's color (Magic blue, Disease brown, Curse
-- purple, Poison green) and up to three of their icons with a countdown sweep, left of the missing-health text; see
-- "Debuffs you can dispel" below for how the game draws them in combat.
--
-- Bar styles (a setting): 1. Classic, the flat bar; 2. Gilded, our own textures from tools/make_bars.py (a brushed
-- fill with a sheen, a groove behind it, a thin gold frame, a spark at the fill's edge, and a gold flash when your heal
-- from a button lands); 3. the same with each person's class color. The spark is pinned to the fill texture's right
-- edge, so the game places it from the secret health value; no addon code touches the number.
-- Works in combat.
--
-- The tank's button gets a blue border and a shield mark, so you keep an eye on them: whoever the game gives the
-- tank role (group finder) or the main tank assignment (raid), or whoever you marked with /holy tank.
--
-- Weakened Soul from your Power Word: Shield shows at the left of the button with its countdown; when it is gone
-- you can shield them again. In combat Forever doesn't let addons read debuffs at all (asking is an error), so
-- there the timer starts from your own cast: a heal-button click set to Power Word: Shield, confirmed by the cast
-- going off. Out of combat it is read from the debuff itself.
--
-- Forever keeps everyone's health secret from addons, so the code never compares it: the game evaluates two step
-- curves on each health percent and the results go straight to SetAlpha. The buttons are secure unit buttons with
-- fixed units (player and party1-4 in a party, raid1-40 in a raid); the game shows and hides them as the group
-- changes, also in combat.
--
-- Secure buttons lock their parent and whatever they are anchored to in combat, so the grid is its own frame with
-- its own drag handle and saved position instead of hanging under the box.

local _, ns = ...

-- "Biggest heal" in the click settings: the first of these the player knows.
local BIGGEST_HEALS = { "Greater Heal", "Heal", "Lesser Heal" }
-- What a click casts while its spell isn't learned yet; any other unlearned spell casts the biggest heal.
local STAND_INS = { ["Flash Heal"] = "Lesser Heal", ["Abolish Disease"] = "Cure Disease" }
-- The click choice that sends the "come close" line instead of casting (see "Come close" below).
local COME_CLOSE = "COMECLOSE"
-- The clicks by the secure attributes they set ("shift-" or "ctrl-" makes an attribute apply only with that key held),
-- with the setting that picks what each does. press is the modifier prefix and mouse button, as Press() reads a click;
-- the attribute names (type, spell, macrotext) all follow from it.
local CLICKS = {
	{ key = "healLeft", label = "Left click", mods = "", button = 1, press = "LeftButton" },
	{ key = "healShiftLeft", label = "Shift + left click", mods = "shift-", button = 1, press = "shift-LeftButton" },
	{ key = "healMiddle", label = "Middle click", mods = "", button = 3, press = "MiddleButton" },
	{ key = "healShiftMiddle", label = "Shift + middle click", mods = "shift-", button = 3, press = "shift-MiddleButton" },
	{ key = "healRight", label = "Right click", mods = "", button = 2, press = "RightButton" },
	{ key = "healShiftRight", label = "Shift + right click", mods = "shift-", button = 2, press = "shift-RightButton" },
	{ key = "healCtrlLeft", label = "Ctrl + left click", mods = "ctrl-", button = 1, press = "ctrl-LeftButton" },
	{ key = "healCtrlRight", label = "Ctrl + right click", mods = "ctrl-", button = 2, press = "ctrl-RightButton" },
	{ key = "healAltLeft", label = "Alt + left click", mods = "alt-", button = 1, press = "alt-LeftButton" },
}
-- The click set on the buttons: true while it is the PvP set (Settings.lua, "Use PvP clicks").
local pvpApplied = false
for _, click in ipairs(CLICKS) do
	click.type = click.mods .. "type" .. click.button
	click.spell = click.mods .. "spell" .. click.button
	click.macrotext = click.mods .. "macrotext" .. click.button
end
ns.clicks = CLICKS

-- A click as the secure button reads it: the held modifiers in the game's order (alt, ctrl, shift) and the mouse
-- button. A combination no click is set for (Ctrl and Shift together, say) does nothing.
local function Press(mouseButton)
	return (IsAltKeyDown() and "alt-" or "") .. (IsControlKeyDown() and "ctrl-" or "")
		.. (IsShiftKeyDown() and "shift-" or "") .. tostring(mouseButton)
end

local function ClickFor(press)
	for _, click in ipairs(CLICKS) do
		if click.press == press then
			return click
		end
	end
end
local BUTTON_HEIGHT, GAP = 24, 2
local PARTY_COLUMNS = 2 -- a party: the tank alone on the first row, everyone else two by two under them
local RAID_COLUMNS = 5
local FADED_ALPHA = 0.4
local HANDLE_HEIGHT = 14
local ROLE_ICON_SIZE = 12
local CLASS_ICON_SIZE = BUTTON_HEIGHT - 8
-- The class icons' fallback when the client has no "classicon-<class>" atlas: the round icons, cut by CLASS_ICON_TCOORDS.
local CLASS_ICON_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local WEAKENED_SOUL_ICON = "Interface\\Icons\\Spell_Holy_AshesToAshes"
-- Debuffs you can dispel: up to DEBUFF_ICONS icons left of the missing-health text (DEBUFF_TEXT_ROOM keeps "-1.2K"
-- clear), and a glow DEBUFF_GLOW_OUTSET pixels outside the button (Glow.tga's bright line sits that far in).
local DEBUFF_ICON_SIZE = BUTTON_HEIGHT - 6
local DEBUFF_ICONS = 3
local DEBUFF_TEXT_ROOM = 34
local DEBUFF_GLOW_OUTSET = 4
local GLOW_SLICE = 8 -- Glow.tga's nine-slice margins
-- Harmful auras the player can remove (RAID on a harmful filter), and only those with a dispel type, for the glow.
local DISPEL_FILTER = "HARMFUL|RAID"
local DISPEL_TYPES = { includeDispelTypes = { Magic = true, Curse = true, Disease = true, Poison = true } }

local BARS = "Interface\\AddOns\\HolyMoly\\Media\\Bars\\"
local FRAME_SLICE = 5 -- the gold frame's nine-slice margins, in pixels of Frame.tga
local SPARK_WIDTH = 10
-- Class colors are darkened in the class-color style, so the white name stays readable on a priest's or rogue's bar.
local CLASS_SHADE = 0.68
local STYLES = {
	CLASSIC = {
		fill = "Interface\\TargetingFrame\\UI-StatusBar", color = { 0.1, 0.75, 0.25 },
		missing = { 0.65, 0.08, 0.08, 0.9 }, inset = 1,
	},
	GILDED = {
		fill = BARS .. "Fill", color = { 0.15, 0.78, 0.3 },
		missingTexture = BARS .. "Background", missing = { 0.8, 0.14, 0.14, 1 }, inset = 3, gilded = true,
	},
}
STYLES.CLASS = setmetatable({ classColor = true }, { __index = STYLES.GILDED })

-- A button's width comes from the settings (Options > AddOns > Holy Moly > Heal buttons > Width).
local function ButtonWidth()
	return ns.Get("healGridWidth")
end

local grid = CreateFrame("Frame", "HolyMolyHealGrid", UIParent)
local function SizeGrid()
	grid:SetSize(PARTY_COLUMNS * ButtonWidth() + (PARTY_COLUMNS - 1) * GAP, HANDLE_HEIGHT + 3 * (BUTTON_HEIGHT + GAP))
end
SizeGrid()
grid:SetClampedToScreen(true)
grid:SetMovable(true)

-- Changes to secure frames wait until combat ends.
local waiting = {}
local function OutOfCombat(fn)
	if InCombatLockdown() then
		waiting[fn] = true
	else
		fn()
	end
end

local function SavePosition()
	local point, _, relativePoint, x, y = grid:GetPoint()
	HolyMolyDB.healGridPosition = { point, relativePoint, x, y }
end

local function RestorePosition()
	local pos = HolyMolyDB.healGridPosition
	grid:ClearAllPoints()
	if pos then
		grid:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else
		-- Beside the box's default spot.
		grid:SetPoint("TOPLEFT", UIParent, "CENTER", 100, -117)
	end
end

-- The drag handle is a small Holy Moly icon at the top left; only it takes the mouse, so the empty part of the grid
-- doesn't block clicks on the world.
local handle = CreateFrame("Frame", nil, grid)
handle:SetPoint("TOPLEFT")
handle:SetSize(HANDLE_HEIGHT, HANDLE_HEIGHT)
handle:EnableMouse(true)
handle:RegisterForDrag("LeftButton")
local handleIcon = handle:CreateTexture(nil, "OVERLAY")
handleIcon:SetAllPoints()
handleIcon:SetTexture("Interface\\AddOns\\HolyMoly\\Media\\Icon")
handle:SetScript("OnDragStart", function()
	if not ns.Get("lock") and not InCombatLockdown() then
		grid:StartMoving()
	end
end)
handle:SetScript("OnDragStop", function()
	grid:StopMovingOrSizing()
	SavePosition()
end)
handle:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText("Holy Moly heals")
	GameTooltip:AddLine("A button lights up red when that person drops under " .. ns.Get("healGridPercent")
		.. "% health. The tank has a blue border and a shield; /holy tank marks your target as tank. A glow in the"
		.. " debuff's color and its icon show a debuff you can dispel: Ctrl + left click casts Dispel Magic, Ctrl + right"
		.. " click Abolish Disease. A gray bar is out of your heals' range; Alt + left click tells them to come close."
		.. " Hold Alt over a button to see who it is and what each click does. Drag here to move the grid with this"
		.. " icon (out of combat).", 1, 1, 1, true)
	GameTooltip:Show()
end)
handle:SetScript("OnLeave", GameTooltip_Hide)

-- The missing-health text shows below full health and hides at full health: 1 under 100%, 0 at 100%. The number
-- itself is secret and can't be compared with zero, so the game decides through this curve.
local missingCurve = C_CurveUtil.CreateCurve()
missingCurve:SetType(Enum.LuaCurveType.Step)
missingCurve:AddPoint(0, 1)
missingCurve:AddPoint(1, 0)

local lowCurve = C_CurveUtil.CreateCurve()
lowCurve:SetType(Enum.LuaCurveType.Step)
local fadeCurve = C_CurveUtil.CreateCurve()
fadeCurve:SetType(Enum.LuaCurveType.Step)

-- The mana line under a name ("72% · 3.1K"), for people whose bar is mana. Mana can be secret in combat, so the color
-- never comes from a comparison: a white and an orange copy of the text get their alpha from these step curves, set to
-- the low-mana threshold ("Low mana" in the settings, 20% by default).
local POWER_MANA = Enum.PowerType.Mana
local memberManaOkCurve = C_CurveUtil.CreateCurve() -- 1 from the threshold up, 0 under it
memberManaOkCurve:SetType(Enum.LuaCurveType.Step)
local memberManaLowCurve = C_CurveUtil.CreateCurve() -- the opposite: 1 under the threshold
memberManaLowCurve:SetType(Enum.LuaCurveType.Step)
local memberManaPercentCurve = C_CurveUtil.CreateCurve() -- 0 to 100, for the percent
memberManaPercentCurve:SetType(Enum.LuaCurveType.Linear)
memberManaPercentCurve:AddPoint(0, 0)
memberManaPercentCurve:AddPoint(1, 100)
ns.OnSettingChanged("lowManaPercent", function(percent)
	memberManaOkCurve:ClearPoints()
	memberManaOkCurve:AddPoint(0, 0)
	memberManaOkCurve:AddPoint(percent / 100, 1)
	memberManaLowCurve:ClearPoints()
	memberManaLowCurve:AddPoint(0, 1)
	memberManaLowCurve:AddPoint(percent / 100, 0)
end)

local buttons = {}

-- /holy check: for a minute, each heal-button click prints the spell it really cast (see ns.CheckHealButtons).
local CHECK_SECONDS = 60
local checkUntil = 0
local ReportClick

-- Is this unit the tank? The game's role, a raid's main tank, or a /holy tank mark (saved by GUID). Any value the
-- game keeps secret counts as "no".
local function IsTank(unit)
	if UnitGroupRolesAssigned then
		local role = UnitGroupRolesAssigned(unit)
		if not issecretvalue(role) and role == "TANK" then
			return true
		end
	end
	if GetPartyAssignment then
		local mainTank = GetPartyAssignment("MAINTANK", unit)
		if not issecretvalue(mainTank) and mainTank then
			return true
		end
	end
	local guid = UnitGUID(unit)
	return guid ~= nil and not issecretvalue(guid) and HolyMolyDB.tanks[guid] ~= nil
end

local function UpdateTank(button)
	local ok, tank = pcall(IsTank, button.unit)
	button.isTank = ok and tank
	button.tank:SetAlpha(button.isTank and 1 or 0)
end

local WEAKENED_SOUL_SECONDS = 15
local SHIELD = "Power Word: Shield"
local RENEW = "Renew"
local RENEW_SECONDS = 15
local RENEW_ICON = "Interface\\Icons\\Spell_Holy_Renew"
local POM_ICON = "Interface\\Icons\\Spell_Holy_PrayerOfMendingtga"

-- Renew works like Weakened Soul: from your own click in combat, read from the buff out of combat.
local function UpdateRenew(button)
	local unit, renew = button.unit, button.renew
	if button.renewUntil and GetTime() < button.renewUntil then
		renew:SetAlpha(1)
		return
	end
	button.renewUntil = nil
	local aura
	if not InCombatLockdown() then
		local ok, data = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, RENEW, "HELPFUL|PLAYER")
		aura = ok and data and data.auraInstanceID
		if aura and issecretvalue(aura) then
			aura = nil
		end
	end
	if aura then
		renew.cooldown:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(unit, aura))
		renew:SetAlpha(1)
	else
		renew.cooldown:Clear()
		renew:SetAlpha(0)
	end
end

local function UpdateWeakenedSoul(button)
	local unit, soul = button.unit, button.soul
	if button.soulUntil and GetTime() < button.soulUntil then
		soul:SetAlpha(1)
		return
	end
	button.soulUntil = nil
	if InCombatLockdown() then
		soul.cooldown:Clear()
		soul:SetAlpha(0)
		return
	end
	local id = ns.WeakenedSoul(unit)
	if id then
		soul.cooldown:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(unit, id))
		soul:SetAlpha(1)
	else
		soul.cooldown:Clear()
		soul:SetAlpha(0)
	end
end

-- The class icon: the "classicon-<class>" atlas, or the round class icons where the client lacks it. A class the
-- game keeps secret leaves the icon as it was; it is only looked up again when the class changes.
local ApplyStyle, ColorFill -- defined with the buttons below

local function SetClass(button, classFile)
	button.classFile = classFile
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	button.classColor = color and { color.r * CLASS_SHADE, color.g * CLASS_SHADE, color.b * CLASS_SHADE } or nil
	ColorFill(button)
	local icon = button.class
	if pcall(icon.SetAtlas, icon, "classicon-" .. classFile:lower()) and icon:GetAtlas() then
		icon:SetAlpha(1)
	elseif CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
		icon:SetTexture(CLASS_ICON_CIRCLES)
		icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[classFile]))
		icon:SetAlpha(1)
	else
		icon:SetAlpha(0)
	end
end

local function UpdateClass(button)
	local _, classFile = UnitClass(button.unit)
	if classFile == nil or issecretvalue(classFile) or classFile == button.classFile then
		return
	end
	SetClass(button, classFile)
end

-- Range: UnitInRange (about 40 yards, the range of your heals) answers with a secret in Forever, which only widgets can
-- read, so SetAlphaFromBoolean shows the gray layer from it. Asked on every button update, on UNIT_IN_RANGE_UPDATE and
-- twice a second while the buttons show. Your own button never grays; "Gray when out of range" turns it off.
local FAR_ALPHA = 0.8
local function UpdateRange(button)
	if button.unit == "player" or not ns.Get("healGridRange") then
		button.far:SetAlpha(0)
		return
	end
	local inRange = UnitInRange(button.unit)
	if issecretvalue(inRange) then
		button.far:SetAlphaFromBoolean(inRange, 0, FAR_ALPHA)
	else
		button.far:SetAlpha(inRange and 0 or FAR_ALPHA)
	end
end

-- Prayer of Mending: it jumps by itself, so it is read from the buff (your own) wherever it sits now, with the jumps
-- left when the game says. Out of combat this always works; in combat Forever may keep aura details secret or refuse
-- the question, and then the icon hides (said once per session in chat) instead of showing a wrong place.
local POM = "Prayer of Mending"
local pomNoted = false
local function UpdatePrayerOfMending(button)
	local pom = button.pom
	local ok, data = pcall(C_UnitAuras.GetAuraDataBySpellName, button.unit, POM, "HELPFUL|PLAYER")
	if not ok or (data ~= nil and issecretvalue(data)) then
		pom:SetAlpha(0)
		if InCombatLockdown() and not pomNoted then
			pomNoted = true
			print("Holy Moly: Prayer of Mending can't be followed in combat in this client; its icon shows out of combat.")
		end
		return
	end
	if type(data) ~= "table" then
		pom:SetAlpha(0)
		return
	end
	local jumps = data.applications or data.charges
	if jumps ~= nil and not issecretvalue(jumps) and jumps > 0 then
		pom.count:SetText(jumps)
	else
		pom.count:SetText("")
	end
	pom:SetAlpha(1)
end

-- The role icon left of the class icon: the tank shield for a tank (see IsTank), a healer's cross or a damage dealer's
-- sword from the game's role. You count as a healer when the game gives you no role. No role, or one the game keeps
-- secret: no icon. A texture's look and alpha may change in combat.
local ROLE_ICONS = {
	TANK = { "roleicon-tiny-tank", "Interface\\Icons\\Ability_Defend" },
	HEALER = { "roleicon-tiny-healer", "Interface\\Icons\\Spell_Holy_FlashHeal" },
	DAMAGER = { "roleicon-tiny-dps", "Interface\\Icons\\INV_Sword_04" },
}

local function SetRoleIcon(button, role)
	if role == button.roleShown then
		return
	end
	button.roleShown = role
	local icon, look = button.role, role and ROLE_ICONS[role]
	if not look then
		icon:SetAlpha(0)
		return
	end
	if not (pcall(icon.SetAtlas, icon, look[1]) and icon:GetAtlas() == look[1]) then
		icon:SetTexture(look[2])
	end
	icon:SetAlpha(1)
end

local function RoleOf(button)
	if button.isTank then
		return "TANK"
	end
	if UnitGroupRolesAssigned then
		local role = UnitGroupRolesAssigned(button.unit)
		if not issecretvalue(role) and (role == "HEALER" or role == "DAMAGER") then
			return role
		end
	end
	local ok, isMe = pcall(UnitIsUnit, button.unit, "player")
	if ok and not issecretvalue(isMe) and isMe then
		return "HEALER"
	end
	return nil
end

-- With a mana line the name moves up a little and the line sits under it; without one the name stays in the middle.
-- The health text works the same way on the right: their health on the upper line, the deficit under it, and
-- "Dead" or "Offline" alone in the middle. Font strings may move in combat (a druid changing form).
local NAME_LIFT, MANA_DROP = 4, -6
local NAME_SCALE, MANA_SCALE, HEALTH_SCALE = 0.9, 0.8, 0.9 -- of the small game font (10 to about 9 and 8)
local function PlaceText(button, withMana, twoLines)
	if button.nameWithMana == withMana and button.healthTwoLines == twoLines then
		return
	end
	button.nameWithMana, button.healthTwoLines = withMana, twoLines
	local nameY = withMana and NAME_LIFT or 0
	local healthY = twoLines and NAME_LIFT or 0
	button.hpNow:ClearAllPoints()
	button.hpNow:SetPoint("RIGHT", -3, healthY)
	local name = button.name
	name:ClearAllPoints()
	name:SetPoint("LEFT", button.class, "RIGHT", 3, nameY)
	name:SetPoint("RIGHT", button.hpNow, "LEFT", -3, nameY - healthY)
end

local function PlaceName(button, withMana)
	PlaceText(button, withMana, button.healthTwoLines)
end

local function PlaceHealth(button, twoLines)
	PlaceText(button, button.nameWithMana, twoLines)
end

-- The same text in both copies; which one shows is up to the curves.
local function SetManaText(button, text)
	button.mana:SetText(text)
	button.manaLow:SetText(text)
end

local function UpdateMana(button)
	local unit = button.unit
	local powerType = UnitPowerType(unit)
	local hasMana = (not issecretvalue(powerType) and powerType == POWER_MANA and UnitIsConnected(unit)
		and not UnitIsDeadOrGhost(unit)) and true or false
	PlaceName(button, hasMana)
	if not hasMana then
		button.mana:SetAlpha(0)
		button.manaLow:SetAlpha(0)
		return
	end
	local mana, maxMana = UnitPower(unit, POWER_MANA), UnitPowerMax(unit, POWER_MANA)
	if not issecretvalue(mana) and not issecretvalue(maxMana) then
		SetManaText(button, maxMana > 0 and ("%d%% · %s"):format(math.floor(mana / maxMana * 100 + 0.5),
			AbbreviateLargeNumbers(mana)) or "")
	else
		-- Secret values may be formatted and joined; if this client refuses, the line keeps its last text.
		local ok, text = pcall(function()
			return ("%d%% · %s"):format(UnitPowerPercent(unit, POWER_MANA, false, memberManaPercentCurve),
				AbbreviateLargeNumbers(UnitPower(unit, POWER_MANA)))
		end)
		if ok then
			SetManaText(button, text)
		end
	end
	button.mana:SetAlpha(UnitPowerPercent(unit, POWER_MANA, false, memberManaOkCurve))
	button.manaLow:SetAlpha(UnitPowerPercent(unit, POWER_MANA, false, memberManaLowCurve))
end

local function UpdateButton(button)
	local unit = button.unit
	UpdateTank(button)
	local okRole, role = pcall(RoleOf, button)
	SetRoleIcon(button, okRole and role or nil)
	if not pcall(UpdateMana, button) then
		button.mana:SetAlpha(0)
		button.manaLow:SetAlpha(0)
	end
	if not pcall(UpdateRange, button) then
		button.far:SetAlpha(0)
	end
	-- Its own pcall, so a problem here never stops the health bar.
	if not pcall(UpdateWeakenedSoul, button) then
		button.soul:SetAlpha(0)
	end
	if not pcall(UpdateRenew, button) then
		button.renew:SetAlpha(0)
	end
	if button.pom and not pcall(UpdatePrayerOfMending, button) then
		button.pom:SetAlpha(0)
	end
	pcall(UpdateClass, button)
	button.name:SetText(UnitName(unit))
	button.health:SetMinMaxValues(0, UnitHealthMax(unit))
	button.health:SetValue(UnitHealth(unit))
	if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then
		PlaceHealth(button, false)
		button.hpNow:SetText(UnitIsConnected(unit) and "Dead" or "Offline")
		button.hpNow:SetAlpha(1)
		button.hp:SetText("")
		button.hp:SetAlpha(0)
		button.spark:SetAlpha(0)
		button.content:SetAlpha(FADED_ALPHA)
		button.low:SetAlpha(0)
	else
		-- "1.2K" over "-600": the health they have and the health they are missing, what a heal has to fill. Secret
		-- values may be formatted and joined, and SetText takes the result; if this client refuses, the text stays
		-- empty and the bar still works. At full health both lines hide through missingCurve, and out of combat
		-- (no secret values) they are emptied too, so the name gets the room.
		PlaceHealth(button, true)
		local full = false
		pcall(function()
			local missing = UnitHealthMissing(unit)
			full = not issecretvalue(missing) and missing <= 0
		end)
		local okNow, now = pcall(function()
			return AbbreviateLargeNumbers(UnitHealth(unit))
		end)
		local ok, text = pcall(function()
			return "-" .. AbbreviateLargeNumbers(UnitHealthMissing(unit))
		end)
		button.hpNow:SetText((okNow and not full) and now or "")
		button.hpNow:SetAlpha(UnitHealthPercent(unit, true, missingCurve))
		button.hp:SetText((ok and not full) and text or "")
		button.hp:SetAlpha(UnitHealthPercent(unit, true, missingCurve))
		button.spark:SetAlpha(UnitHealthPercent(unit, true, missingCurve))
		button.content:SetAlpha(UnitHealthPercent(unit, true, fadeCurve))
		button.low:SetAlpha(UnitHealthPercent(unit, true, lowCurve))
	end
end

local reportedError = false
local LayoutParty -- defined with the buttons below

local function UpdateAll()
	handle:SetShown(IsInGroup())
	pcall(LayoutParty)
	for _, button in ipairs(buttons) do
		if button:IsVisible() then
			local ok, err = pcall(UpdateButton, button)
			if not ok and not reportedError then
				reportedError = true
				print("Holy Moly heal grid error: " .. tostring(err))
			end
		end
	end
end

-- UNIT_HEALTH fires very often in a raid, so updates are gathered into one per short moment.
local queued = false
local function QueueUpdate()
	if not queued then
		queued = true
		C_Timer.After(0.1, function()
			queued = false
			UpdateAll()
		end)
	end
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetUnit(self.unit)
	if self.isTank then
		GameTooltip:AddLine("Tank", 0.35, 0.65, 1)
	end
	if pvpApplied then
		GameTooltip:AddLine("PvP clicks", 1, 0.5, 0.25)
	end
	for _, click in ipairs(CLICKS) do
		if click.text then
			GameTooltip:AddLine(click.label .. ": " .. click.text, 0.6, 0.8, 1)
		end
	end
	GameTooltip:Show()
end

-- A button's tooltip shows only while Alt is held, so it doesn't cover the grid while you heal: on entering with Alt
-- down, or when Alt goes down while the mouse is over a button (and it goes away when Alt is let go). Not Ctrl or
-- Shift, which pick the click's spell; Alt + left click sends the "come close" line.
local hovered
local function OnButtonEnter(self)
	hovered = self
	if IsAltKeyDown() then
		ShowTooltip(self)
	end
end
local function OnButtonLeave(self)
	if hovered == self then
		hovered = nil
	end
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end
local altFrame = CreateFrame("Frame")
altFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
altFrame:SetScript("OnEvent", function(_, _, key)
	if not hovered or (key ~= "LALT" and key ~= "RALT") then
		return
	end
	if IsAltKeyDown() then
		ShowTooltip(hovered)
	elseif GameTooltip:IsOwned(hovered) then
		GameTooltip:Hide()
	end
end)

-- width: for a button wider or narrower than the setting; its columns are that wide too.
local function Place(button, column, row, width)
	width = width or ButtonWidth()
	button:ClearAllPoints()
	button:SetSize(width, BUTTON_HEIGHT)
	button:SetPoint("TOPLEFT", column * (width + GAP), -row * (BUTTON_HEIGHT + GAP))
end

local NoteClick -- defined with the click settings below

-- The bar style's look on one button: fill texture and color, the missing-health layer, the inset that keeps the fill
-- inside the gold frame, and the gilded layers on or off. Plain textures only, so this also works in combat.
function ColorFill(button)
	local style = button.style
	if not style then
		return
	end
	local color = style.classColor and button.classColor or style.color
	button.health:SetStatusBarColor(color[1], color[2], color[3])
end

function ApplyStyle(button)
	local style = STYLES[ns.Get("healGridStyle")] or STYLES.GILDED
	button.style = style
	local health = button.health
	health:ClearAllPoints()
	health:SetPoint("TOPLEFT", style.inset, -style.inset)
	health:SetPoint("BOTTOMRIGHT", -style.inset, style.inset)
	health:SetStatusBarTexture(style.fill)
	ColorFill(button)
	local missing = button.missing
	if style.missingTexture then
		missing:SetTexture(style.missingTexture)
		missing:SetVertexColor(unpack(style.missing))
	else
		missing:SetVertexColor(1, 1, 1, 1)
		missing:SetColorTexture(unpack(style.missing))
	end
	-- Pinned to the fill texture, whose right edge the game moves with the health.
	local fill = health:GetStatusBarTexture()
	button.gloss:ClearAllPoints()
	button.gloss:SetPoint("TOPLEFT", fill)
	button.gloss:SetPoint("BOTTOMRIGHT", fill)
	button.spark:ClearAllPoints()
	button.spark:SetPoint("CENTER", fill, "RIGHT")
	button.spark:SetHeight(BUTTON_HEIGHT - 2 * style.inset + 6)
	button.gloss:SetShown(style.gilded == true)
	button.spark:SetShown(style.gilded == true)
	button.gild:SetShown(style.gilded == true)
end

-- Everything you see on a heal button, for the real (secure) buttons and the preview's plain ones alike.
local function BuildLook(button)
	-- Everything you see sits on a plain child frame, whose alpha can change in combat.
	local content = CreateFrame("Frame", nil, button)
	content:SetAllPoints()
	button.content = content
	local background = content:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.75)

	-- The health bar; its texture, color and inset come from the bar style (ApplyStyle).
	local health = CreateFrame("StatusBar", nil, content)
	button.health = health
	-- The missing health shows red behind the fill.
	local missing = health:CreateTexture(nil, "BACKGROUND")
	missing:SetAllPoints()
	button.missing = missing
	-- Gilded styles: a sheen over the fill and a spark at its edge, both added light (ADD), both pinned to the fill
	-- texture in ApplyStyle.
	local gloss = health:CreateTexture(nil, "OVERLAY")
	gloss:SetTexture(BARS .. "Gloss")
	gloss:SetBlendMode("ADD")
	button.gloss = gloss
	local spark = health:CreateTexture(nil, "OVERLAY", nil, 2)
	spark:SetTexture(BARS .. "Spark")
	spark:SetBlendMode("ADD")
	spark:SetSize(SPARK_WIDTH, BUTTON_HEIGHT)
	spark:SetAlpha(0)
	button.spark = spark
	-- Gilded styles: the thin gold frame over the bar, a nine-slice so its corners keep their shape at any width; a
	-- plain gold edge where the client can't slice textures.
	local gild = CreateFrame("Frame", nil, content, "BackdropTemplate")
	gild:SetAllPoints()
	gild:SetFrameLevel(health:GetFrameLevel() + 1)
	local gildTexture = gild:CreateTexture(nil, "OVERLAY")
	gildTexture:SetAllPoints()
	gildTexture:SetTexture(BARS .. "Frame")
	if not pcall(gildTexture.SetTextureSliceMargins, gildTexture, FRAME_SLICE, FRAME_SLICE, FRAME_SLICE, FRAME_SLICE) then
		gildTexture:Hide()
		gild:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
		gild:SetBackdropBorderColor(0.83, 0.67, 0.31)
	end
	button.gild = gild

	-- Out of range: a gray layer over the bar, under the red low-health border, the name and the health text; on the
	-- button, not the content, so it stays solid while the bar is faint. Shown through its alpha (UpdateRange).
	local far = CreateFrame("Frame", nil, button)
	far:SetAllPoints()
	far:SetFrameLevel(health:GetFrameLevel() + 1)
	local farTexture = far:CreateTexture(nil, "ARTWORK")
	farTexture:SetAllPoints()
	farTexture:SetColorTexture(0.3, 0.3, 0.3, 1)
	far:SetAlpha(0)
	button.far = far

	-- The text sits on its own frame on the button, not on the content, so the name and health stay readable while
	-- the bar is faint (healthy people) or someone is dead.
	local text = CreateFrame("Frame", nil, button)
	text:SetAllPoints()
	text:SetFrameLevel(health:GetFrameLevel() + 4)
	-- The gold flash when your heal from this button lands (gilded styles): added light over the bar, on the text frame
	-- so a faint (healthy) bar doesn't dim it, under the name.
	local flash = text:CreateTexture(nil, "BACKGROUND")
	flash:SetPoint("TOPLEFT", health)
	flash:SetPoint("BOTTOMRIGHT", health)
	flash:SetColorTexture(1, 0.82, 0.35)
	flash:SetBlendMode("ADD")
	flash:SetAlpha(0)
	local flashAnimation = flash:CreateAnimationGroup()
	local rise = flashAnimation:CreateAnimation("Alpha")
	rise:SetFromAlpha(0)
	rise:SetToAlpha(0.55)
	rise:SetDuration(0.1)
	rise:SetOrder(1)
	local fall = flashAnimation:CreateAnimation("Alpha")
	fall:SetFromAlpha(0.55)
	fall:SetToAlpha(0)
	fall:SetDuration(0.45)
	fall:SetOrder(2)
	button.flash = flashAnimation
	local name = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	-- The health text, two lines on the right (PlaceText): hpNow their health in white (or "Dead"), hp the deficit in
	-- red under it, level with the mana line.
	local hpNow = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	local hp = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	for _, fontString in ipairs({ name, hpNow, hp }) do
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(1, -1)
	end
	for _, fontString in ipairs({ hpNow, hp }) do
		pcall(fontString.SetTextScale, fontString, HEALTH_SCALE)
		fontString:SetJustifyH("RIGHT")
		fontString:SetWordWrap(false)
	end
	hpNow:SetPoint("RIGHT", -3, NAME_LIFT)
	hpNow:SetTextColor(1, 1, 1)
	button.hpNow = hpNow
	hp:SetPoint("RIGHT", -3, MANA_DROP)
	hp:SetTextColor(1, 0.45, 0.45)
	button.hp = hp

	-- The role icon at the left (SetRoleIcon), then the class icon, both on the text frame so they stay clear while the
	-- bar is faint; the name follows them.
	local role = text:CreateTexture(nil, "OVERLAY")
	role:SetSize(ROLE_ICON_SIZE, ROLE_ICON_SIZE)
	role:SetPoint("LEFT", 3, 0)
	role:SetAlpha(0)
	button.role = role
	local class = text:CreateTexture(nil, "OVERLAY")
	class:SetSize(CLASS_ICON_SIZE, CLASS_ICON_SIZE)
	class:SetPoint("LEFT", role, "RIGHT", 2, 0)
	class:SetAlpha(0)
	button.class = class

	-- The name a size smaller, so the mana line fits under it. Scaled, not given a font file:
	-- the game's font keeps its other alphabets (a Cyrillic name showed as boxes with a single font file). A client
	-- without SetTextScale keeps the normal size.
	pcall(name.SetTextScale, name, NAME_SCALE)
	name:SetPoint("LEFT", class, "RIGHT", 3, 0)
	name:SetPoint("RIGHT", hpNow, "LEFT", -3, -NAME_LIFT)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	button.name = name
	button.nameWithMana = false
	button.healthTwoLines = true

	-- The mana line under the name: a light blue copy and an orange one (low mana), shown through their alpha.
	for _, key in ipairs({ "mana", "manaLow" }) do
		local line = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		pcall(line.SetTextScale, line, MANA_SCALE)
		line:SetShadowColor(0, 0, 0, 1)
		line:SetShadowOffset(1, -1)
		line:SetPoint("LEFT", class, "RIGHT", 3, MANA_DROP)
		line:SetPoint("RIGHT", hp, "LEFT", -3, 0)
		line:SetJustifyH("LEFT")
		line:SetWordWrap(false)
		line:SetAlpha(0)
		button[key] = line
	end
	button.mana:SetTextColor(0.6, 0.8, 1)
	button.manaLow:SetTextColor(1, 0.55, 0.05)

	local low = CreateFrame("Frame", nil, content, "BackdropTemplate")
	low:SetAllPoints()
	low:SetFrameLevel(health:GetFrameLevel() + 2)
	low:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
	low:SetBackdropBorderColor(1, 0.1, 0.1)
	low:SetAlpha(0)
	button.low = low

	-- The tank's blue border sits on the button itself, not on the content, so it stays clear while the content is
	-- faint. It shows and hides through its alpha, which is allowed in combat. It is just outside the button, so the
	-- red low-health border inside it still shows. The tank's shield is the role icon at the left (SetRoleIcon).
	local tank = CreateFrame("Frame", nil, button, "BackdropTemplate")
	tank:SetPoint("TOPLEFT", -2, 2)
	tank:SetPoint("BOTTOMRIGHT", 2, -2)
	tank:SetFrameLevel(low:GetFrameLevel() + 1)
	tank:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
	tank:SetBackdropBorderColor(0.25, 0.6, 1)
	tank:SetAlpha(0)
	button.tank = tank
	button.isTank = false

	-- Weakened Soul: an icon with the countdown at the left, on the button so it stays clear when the content is
	-- faint; shown and hidden through its alpha, which is allowed in combat.
	local soul = CreateFrame("Frame", nil, button)
	soul:SetSize(BUTTON_HEIGHT - 4, BUTTON_HEIGHT - 4)
	soul:SetPoint("LEFT", 2, 0)
	-- On top of everything, the text included; the name doesn't move for it.
	soul:SetFrameLevel(button:GetFrameLevel() + 10)
	local soulTexture = soul:CreateTexture(nil, "ARTWORK")
	soulTexture:SetAllPoints()
	soulTexture:SetTexture(WEAKENED_SOUL_ICON)
	soul.cooldown = CreateFrame("Cooldown", nil, soul, "CooldownFrameTemplate")
	soul.cooldown:SetAllPoints()
	soul.cooldown:SetReverse(true)
	soul.cooldown:SetDrawEdge(false)
	soul.cooldown:SetHideCountdownNumbers(false)
	soul:SetAlpha(0)
	button.soul = soul

	-- Renew: the same kind of icon, right of Weakened Soul.
	local renew = CreateFrame("Frame", nil, button)
	renew:SetSize(BUTTON_HEIGHT - 4, BUTTON_HEIGHT - 4)
	renew:SetPoint("LEFT", soul, "RIGHT", 2, 0)
	renew:SetFrameLevel(button:GetFrameLevel() + 10)
	local renewTexture = renew:CreateTexture(nil, "ARTWORK")
	renewTexture:SetAllPoints()
	renewTexture:SetTexture(RENEW_ICON)
	renew.cooldown = CreateFrame("Cooldown", nil, renew, "CooldownFrameTemplate")
	renew.cooldown:SetAllPoints()
	renew.cooldown:SetReverse(true)
	renew.cooldown:SetDrawEdge(false)
	renew.cooldown:SetHideCountdownNumbers(false)
	renew:SetAlpha(0)
	button.renew = renew

	-- Prayer of Mending: the same kind of icon, right of Renew, with the jumps left in its corner.
	local pom = CreateFrame("Frame", nil, button)
	pom:SetSize(BUTTON_HEIGHT - 4, BUTTON_HEIGHT - 4)
	pom:SetPoint("LEFT", renew, "RIGHT", 2, 0)
	pom:SetFrameLevel(button:GetFrameLevel() + 10)
	local pomTexture = pom:CreateTexture(nil, "ARTWORK")
	pomTexture:SetAllPoints()
	pomTexture:SetTexture(POM_ICON)
	pom.count = pom:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	pom.count:SetPoint("BOTTOMRIGHT", 1, -1)
	pom:SetAlpha(0)
	button.pom = pom
end

-- Debuffs you can dispel. Forever hides auras from addon code in combat, so no addon code reads them: each heal
-- button gets three of the game's own aura containers (CustomAuraContainerTemplate), pointed once at the button's unit
-- with the DISPEL_FILTER. The game fills them in, also in combat: the glow's single slot takes the first such debuff
-- and the game colors the glow texture by its type; the icon group shows up to DEBUFF_ICONS of them with icon,
-- countdown sweep, stack count and a border in the type's color, or in battlegrounds a single small one. X-Perl draws its debuff highlight and aura rows the
-- same way. The containers' buttons are set up once as the game makes them (initializeFrame), before it locks them
-- away from addon code; they take no clicks, so a click on an icon or the glow still casts the heal button's spell.
-- A container's size is secret once it shows auras, so nothing is anchored to one.

-- The glow's look on a texture (also the preview's): white Glow.tga, nine-sliced, added light.
local function SetGlowLook(texture)
	texture:SetTexture(BARS .. "Glow")
	pcall(texture.SetTextureSliceMargins, texture, GLOW_SLICE, GLOW_SLICE, GLOW_SLICE, GLOW_SLICE)
	texture:SetBlendMode("ADD")
	texture:SetAllPoints()
end

-- The frame the glow sits on: the button's size plus DEBUFF_GLOW_OUTSET on each side, above the bar and its borders.
local function GlowHolder(button)
	local holder = CreateFrame("Frame", nil, button)
	holder:SetPoint("TOPLEFT", -DEBUFF_GLOW_OUTSET, DEBUFF_GLOW_OUTSET)
	holder:SetPoint("BOTTOMRIGHT", DEBUFF_GLOW_OUTSET, -DEBUFF_GLOW_OUTSET)
	holder:SetFrameLevel(button:GetFrameLevel() + 7)
	return holder
end

-- Where the icons start: right of the name, left of the missing-health text, growing to the left.
local function PlaceDebuffIcons(frame, button)
	frame:SetPoint("TOPRIGHT", button, "TOPRIGHT", -DEBUFF_TEXT_ROOM, -(BUTTON_HEIGHT - DEBUFF_ICON_SIZE) / 2)
	frame:SetFrameLevel(button:GetFrameLevel() + 8)
end

local function InitGlowSlot(slot, holder)
	slot:SetUsingParentLevel(true)
	slot:EnableMouse(false)
	slot:SetAllPoints(holder)
	local glow = slot:CreateTexture(nil, "OVERLAY")
	SetGlowLook(glow)
	slot:AddDispelTypeTexture(glow, {
		showWhenHarmful = true,
		style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
	})
end

-- In a block, so its helpers don't count toward this file's limit of 200 locals.
local BuildDebuffs, RefreshDebuffs
do
	-- In a battleground people carry many debuffs at once, and three icons hid the name and ran into the health text.
	-- There a button shows one small icon at the far left, over the role mark; the glow still says that there is
	-- something to dispel, and of which type.
	local SMALL_ICON_SIZE, SMALL_ICON_LEFT = 14, 2

	local function InitDebuffIcon(icon, size)
		icon:EnableMouse(false)
		icon:SetSize(size, size)
		icon.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon.TextHolder:SetFrameLevel(icon.CooldownHolder.Cooldown:GetFrameLevel() + 1)
		icon:SetIcon(icon.Icon)
		icon:SetApplicationCount(icon.TextHolder.Count)
		icon:SetDurationCooldown(icon.CooldownHolder.Cooldown)
		icon:AddDispelTypeTexture(icon.Border, {
			showWhenHarmful = true,
			showWithoutDispelType = true,
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
		})
	end

	-- A row of up to count icons, growing to the left from its top right corner, which place(icons, button) sets.
	local function IconRow(button, count, size, place)
		local icons = CreateFrame("AuraContainer", nil, button,
			"CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate")
		place(icons, button)
		icons:AddAuraGroup("debuffs", "HARMFUL", {
			templateNames = { "HolyMolyDebuffIconTemplate" },
			initializeFrame = function(icon)
				InitDebuffIcon(icon, size)
			end,
			layout = { elementSpacing = 2, lineSpacing = 1, layoutIndex = 1 },
		})
		icons:SetAuraGroupFilterString("debuffs", DISPEL_FILTER)
		icons:SetAuraGroupMaxFrameCount("debuffs", count)
		icons:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
		icons:SetFlowLayoutAnchorPoint("TOPRIGHT")
		icons:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Left, AnchorUtil.FlowDirection.Down)
		return icons
	end

	local function PlaceSmallIcon(frame, button)
		frame:SetPoint("TOPRIGHT", button, "TOPLEFT", SMALL_ICON_LEFT + SMALL_ICON_SIZE,
			-(BUTTON_HEIGHT - SMALL_ICON_SIZE) / 2)
		frame:SetFrameLevel(button:GetFrameLevel() + 8)
	end

	-- Which of a button's containers are on: the glow with the setting, and one of the two icon rows with it.
	local function DebuffsOn(container)
		if not ns.Get("healGridDebuffs") then
			return false
		end
		local _, instanceKind = IsInInstance()
		return container.battleground == nil or container.battleground == (instanceKind == "pvp")
	end

	function BuildDebuffs(button)
		local holder = GlowHolder(button)
		local glow = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
		glow:SetUsingParentLevel(true)
		glow:SetAllPoints()
		glow:AddAuraSlot("debuff", "HARMFUL", {
			candidateFilters = DISPEL_TYPES,
			initializeFrame = function(slot)
				InitGlowSlot(slot, holder)
			end,
		})
		glow:SetAuraSlotFilterString("debuff", DISPEL_FILTER)

		local icons = IconRow(button, DEBUFF_ICONS, DEBUFF_ICON_SIZE, PlaceDebuffIcons)
		local small = IconRow(button, 1, SMALL_ICON_SIZE, PlaceSmallIcon)
		button.debuffContainers = {
			{ frame = glow },
			{ frame = icons, battleground = false },
			{ frame = small, battleground = true },
		}
		for _, container in ipairs(button.debuffContainers) do
			container.frame:SetUnit(button.unit)
			container.frame:SetEnabled(DebuffsOn(container))
		end
	end

	-- Turns the debuff display on or off (the setting, and the battleground's own icon) and refreshes it; a unit token
	-- may now be someone else (a roster change), which the containers are told by refreshing. Out of combat only.
	function RefreshDebuffs()
		for _, button in ipairs(buttons) do
			for _, container in ipairs(button.debuffContainers or {}) do
				pcall(container.frame.SetEnabled, container.frame, DebuffsOn(container))
				pcall(container.frame.UpdateAllAuras, container.frame)
			end
		end
	end
end

local debuffError = false
local function CreateUnitButton(parent, unit, index, columns)
	local button = CreateFrame("Button", nil, parent, "SecureUnitButtonTemplate")
	button.unit = unit
	-- Its spot in the grid, kept for a width change (a party's buttons are moved again by LayoutParty).
	button.column, button.row = (index - 1) % columns, math.floor((index - 1) / columns)
	Place(button, button.column, button.row)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
	button:SetAttribute("unit", unit)

	BuildLook(button)
	-- Its own pcall, so a client without aura containers still gets working heal buttons.
	local ok, err = pcall(BuildDebuffs, button)
	if not ok and not debuffError then
		debuffError = true
		print("Holy Moly: the heal buttons can't show debuffs on this client: " .. tostring(err))
	end

	button:HookScript("OnEnter", OnButtonEnter)
	button:HookScript("OnLeave", OnButtonLeave)
	button:HookScript("OnShow", QueueUpdate)
	button:HookScript("PostClick", function(self, mouseButton)
		local press = Press(mouseButton)
		NoteClick(self, press)
		if GetTime() < checkUntil then
			local clickTime = GetTime()
			C_Timer.After(0.3, function()
				ReportClick(press, clickTime)
			end)
		end
	end)
	ApplyStyle(button)
	RegisterUnitWatch(button)
	buttons[#buttons + 1] = button
end

local function FirstKnown(spells)
	for _, spell in ipairs(spells) do
		if ns.Knows(spell) then
			return spell
		end
	end
end

-- What a click setting does: an action type and, for a spell, its name (nil when no spell fits). A spell the
-- player hasn't learned yet (Flash Heal before level 20) is replaced by its stand-in or the biggest heal until then.
local function ClickAction(choice)
	if choice == "TARGET" then
		return "target"
	elseif choice == COME_CLOSE then
		return "macro"
	elseif choice ~= "BIGGEST" and ns.Knows(choice) then
		return "spell", choice
	elseif STAND_INS[choice] and ns.Knows(STAND_INS[choice]) then
		return "spell", STAND_INS[choice]
	end
	return "spell", FirstKnown(BIGGEST_HEALS)
end

-- A click on a heal button that casts a spell waits here until the cast goes off (UNIT_SPELLCAST_SUCCEEDED): Power
-- Word: Shield and Renew then start their timers, and a gilded button flashes gold. Instants wait 1.5 s, spells with a
-- cast time up to 4 s; an interrupted cast drops it.
local pendingCast
local INSTANT_WAIT, CAST_WAIT = 1.5, 4
-- Instants besides the two timed ones; their cast goes off at once too.
local INSTANTS = { ["Dispel Magic"] = true, ["Cure Disease"] = true, ["Abolish Disease"] = true }

NoteClick = function(button, press)
	local click = ClickFor(press)
	if click and click.action == "spell" and click.text then
		local instant = click.text == SHIELD or click.text == RENEW or INSTANTS[click.text]
		pendingCast = { button = button, time = GetTime(), spell = click.text,
			wait = instant and INSTANT_WAIT or CAST_WAIT }
		if ns.NotePress then
			ns.NotePress(button, click) -- the cast pop-up (CastPop.lua)
		end
	end
end

local function StartWeakenedSoul(button)
	button.soulUntil = GetTime() + WEAKENED_SOUL_SECONDS
	button.soul.cooldown:SetCooldown(GetTime(), WEAKENED_SOUL_SECONDS)
	button.soul:SetAlpha(1)
	C_Timer.After(WEAKENED_SOUL_SECONDS + 0.1, QueueUpdate)
end

local function StartRenew(button)
	button.renewUntil = GetTime() + RENEW_SECONDS
	button.renew.cooldown:SetCooldown(GetTime(), RENEW_SECONDS)
	button.renew:SetAlpha(1)
	C_Timer.After(RENEW_SECONDS + 0.1, QueueUpdate)
end

local castFrame = CreateFrame("Frame")
castFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
castFrame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
castFrame:SetScript("OnEvent", function(_, event, _, _, spellID)
	local pending = pendingCast
	if event == "UNIT_SPELLCAST_INTERRUPTED" then
		pendingCast = nil
		return
	end
	if not pending or GetTime() - pending.time > pending.wait then
		return
	end
	pendingCast = nil
	-- The spell may be secret in combat; then the click right before it is taken at its word.
	if spellID ~= nil and not issecretvalue(spellID) then
		local name = C_Spell.GetSpellName(spellID)
		if name and not issecretvalue(name) and name ~= pending.spell then
			return
		end
	end
	if pending.spell == RENEW then
		StartRenew(pending.button)
	elseif pending.spell == SHIELD then
		StartWeakenedSoul(pending.button)
	end
	local button = pending.button
	if button.style and button.style.gilded then
		button.flash:Stop()
		button.flash:Play()
	end
end)

-- Come close: a click that sends "<name>, come close to me! You are out of my range!" to the box's social-row chat
-- (Yell by default; Say, Yell, Party or Raid with the S, Y, P and R letters). The game may keep names secret in
-- combat, and a click there can't run addon code that chats, so each button gets the line ready as a secure macro,
-- made out of combat with the name in it (on roster changes, name updates and channel changes). Your own button
-- gets none. Boss fights may block Say and Yell from macros; Party still goes through then.
local COME_CLOSE_LINE = "%s, come close to me! You are out of my range!"
local SLASH = { SAY = "/s", YELL = "/y", PARTY = "/p", RAID = "/ra", INSTANCE_CHAT = "/i" }

local function ComeCloseMacro(unit)
	if unit == "player" or not UnitExists(unit) then
		return nil
	end
	local name = UnitName(unit)
	local channel = ns.SocialChannel and ns.SocialChannel()
	if not name or issecretvalue(name) or name == "" or not SLASH[channel] then
		return nil
	end
	return SLASH[channel] .. " " .. COME_CLOSE_LINE:format(name)
end

-- Spell ranks: Low, Low+, Mid, Mid+ or High (a selector above the heal buttons) picks which rank of a ranked heal the
-- clicks cast, to save mana on small heals. High casts the spell by name, which is the top rank you know. Low and Mid
-- take the rank a quarter and half way up the ranks you know; Low+ and Mid+ sit half way between their neighbours
-- (rounded up). Of the ranks you know: Flash Heal 2, 3, 4, 6 of 7; Greater Heal 2, 3, 3, 4 of 5; Heal 1, 2, 2, 3 of 4;
-- Renew and Power Word: Shield 3, 4, 5, 8 of 10. The ranks are the Classic spell IDs, each checked against the
-- spell's name and whether you know it; a spell with none found casts its top rank on every setting.
local RANK_IDS = {
	["Lesser Heal"] = { 2050, 2052, 2053 },
	["Heal"] = { 2054, 2055, 6063, 6064 },
	["Greater Heal"] = { 2060, 10963, 10964, 10965, 25314 },
	["Flash Heal"] = { 2061, 9472, 9473, 9474, 10915, 10916, 10917 },
	["Renew"] = { 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315 },
	["Power Word: Shield"] = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 },
}
local TIERS = { "LOW", "LOWPLUS", "MID", "MIDPLUS", "HIGH" }
local TIER_LABELS = { LOW = "Low", LOWPLUS = "Low+", MID = "Mid", MIDPLUS = "Mid+", HIGH = "High" }
-- Each level's colour on the selector, cheap to strong: green, yellow-green, yellow, orange, red.
local TIER_COLORS = {
	LOW = { 0.2, 0.75, 0.3 },
	LOWPLUS = { 0.6, 0.8, 0.2 },
	MID = { 0.95, 0.8, 0.2 },
	MIDPLUS = { 0.95, 0.5, 0.15 },
	HIGH = { 0.9, 0.2, 0.15 },
}
-- Each level's PvP rank badge, low to high (the honor ranks' insignia 1, 4, 7, 10 and 14), left of its label. Only
-- where the client has the badge files; otherwise the label stands alone.
local TIER_BADGES = { LOW = 1, LOWPLUS = 4, MID = 7, MIDPLUS = 10, HIGH = 14 }
local TIER_BADGE_SIZE = 12
local function BadgeFile(rank)
	local ok, id = pcall(GetFileIDFromPath, ("Interface\\PvPRankBadges\\PvPRank%02d"):format(rank))
	if ok and id and not issecretvalue(id) and id ~= 0 then
		return id
	end
	return nil
end

local function IsKnownID(id)
	local name = C_Spell.GetSpellName(id)
	if not name or issecretvalue(name) then
		return false
	end
	local ok, known = pcall(C_SpellBook.IsSpellKnown, id)
	if ok and not issecretvalue(known) and known then
		return true
	end
	if IsSpellKnown then
		local okOld, knownOld = pcall(IsSpellKnown, id)
		return okOld and not issecretvalue(knownOld) and knownOld == true
	end
	return false
end

-- The rank numbers of spell you know, lowest first (empty for a spell without ranks or none found).
local function KnownRanks(spell)
	local ranks = {}
	for rank, id in ipairs(RANK_IDS[spell] or {}) do
		if C_Spell.GetSpellName(id) == spell and IsKnownID(id) then
			ranks[#ranks + 1] = rank
		end
	end
	return ranks
end

-- Mind Control can leave the game answering "not learned" by name for spells you have (20 Dec 2026). So a ranked
-- heal also counts as known when any of its ranks is, and once seen it stays known until /reload: these spells are
-- all trained, not talents, so they can't be lost.
do -- its own block: the file is at Lua's limit of 200 local names
	local knownByName = ns.Knows
	local seenKnown = {}
	function ns.Knows(spell)
		if seenKnown[spell] then
			return true
		end
		local known = knownByName(spell)
		if RANK_IDS[spell] then
			known = known or #KnownRanks(spell) > 0
			seenKnown[spell] = known or nil
		end
		return known
	end
end

-- What a click casts on a tier: "Flash Heal(Rank 4)", or the plain name for High and for spells without ranks.
local function RankedSpell(spell, tier)
	if not spell or tier == "HIGH" then
		return spell
	end
	local ranks = KnownRanks(spell)
	if #ranks < 2 then
		return spell
	end
	local low, mid, top = math.ceil(#ranks / 4), math.ceil(#ranks / 2), #ranks
	local index = (tier == "LOW" and low) or (tier == "LOWPLUS" and math.ceil((low + mid) / 2))
		or (tier == "MIDPLUS" and math.ceil((mid + top) / 2)) or mid
	return ("%s(Rank %d)"):format(spell, ranks[index])
end
ns.RankedSpell = RankedSpell

local function CurrentTier()
	local tier = ns.Get(ns.ClickKey("healRank", pvpApplied))
	return TIER_LABELS[tier] and tier or "HIGH"
end

-- Each button keeps every tier's spell in "hm-<TIER>-<attribute>"; the selector copies the chosen tier's into the
-- live attributes in a secure snippet, so switching works in combat too.
local rankControl = CreateFrame("Frame", nil, grid, "SecureHandlerAttributeTemplate")
rankControl:SetAttribute("na", #CLICKS)
for i, click in ipairs(CLICKS) do
	rankControl:SetAttribute("a" .. i, click.spell)
end
rankControl:SetAttribute("_onattributechanged", [=[
	if name ~= "tier" or not value then
		return
	end
	for i = 1, self:GetAttribute("nb") or 0 do
		local button = self:GetFrameRef("b" .. i)
		for j = 1, self:GetAttribute("na") do
			local attribute = self:GetAttribute("a" .. j)
			button:SetAttribute(attribute, button:GetAttribute("hm-" .. value .. "-" .. attribute))
		end
	end
]=])

local PaintRanks
local announcedPvp = false -- the set chat last named, so it speaks only when the set changes

local function ApplySpells()
	-- While you control someone else's mind the spell list isn't yours; the buttons keep what they had.
	if UnitIsPossessed and UnitIsPossessed("pet") == true then
		return
	end
	local pvp = ns.PvpClicksOn()
	if #buttons > 0 then
		if pvp ~= announcedPvp then
			print(pvp and ("Holy Moly: PvP clicks on (%s)."):format(ns.PvpClicksWhen()) or "Holy Moly: PvE clicks on.")
		end
		announcedPvp = pvp
	end
	pvpApplied = pvp
	local tier = CurrentTier()
	for _, click in ipairs(CLICKS) do
		local actionType, spell = ClickAction(ns.Get(ns.ClickKey(click.key, pvp)))
		click.action = actionType
		click.text = (actionType == "target" and "Target") or (actionType == "macro" and "Tell them to come close")
			or spell
		click.ranked = {}
		for _, t in ipairs(TIERS) do
			click.ranked[t] = actionType == "spell" and RankedSpell(spell, t) or spell
		end
		for _, button in ipairs(buttons) do
			local macro = actionType == "macro" and ComeCloseMacro(button.unit) or nil
			button:SetAttribute(click.type, (actionType ~= "macro" or macro) and actionType or nil)
			for _, t in ipairs(TIERS) do
				button:SetAttribute("hm-" .. t .. "-" .. click.spell, click.ranked[t])
			end
			button:SetAttribute(click.spell, click.ranked[tier])
			button:SetAttribute(click.macrotext, macro)
		end
	end
	rankControl:SetAttribute("tier", tier)
	PaintRanks() -- each set keeps its own level
end

-- The selector: five buttons in a row above the heal buttons, each in its level's colour. A click switches in combat
-- too (secure snippet); the choice is saved after the click and the lit button follows it. Like the heal buttons, it
-- shows only in a party or raid; the game shows and hides it, also in combat.
local rankBar = CreateFrame("Frame", nil, grid)
rankBar:SetPoint("BOTTOMLEFT", grid, "TOPLEFT", 0, 2)
rankBar:SetHeight(HANDLE_HEIGHT + 2)
RegisterStateDriver(rankBar, "visibility", "[group] show; hide")
local rankButtons = {}

-- The chosen level: its colour bright and a white label. The others: their colour dimmed, the label in that colour.
function PaintRanks()
	local tier = CurrentTier()
	for _, button in ipairs(rankButtons) do
		local on = button.tier == tier
		local color = TIER_COLORS[button.tier]
		button.mark:SetAlpha(on and 0.85 or 0.22)
		if button.badge then
			pcall(button.badge.SetDesaturated, button.badge, not on)
			button.badge:SetAlpha(on and 1 or 0.6)
		end
		if on then
			button.label:SetTextColor(1, 1, 1)
		else
			button.label:SetTextColor(color[1], color[2], color[3])
		end
	end
end

local function RankTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText("Spell ranks: " .. TIER_LABELS[self.tier] .. (pvpApplied and " (PvP clicks)" or ""))
	GameTooltip:AddLine("Lower ranks cost less mana. Switches in combat too.", 1, 1, 1, true)
	local shown = {}
	for _, click in ipairs(CLICKS) do
		local spell = click.action == "spell" and click.text
		if spell and not shown[spell] then
			shown[spell] = true
			GameTooltip:AddDoubleLine(spell, click.ranked and click.ranked[self.tier] ~= spell
				and click.ranked[self.tier]:match("%((.-)%)") or "Top rank", 0.6, 0.8, 1, 1, 1, 1)
		end
	end
	GameTooltip:Show()
end

local function SizeRankBar()
	local width = PARTY_COLUMNS * ButtonWidth() + (PARTY_COLUMNS - 1) * GAP
	rankBar:SetWidth(width)
	local each = (width - (#TIERS - 1) * GAP) / #TIERS
	for i, button in ipairs(rankButtons) do
		button:ClearAllPoints()
		button:SetSize(each, HANDLE_HEIGHT + 2)
		button:SetPoint("LEFT", (i - 1) * (each + GAP), 0)
	end
end

for i, tier in ipairs(TIERS) do
	local button = CreateFrame("Button", nil, rankBar, "SecureHandlerClickTemplate")
	button.tier = tier
	button:SetAttribute("tier", tier)
	button:SetFrameRef("control", rankControl)
	button:SetAttribute("_onclick", [=[
		self:GetFrameRef("control"):SetAttribute("tier", self:GetAttribute("tier"))
	]=])
	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.55)
	button.mark = button:CreateTexture(nil, "BORDER")
	button.mark:SetAllPoints()
	button.mark:SetColorTexture(TIER_COLORS[tier][1], TIER_COLORS[tier][2], TIER_COLORS[tier][3], 1)
	button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.label:SetText(TIER_LABELS[tier])
	local badgeFile = BadgeFile(TIER_BADGES[tier])
	if badgeFile then
		-- The badge and the label together in the middle: the label moves right by half the badge.
		button.label:SetPoint("CENTER", (TIER_BADGE_SIZE + 2) / 2, 0)
		button.badge = button:CreateTexture(nil, "OVERLAY")
		button.badge:SetSize(TIER_BADGE_SIZE, TIER_BADGE_SIZE)
		button.badge:SetPoint("RIGHT", button.label, "LEFT", -2, 0)
		button.badge:SetTexture(badgeFile)
	else
		button.label:SetPoint("CENTER")
	end
	button:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
	button:HookScript("OnClick", function(self)
		HolyMolyDB.settings[ns.ClickKey("healRank", pvpApplied)] = self.tier
		PaintRanks()
		if GameTooltip:IsOwned(self) then
			RankTooltip(self)
		end
	end)
	button:SetScript("OnEnter", RankTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)
	rankButtons[i] = button
end
SizeRankBar()

-- Prints what each click is set to, read back from a button's secure attributes, and starts the cast check.
function ns.CheckHealButtons()
	local button = buttons[1]
	if not button then
		print("Holy Moly: the heal buttons aren't built yet (they are made out of combat).")
		return
	end
	print(("Holy Moly check: %s clicks (PvP clicks: %s)."):format(pvpApplied and "PvP" or "PvE", ns.PvpClicksWhen()))
	for _, click in ipairs(CLICKS) do
		local actionType = button:GetAttribute(click.type)
		local spell = button:GetAttribute(click.spell)
		local detail = actionType == "spell" and (tostring(spell) .. (spell and ns.Knows(spell) and "" or " (not known!)"))
			or click.action == "macro" and (click.text .. ", for example: " .. tostring(
				(buttons[2] and buttons[2]:GetAttribute(click.macrotext)) or "(nobody else in your group)"))
			or tostring(actionType)
		print(("Holy Moly check: %s = %s"):format(click.label, detail))
	end
	checkUntil = GetTime() + CHECK_SECONDS
	print("Holy Moly check: for the next minute, each heal-button click prints the spell it cast.")
end

-- The player's last cast, from UNIT_SPELLCAST_SENT, which comes in the same moment as the click that cast it.
local sentTarget, sentSpellID, sentTime = nil, nil, 0
local checkFrame = CreateFrame("Frame")
checkFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
checkFrame:SetScript("OnEvent", function(_, _, _, target, _, spellID)
	sentTarget, sentSpellID, sentTime = target, spellID, GetTime()
end)

function ReportClick(press, clickTime)
	local click = ClickFor(press)
	if not click then
		print(("Holy Moly check: %s is not a heal-button click; it casts nothing."):format(press))
		return
	end
	local label = click.label
	if click.action == "macro" then
		print(("Holy Moly check: %s sends the come-close line."):format(label))
	elseif sentTime < clickTime then
		print(("Holy Moly check: %s cast nothing (not ready, out of range, no mana or not known)."):format(label))
	elseif issecretvalue(sentTarget) or issecretvalue(sentSpellID) then
		print(("Holy Moly check: %s cast a spell the game keeps hidden right now."):format(label))
	else
		local rank = C_Spell.GetSpellSubtext(sentSpellID)
		print(("Holy Moly check: %s cast %s%s (spell %d) on %s."):format(label, C_Spell.GetSpellName(sentSpellID) or "?",
			rank and rank ~= "" and (" " .. rank) or "", sentSpellID, sentTarget or "?"))
	end
end

-- /holy tank: marks your target as the tank, or unmarks them. The mark is kept by GUID until /holy tank clear.
function ns.ToggleTank()
	if not UnitExists("target") or not UnitIsPlayer("target") then
		print("Holy Moly: target the tank first, then type /holy tank.")
		return
	end
	local guid = UnitGUID("target")
	if guid == nil or issecretvalue(guid) then
		print("Holy Moly: the game hides who your target is right now; try again out of combat.")
		return
	end
	local name = UnitName("target")
	name = (name and not issecretvalue(name)) and name or "your target"
	if HolyMolyDB.tanks[guid] then
		HolyMolyDB.tanks[guid] = nil
		print("Holy Moly: " .. name .. " is no longer marked as tank.")
	else
		HolyMolyDB.tanks[guid] = name
		print("Holy Moly: " .. name .. " is marked as tank.")
	end
	QueueUpdate()
end

function ns.ClearTanks()
	wipe(HolyMolyDB.tanks)
	print("Holy Moly: tank marks cleared.")
	QueueUpdate()
end

local partyButtons = {}
local raidButtons = {}
local lastLayout, lastRaidLayout
local GROUP_GAP = 0.5 -- extra space, in rows, between your own group and the other groups

-- A raid member's group (1-8), or nil when the game doesn't say or keeps it secret.
local function Subgroup(index)
	local ok, _, _, group = pcall(GetRaidRosterInfo, index)
	if ok and group ~= nil and not issecretvalue(group) then
		return group
	end
end

-- A small raid (up to SMALL_RAID people, a 10-man; battlegrounds below): by role instead of by group. Each tank alone and full width on
-- its own row, then the healers two by two, then everyone else two by two, with a small gap between the parts.
-- Healer means the game's HEALER role, and you always count as one (you're the Priest running this). Anyone
-- without a role, or with a role the game keeps secret, goes with the damage dealers.
local SMALL_RAID = 10
local SMALL_COLUMNS = 2
local ROLE_GAP = 0.25

local function IsHealer(button)
	local ok, isMe = pcall(UnitIsUnit, button.unit, "player")
	if ok and not issecretvalue(isMe) and isMe then
		return true
	end
	if UnitGroupRolesAssigned then
		local role = UnitGroupRolesAssigned(button.unit)
		return not issecretvalue(role) and role == "HEALER"
	end
	return false
end

local function LayoutSmallRaid(present)
	local tanks, healers, others = {}, {}, {}
	for _, button in ipairs(present) do
		local okTank, tank = pcall(IsTank, button.unit)
		if okTank and tank then
			tanks[#tanks + 1] = button
		elseif IsHealer(button) then
			healers[#healers + 1] = button
		else
			others[#others + 1] = button
		end
	end
	local key = "small:"
	for _, part in ipairs({ tanks, healers, others }) do
		for _, button in ipairs(part) do
			key = key .. button.unit .. ","
		end
		key = key .. ";"
	end
	if key == lastRaidLayout then
		return
	end
	lastRaidLayout = key
	local full = SMALL_COLUMNS * ButtonWidth() + (SMALL_COLUMNS - 1) * GAP
	local row = 0
	for _, button in ipairs(tanks) do
		Place(button, 0, row, full)
		row = row + 1
	end
	for _, part in ipairs({ healers, others }) do
		if #part > 0 then
			if row > 0 then
				row = row + ROLE_GAP
			end
			for i, button in ipairs(part) do
				Place(button, (i - 1) % SMALL_COLUMNS, row + math.floor((i - 1) / SMALL_COLUMNS))
			end
			row = row + math.ceil(#part / SMALL_COLUMNS)
		end
	end
	local slot = 0
	for _, button in ipairs(raidButtons) do
		if not UnitExists(button.unit) then
			Place(button, slot % SMALL_COLUMNS, row + math.floor(slot / SMALL_COLUMNS))
			slot = slot + 1
		end
	end
end

-- The two raid layouts share a block, so the battleground one adds no local to this file, which is at Lua's limit
-- of 200 locals in one chunk.
local LayoutRaid
do
	-- A battleground of up to MID_BATTLEGROUND people: as wide as the spell-rank row, so it stays clear of what sits
	-- beside the grid, and ordered for the fight instead of by group (the game fills battleground groups as people
	-- join). Up to SMALL_RAID (Warsong Gulch's 10) two by two, above that (Arathi Basin's and Darkspear Islands' 15)
	-- three narrower buttons to a row, but not under MIN_WIDTH, so the names stay readable. First the
	-- front line: whoever you marked with /holy tank (your flag carrier, say), warriors and rogues, then paladins,
	-- shamans and druids, who often fight in melee. A small gap, then the back line: hunters, mages, warlocks, priests
	-- and anyone the game gives the healer role, with you last.
	local BG_ORDER = { WARRIOR = 1, ROGUE = 2, PALADIN = 3, SHAMAN = 4, DRUID = 5, HUNTER = 6, MAGE = 7, WARLOCK = 8,
		PRIEST = 9 }
	local FRONT_LINE = 5 -- ranks up to this one are the front line
	local MID_BATTLEGROUND, MID_COLUMNS, MIN_WIDTH = 15, 3, 100
	local function BattlegroundRank(unit)
		local ok, isMe = pcall(UnitIsUnit, unit, "player")
		if ok and not issecretvalue(isMe) and isMe then
			return 99
		end
		local okTank, tank = pcall(IsTank, unit)
		if okTank and tank then
			return 0
		end
		if UnitGroupRolesAssigned then
			local role = UnitGroupRolesAssigned(unit)
			if not issecretvalue(role) and role == "HEALER" then
				return 10
			end
		end
		local okClass, _, classFile = pcall(UnitClass, unit)
		if okClass and classFile and not issecretvalue(classFile) and BG_ORDER[classFile] then
			return BG_ORDER[classFile]
		end
		return FRONT_LINE + 1 -- class unknown: with the back line
	end

	-- Columns and button width by the battleground's size, not only by who is in it, so the grid doesn't change shape
	-- as people join and leave. Without a usable size from the game, the head count decides.
	local function BattlegroundColumns(count)
		local ok, _, _, _, _, size = pcall(GetInstanceInfo)
		if ok and type(size) == "number" and not issecretvalue(size) and size <= MID_BATTLEGROUND then
			count = math.max(count, size)
		end
		if count <= SMALL_RAID then
			return SMALL_COLUMNS, ButtonWidth()
		end
		local full = SMALL_COLUMNS * ButtonWidth() + (SMALL_COLUMNS - 1) * GAP
		local width = math.floor((full - (MID_COLUMNS - 1) * GAP) / MID_COLUMNS)
		return MID_COLUMNS, math.min(ButtonWidth(), math.max(MIN_WIDTH, width))
	end

	local function LayoutBattleground()
		local people = {}
		for i, button in ipairs(raidButtons) do
			if UnitExists(button.unit) then
				people[#people + 1] = { button = button, rank = BattlegroundRank(button.unit), index = i }
			end
		end
		table.sort(people, function(a, b)
			if a.rank ~= b.rank then
				return a.rank < b.rank
			end
			return a.index < b.index
		end)
		local front, back = {}, {}
		for _, person in ipairs(people) do
			table.insert(person.rank <= FRONT_LINE and front or back, person.button)
		end
		local columns, width = BattlegroundColumns(#people)
		local key = "bg" .. columns .. ":"
		for _, part in ipairs({ front, back }) do
			for _, button in ipairs(part) do
				key = key .. button.unit .. ","
			end
			key = key .. ";"
		end
		if key == lastRaidLayout then
			return
		end
		lastRaidLayout = key
		local row = 0
		for _, part in ipairs({ front, back }) do
			if #part > 0 then
				if row > 0 then
					row = row + GROUP_GAP
				end
				for i, button in ipairs(part) do
					Place(button, (i - 1) % columns, row + math.floor((i - 1) / columns), width)
				end
				row = row + math.ceil(#part / columns)
			end
		end
		local slot = 0
		for _, button in ipairs(raidButtons) do
			if not UnitExists(button.unit) then
				Place(button, slot % columns, row + math.floor(slot / columns), width)
				slot = slot + 1
			end
		end
	end

	-- The raid layout (over SMALL_RAID people: a 20- or 40-man, and a battleground over MID_BATTLEGROUND): the tanks
	-- first (the game's tank role, the raid's main tanks and your /holy tank marks), five to a row; a small gap, then
	-- one row per group with your own group first, a small gap and the other groups in order, so the tanks and your
	-- group come first and you still see everyone. A tank's button moves to the tank row, out of their group's row.
	-- Runs out of combat like the party layout; a group change during a fight waits for its end. If the game names
	-- no groups, the buttons keep their order by raid number.
	function LayoutRaid()
		if InCombatLockdown() or #raidButtons == 0 or not IsInRaid() then
			return
		end
		local present = {}
		for _, button in ipairs(raidButtons) do
			if UnitExists(button.unit) then
				present[#present + 1] = button
			end
		end
		local _, instanceKind = IsInInstance()
		if instanceKind == "pvp" and #present <= MID_BATTLEGROUND then
			LayoutBattleground()
			return
		elseif #present <= SMALL_RAID then
			LayoutSmallRaid(present)
			return
		end
		local mine
		local groups, tanks = {}, {}
		for i, button in ipairs(raidButtons) do
			if UnitExists(button.unit) then
				local group = Subgroup(i)
				if not group then
					return
				end
				local okTank, tank = pcall(IsTank, button.unit)
				if okTank and tank then
					tanks[#tanks + 1] = button
				else
					groups[group] = groups[group] or {}
					table.insert(groups[group], button)
				end
				if not mine then
					local ok, isMe = pcall(UnitIsUnit, button.unit, "player")
					if ok and not issecretvalue(isMe) and isMe then
						mine = group
					end
				end
			end
		end
		if mine and not groups[mine] then
			mine = nil -- you are a tank yourself: your group has no row of its own first
		end
		local order = {}
		if mine then
			order[1] = mine
		end
		for group = 1, 8 do
			if groups[group] and group ~= mine then
				order[#order + 1] = group
			end
		end
		local key = "t:"
		for _, button in ipairs(tanks) do
			key = key .. button.unit .. ","
		end
		key = key .. ";"
		for _, group in ipairs(order) do
			key = key .. group .. ":"
			for _, button in ipairs(groups[group]) do
				key = key .. button.unit .. ","
			end
			key = key .. ";"
		end
		if key == lastRaidLayout then
			return
		end
		lastRaidLayout = key
		local row = 0
		for i, button in ipairs(tanks) do
			Place(button, (i - 1) % RAID_COLUMNS, math.floor((i - 1) / RAID_COLUMNS))
		end
		if #tanks > 0 then
			row = math.ceil(#tanks / RAID_COLUMNS) + GROUP_GAP
		end
		for n, group in ipairs(order) do
			for i, button in ipairs(groups[group]) do
				Place(button, (i - 1) % RAID_COLUMNS, row + math.floor((i - 1) / RAID_COLUMNS))
			end
			row = row + math.ceil(#groups[group] / RAID_COLUMNS)
			if n == 1 and mine then
				row = row + GROUP_GAP
			end
		end
		-- Buttons of people not in the raid are hidden by the game; park them after the others.
		local slot = 0
		for _, button in ipairs(raidButtons) do
			if not UnitExists(button.unit) then
				Place(button, slot % RAID_COLUMNS, row + math.floor(slot / RAID_COLUMNS))
				slot = slot + 1
			end
		end
	end
end

-- The party layout: the tank alone and full width on the first row, everyone else two by two under them; with no
-- tank known, all two by two. Secure buttons can't move in combat, so this runs out of combat (on roster and role
-- changes, and after a fight); a change during a fight waits for its end.
function LayoutParty()
	pcall(LayoutRaid)
	if InCombatLockdown() or #partyButtons == 0 then
		return
	end
	local present, tank = {}, nil
	for _, button in ipairs(partyButtons) do
		if UnitExists(button.unit) then
			local ok, isTank = pcall(IsTank, button.unit)
			if ok and isTank and not tank then
				tank = button
			else
				present[#present + 1] = button
			end
		end
	end
	local key = (tank and tank.unit or "-")
	for _, button in ipairs(present) do
		key = key .. "," .. button.unit
	end
	if key == lastLayout then
		return
	end
	lastLayout = key
	local row = 0
	if tank then
		Place(tank, 0, 0, PARTY_COLUMNS * ButtonWidth() + (PARTY_COLUMNS - 1) * GAP)
		row = 1
	end
	for i, button in ipairs(present) do
		Place(button, (i - 1) % PARTY_COLUMNS, row + math.floor((i - 1) / PARTY_COLUMNS))
	end
	-- Buttons of people not in the group are hidden by the game; park them after the others.
	local slot = #present
	for _, button in ipairs(partyButtons) do
		if not UnitExists(button.unit) then
			Place(button, slot % PARTY_COLUMNS, row + math.floor(slot / PARTY_COLUMNS))
			slot = slot + 1
		end
	end
end

-- One set of buttons for a party and one for a raid; the game shows the right one, also in combat.
local function Build()
	local party = CreateFrame("Frame", nil, grid)
	party:SetPoint("TOPLEFT", 0, -HANDLE_HEIGHT)
	party:SetSize(1, 1)
	RegisterStateDriver(party, "visibility", "[group:raid] hide; [group:party] show; hide")
	CreateUnitButton(party, "player", 1, PARTY_COLUMNS)
	partyButtons[1] = buttons[#buttons]
	for i = 1, 4 do
		CreateUnitButton(party, "party" .. i, i + 1, PARTY_COLUMNS)
		partyButtons[i + 1] = buttons[#buttons]
	end

	local raid = CreateFrame("Frame", nil, grid)
	raid:SetPoint("TOPLEFT", 0, -HANDLE_HEIGHT)
	raid:SetSize(1, 1)
	RegisterStateDriver(raid, "visibility", "[group:raid] show; hide")
	for i = 1, 40 do
		CreateUnitButton(raid, "raid" .. i, i, RAID_COLUMNS)
		raidButtons[i] = buttons[#buttons]
	end

	for i, button in ipairs(buttons) do
		rankControl:SetFrameRef("b" .. i, button)
	end
	rankControl:SetAttribute("nb", #buttons)
	ApplySpells()
	PaintRanks()
	LayoutParty()
	QueueUpdate()
end

-- The preview: a sample party drawn with the current bar style, width, size and low-health threshold, for choosing a
-- style and for screenshots. Made of plain frames with made-up people and plain numbers, so it never touches the real
-- group. The settings' Preview button shows it beside the settings until they close; /holy preview shows it where the
-- heal buttons sit until /holy preview again. Its icon drags it (not saved).
-- mana: the share of a made-up 4,000 mana, for the mana line (mana users only).
local SAMPLE = {
	{ name = "Ironhide", class = "WARRIOR", health = 0.58, max = 5200, tank = true, soul = 9, renew = 12 },
	{ name = "Lumina", class = "PRIEST", health = 1, max = 3100, healer = true, mana = 0.64, far = true },
	{ name = "Quickstep", class = "ROGUE", health = 0.22, max = 2800, renew = 6,
		debuffs = { { "Magic", "Interface\\Icons\\Spell_Frost_FrostNova" } } },
	{ name = "Emberly", class = "MAGE", health = 0.81, max = 2600, mana = 0.12,
		debuffs = { { "Disease", "Interface\\Icons\\Spell_Shadow_CallofBone" },
			{ "Magic", "Interface\\Icons\\Spell_Shadow_ShadowWordPain" } } },
	{ name = "Thornwood", class = "DRUID", health = 0, max = 3300 },
}
-- The 10-man preview: two tanks, two healers and six damage dealers, laid out like a small raid (see LayoutSmallRaid).
local SAMPLE_10 = {
	{ name = "Ironhide", class = "WARRIOR", health = 0.58, max = 5200, tank = true, soul = 9, renew = 12 },
	{ name = "Grumbar", class = "WARRIOR", health = 0.92, max = 4900, tank = true },
	{ name = "Lumina", class = "PRIEST", health = 1, max = 3100, healer = true, mana = 0.64 },
	{ name = "Mossbeard", class = "DRUID", health = 0.74, max = 3300, healer = true, mana = 0.81, far = true },
	{ name = "Quickstep", class = "ROGUE", health = 0.22, max = 2800, renew = 6,
		debuffs = { { "Magic", "Interface\\Icons\\Spell_Frost_FrostNova" } } },
	{ name = "Emberly", class = "MAGE", health = 0.81, max = 2600, mana = 0.12,
		debuffs = { { "Disease", "Interface\\Icons\\Spell_Shadow_CallofBone" } } },
	{ name = "Vexis", class = "WARLOCK", health = 0.65, max = 2900, mana = 0.55 },
	{ name = "Swiftshot", class = "HUNTER", health = 1, max = 3000, mana = 0.9 },
	{ name = "Frostia", class = "MAGE", health = 0.47, max = 2500, mana = 0.33 },
	{ name = "Thornwood", class = "ROGUE", health = 0, max = 2700 },
}
-- The 20- and 40-man previews: a made-up raid in groups of five, laid out like LayoutRaid. "T" marks a tank, "H" a
-- healer, "M" you (Lumina, in group 2, so the preview shows your group moved up under the tanks). A function on ns,
-- not a local: this file is at Lua's limit of 200 locals in one chunk.
function ns.RaidSample(size)
	local roster = {
		"Ironhide WARRIOR T", "Bramble DRUID H", "Quickstep ROGUE", "Emberly MAGE", "Vexis WARLOCK",
		"Lumina PRIEST M", "Swiftshot HUNTER", "Frostia MAGE", "Knuckles ROGUE", "Stormcall SHAMAN H",
		"Grumbar WARRIOR T", "Halvard PRIEST H", "Shadowfen WARLOCK", "Kestrel HUNTER", "Brakka WARRIOR",
		"Moonsong DRUID", "Pyra MAGE", "Nettle ROGUE", "Gloomwick WARLOCK", "Tidecaller SHAMAN H",
		"Oakhorn DRUID T", "Seraphine PRIEST H", "Cinderfall MAGE", "Razorback WARRIOR", "Mirelle HUNTER",
		"Grimtusk WARRIOR", "Ashveil WARLOCK", "Whisper ROGUE", "Glacia MAGE", "Earthsong SHAMAN H",
		"Dawnmend PRIEST H", "Fennick HUNTER", "Skarn WARRIOR", "Hexley WARLOCK", "Vireo ROGUE",
		"Sunfire MAGE", "Thistle DRUID H", "Morrigan PRIEST", "Bonecrush WARRIOR", "Quill ROGUE",
	}
	local healths = { 1, 0.92, 0.58, 0.81, 0.74, 1, 0.65, 0.88, 0.47, 1, 0.22, 0.95, 0.7, 1, 0.84, 0.36, 1, 0.9 }
	local list = {}
	for i = 1, math.min(size, #roster) do
		local name, class, mark = roster[i]:match("^(%S+) (%S+) ?(%S*)$")
		local person = { name = name, class = class, group = math.ceil(i / 5), max = 2500 + (i * 137) % 2800,
			health = healths[(i - 1) % #healths + 1], tank = mark == "T", healer = mark == "H" or mark == "M", me = mark == "M" }
		if class ~= "WARRIOR" and class ~= "ROGUE" then
			person.mana = ({ 0.64, 0.81, 0.12, 0.55, 0.9, 0.33 })[i % 6 + 1]
		end
		if person.tank then
			person.max = 5200 - i * 10
		end
		list[i] = person
	end
	list[1].soul, list[1].renew = 9, 12
	list[3].renew = 6
	list[3].debuffs = { { "Magic", "Interface\\Icons\\Spell_Frost_FrostNova" } }
	list[4].debuffs = { { "Disease", "Interface\\Icons\\Spell_Shadow_CallofBone" } }
	list[9].health = 0
	list[size == 40 and 27 or 17].health = 0
	list[size == 40 and 33 or 18].debuffs = { { "Curse", "Interface\\Icons\\Spell_Shadow_GatherShadows" } }
	return list
end
local previewSize = 5

-- The preview draws the debuff colors itself; the game's own table where it has one.
local PREVIEW_DEBUFF_COLORS = {
	Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
}
local function DebuffColor(dispelType)
	local color = DebuffTypeColor and DebuffTypeColor[dispelType]
	if color then
		return color.r, color.g, color.b
	end
	return unpack(PREVIEW_DEBUFF_COLORS[dispelType])
end

-- The preview's copy of the debuff glow and icons: plain textures colored here, since the sample people have no
-- real auras. Made the first time a sample button needs them.
local function PreviewDebuffs(button, debuffs)
	if not button.previewGlow then
		local holder = GlowHolder(button)
		button.previewGlow = holder:CreateTexture(nil, "OVERLAY")
		SetGlowLook(button.previewGlow)
		local row = CreateFrame("Frame", nil, button)
		PlaceDebuffIcons(row, button)
		row:SetSize(DEBUFF_ICONS * (DEBUFF_ICON_SIZE + 2), DEBUFF_ICON_SIZE)
		button.previewIcons = {}
		for i = 1, DEBUFF_ICONS do
			local icon = row:CreateTexture(nil, "ARTWORK")
			icon:SetSize(DEBUFF_ICON_SIZE, DEBUFF_ICON_SIZE)
			icon:SetPoint("TOPRIGHT", -(i - 1) * (DEBUFF_ICON_SIZE + 2), 0)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			local border = row:CreateTexture(nil, "OVERLAY")
			border:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
			border:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
			border:SetPoint("TOPLEFT", icon, -1, 1)
			border:SetPoint("BOTTOMRIGHT", icon, 1, -1)
			button.previewIcons[i] = { icon = icon, border = border }
		end
	end
	debuffs = ns.Get("healGridDebuffs") and debuffs or {}
	button.previewGlow:SetShown(debuffs[1] ~= nil)
	if debuffs[1] then
		button.previewGlow:SetVertexColor(DebuffColor(debuffs[1][1]))
	end
	for i, slot in ipairs(button.previewIcons) do
		local debuff = debuffs[i]
		slot.icon:SetShown(debuff ~= nil)
		slot.border:SetShown(debuff ~= nil)
		if debuff then
			slot.icon:SetTexture(debuff[2])
			slot.border:SetVertexColor(DebuffColor(debuff[1]))
		end
	end
end
local FLASH_EVERY = 2.5 -- seconds between the preview's gold flashes on the low one

local preview = CreateFrame("Frame", "HolyMolyHealGridPreview", UIParent)
preview:SetFrameStrata("FULLSCREEN_DIALOG")
preview:SetClampedToScreen(true)
preview:SetMovable(true)
preview:Hide()
local previewButtons = {}
local previewFromSettings = false
-- The sample buttons sit under the drag icon, like the real ones.
local previewParty = CreateFrame("Frame", nil, preview)
previewParty:SetPoint("TOPLEFT", 0, -HANDLE_HEIGHT)
previewParty:SetSize(1, 1)

local previewHandle = CreateFrame("Frame", nil, preview)
previewHandle:SetPoint("TOPLEFT")
previewHandle:SetSize(HANDLE_HEIGHT, HANDLE_HEIGHT)
previewHandle:EnableMouse(true)
previewHandle:RegisterForDrag("LeftButton")
local previewIcon = previewHandle:CreateTexture(nil, "OVERLAY")
previewIcon:SetAllPoints()
previewIcon:SetTexture("Interface\\AddOns\\HolyMoly\\Media\\Icon")
previewHandle:SetScript("OnDragStart", function()
	preview:StartMoving()
end)
previewHandle:SetScript("OnDragStop", function()
	preview:StopMovingOrSizing()
end)

local function FillPreviewButton(button, sample)
	ApplyStyle(button)
	SetClass(button, sample.class)
	button.name:SetText(sample.name)
	local current = sample.max * sample.health
	button.health:SetMinMaxValues(0, sample.max)
	button.health:SetValue(current)
	local low = sample.health > 0 and sample.health * 100 < ns.Get("healGridPercent")
	if sample.health == 0 then
		PlaceHealth(button, false)
		button.hpNow:SetText("Dead")
		button.hpNow:SetAlpha(1)
		button.hp:SetText("")
		button.hp:SetAlpha(0)
		button.spark:SetAlpha(0)
		button.content:SetAlpha(FADED_ALPHA)
	else
		local missing = sample.max - current
		PlaceHealth(button, true)
		button.hpNow:SetText(missing > 0 and AbbreviateLargeNumbers(math.floor(current + 0.5)) or "")
		button.hpNow:SetAlpha(missing > 0 and 1 or 0)
		button.hp:SetText(missing > 0 and ("-" .. AbbreviateLargeNumbers(math.floor(missing + 0.5))) or "")
		button.hp:SetAlpha(missing > 0 and 1 or 0)
		button.spark:SetAlpha(missing > 0 and 1 or 0)
		button.content:SetAlpha(low and 1 or FADED_ALPHA)
	end
	button.low:SetAlpha(low and 1 or 0)
	button.tank:SetAlpha(sample.tank and 1 or 0)
	SetRoleIcon(button, (sample.tank and "TANK") or (sample.healer and "HEALER") or "DAMAGER")
	local hasMana = sample.mana ~= nil and sample.health > 0
	PlaceName(button, hasMana)
	if hasMana then
		SetManaText(button, ("%d%% · %s"):format(math.floor(sample.mana * 100 + 0.5),
			AbbreviateLargeNumbers(math.floor(4000 * sample.mana + 0.5))))
		local lowMana = sample.mana * 100 < ns.Get("lowManaPercent")
		button.mana:SetAlpha(lowMana and 0 or 1)
		button.manaLow:SetAlpha(lowMana and 1 or 0)
	else
		button.mana:SetAlpha(0)
		button.manaLow:SetAlpha(0)
	end
	button.far:SetAlpha((sample.far and ns.Get("healGridRange")) and FAR_ALPHA or 0)
	for _, timer in ipairs({ { button.soul, sample.soul }, { button.renew, sample.renew } }) do
		local icon, left = timer[1], timer[2]
		if left then
			icon.cooldown:SetCooldown(GetTime() - (15 - left), 15)
			icon:SetAlpha(1)
		else
			icon.cooldown:Clear()
			icon:SetAlpha(0)
		end
	end
	PreviewDebuffs(button, sample.debuffs or {})
end

-- Lays the sample out like the real buttons: a party has the tank alone on the first row and everyone else two by
-- two; the 10-man has each tank on its own row, then the healers and the damage dealers two by two; the 20- and
-- 40-man have the tanks five to a row, then your group, then the other groups, a row each.
local function LayoutPreview()
	preview:SetScale(ns.Get("healGridScale"))
	if previewSize > 10 then
		local people = ns.RaidSample(previewSize)
		local tanks, groups, mine = {}, {}, nil
		for _, person in ipairs(people) do
			if person.tank then
				tanks[#tanks + 1] = person
			else
				groups[person.group] = groups[person.group] or {}
				table.insert(groups[person.group], person)
				if person.me then
					mine = person.group
				end
			end
		end
		local order = { mine }
		for group = 1, 8 do
			if groups[group] and group ~= mine then
				order[#order + 1] = group
			end
		end
		local n = 0
		local function Put(person, column, row)
			n = n + 1
			local button = previewButtons[n]
			if not button then
				button = CreateFrame("Frame", nil, previewParty)
				BuildLook(button)
				previewButtons[n] = button
			end
			Place(button, column, row)
			button:Show()
			FillPreviewButton(button, person)
		end
		for i, person in ipairs(tanks) do
			Put(person, (i - 1) % RAID_COLUMNS, math.floor((i - 1) / RAID_COLUMNS))
		end
		local row = #tanks > 0 and math.ceil(#tanks / RAID_COLUMNS) + GROUP_GAP or 0
		for k, group in ipairs(order) do
			for i, person in ipairs(groups[group]) do
				Put(person, (i - 1) % RAID_COLUMNS, row + math.floor((i - 1) / RAID_COLUMNS))
			end
			row = row + math.ceil(#groups[group] / RAID_COLUMNS)
			if k == 1 then
				row = row + GROUP_GAP
			end
		end
		for i = n + 1, #previewButtons do
			previewButtons[i]:Hide()
		end
		preview:SetSize(RAID_COLUMNS * ButtonWidth() + (RAID_COLUMNS - 1) * GAP, HANDLE_HEIGHT + row * (BUTTON_HEIGHT + GAP))
		return
	end
	local sample = previewSize == 10 and SAMPLE_10 or SAMPLE
	local full = PARTY_COLUMNS * ButtonWidth() + (PARTY_COLUMNS - 1) * GAP
	local row, part, slot = 0, nil, 0
	for i, person in ipairs(sample) do
		local button = previewButtons[i]
		if not button then
			button = CreateFrame("Frame", nil, previewParty)
			BuildLook(button)
			previewButtons[i] = button
		end
		local kind = person.tank and "tank" or (previewSize == 10 and person.healer and "healer") or "other"
		if kind ~= part then
			if part and slot % PARTY_COLUMNS ~= 0 then
				row = row + 1
			end
			if part and previewSize == 10 and kind ~= "tank" then
				row = row + 0.25
			end
			part, slot = kind, 0
		end
		if kind == "tank" then
			Place(button, 0, row, full)
			row = row + 1
		else
			Place(button, slot % PARTY_COLUMNS, row)
			slot = slot + 1
			if slot % PARTY_COLUMNS == 0 then
				row = row + 1
			end
		end
		button:Show()
		FillPreviewButton(button, person)
	end
	for i = #sample + 1, #previewButtons do
		previewButtons[i]:Hide()
	end
	if slot % PARTY_COLUMNS ~= 0 then
		row = row + 1
	end
	preview:SetSize(full, HANDLE_HEIGHT + row * (BUTTON_HEIGHT + GAP))
end

-- Any error while drawing the preview is printed instead of leaving it silently empty.
local function SafeLayoutPreview()
	local ok, err = pcall(LayoutPreview)
	if not ok then
		print("Holy Moly preview error: " .. tostring(err))
	end
	return ok
end

local function RefreshPreview()
	if preview:IsShown() then
		SafeLayoutPreview()
	end
end

-- A gold flash on the low one now and then, so the gilded styles' flash shows too.
local sinceFlash = 0
preview:SetScript("OnUpdate", function(_, elapsed)
	sinceFlash = sinceFlash + elapsed
	if sinceFlash < FLASH_EVERY then
		return
	end
	sinceFlash = 0
	local button = previewButtons[3]
	if button and button.style and button.style.gilded then
		button.flash:Stop()
		button.flash:Play()
	end
end)

local function HidePreview()
	preview:Hide()
	previewFromSettings = false
end

local hookedSettings = false
-- fromSettings: beside the settings window (right of it, or left when there is no room), gone when it closes.
-- Otherwise where the heal buttons sit. size: 5 (a party), 10, 20 or 40 (a raid of that size).
local function ShowPreview(fromSettings, size)
	previewFromSettings = fromSettings
	previewSize = size
	preview:ClearAllPoints()
	local settingsPanel = fromSettings and SettingsPanel
	if settingsPanel and settingsPanel:IsShown() then
		local room = UIParent:GetRight() - (settingsPanel:GetRight() or 0)
		local columns = size > 10 and RAID_COLUMNS or PARTY_COLUMNS
		if room > columns * ButtonWidth() * ns.Get("healGridScale") + 24 then
			preview:SetPoint("TOPLEFT", settingsPanel, "TOPRIGHT", 12, 0)
		else
			preview:SetPoint("TOPRIGHT", settingsPanel, "TOPLEFT", -12, 0)
		end
		if not hookedSettings then
			hookedSettings = true
			settingsPanel:HookScript("OnHide", function()
				if previewFromSettings then
					HidePreview()
				end
			end)
		end
	else
		local point, _, relativePoint, x, y = grid:GetPoint()
		preview:SetPoint(point or "CENTER", UIParent, relativePoint or "CENTER", x or 0, y or 0)
	end
	sinceFlash = FLASH_EVERY - 0.5
	preview:Show()
	preview:Raise()
	if not SafeLayoutPreview() then
		HidePreview()
	end
end

-- The settings' Preview buttons (fromSettings) and /holy preview [10|20|40]: shows the preview of that size, switches
-- to it when another size is showing, or hides it when the same size is showing.
function ns.TogglePreview(fromSettings, size)
	size = (size == 10 or size == 20 or size == 40) and size or 5
	if preview:IsShown() and previewSize == size then
		HidePreview()
	else
		ShowPreview(fromSettings, size)
	end
end

ns.OnSettingChanged("healGridPercent", function(percent)
	lowCurve:ClearPoints()
	lowCurve:AddPoint(0, 1)
	lowCurve:AddPoint(percent / 100, 0)
	fadeCurve:ClearPoints()
	fadeCurve:AddPoint(0, 1)
	fadeCurve:AddPoint(percent / 100, FADED_ALPHA)
	QueueUpdate()
	RefreshPreview()
end)
for _, click in ipairs(CLICKS) do
	for _, pvp in ipairs({ false, true }) do
		ns.OnSettingChanged(ns.ClickKey(click.key, pvp), function()
			OutOfCombat(ApplySpells)
		end)
	end
end
ns.OnSettingChanged("pvpClicks", function()
	OutOfCombat(ApplySpells)
end)
ns.OnSettingChanged("reportChannel", function()
	OutOfCombat(ApplySpells) -- the come-close lines go to that chat
end)
ns.OnSettingChanged("healGridRange", function()
	QueueUpdate()
	RefreshPreview()
end)
-- Range has no reliable event for every client, so the visible buttons ask twice a second while in a group.
local RANGE_EVERY = 0.5
local rangeFrame = CreateFrame("Frame")
local sinceRange = 0
rangeFrame:SetScript("OnUpdate", function(_, elapsed)
	sinceRange = sinceRange + elapsed
	if sinceRange < RANGE_EVERY then
		return
	end
	sinceRange = 0
	if not IsInGroup() then
		return
	end
	for _, button in ipairs(buttons) do
		if button:IsVisible() and not pcall(UpdateRange, button) then
			button.far:SetAlpha(0)
		end
	end
end)
ns.OnSettingChanged("healGridDebuffs", function()
	OutOfCombat(RefreshDebuffs)
	RefreshPreview()
end)
ns.OnSettingChanged("healGrid", function()
	OutOfCombat(function()
		grid:SetShown(ns.Get("healGrid"))
	end)
end)
ns.OnSettingChanged("healGridScale", function()
	OutOfCombat(function()
		grid:SetScale(ns.Get("healGridScale"))
	end)
	RefreshPreview()
end)
-- A new width moves every button to its spot at that width; secure buttons can't be resized in combat, so a change
-- made during a fight waits for its end.
local function Relayout()
	SizeGrid()
	SizeRankBar()
	for _, button in ipairs(buttons) do
		Place(button, button.column, button.row)
	end
	lastLayout, lastRaidLayout = nil, nil
	LayoutParty()
end
ns.OnSettingChanged("healGridWidth", function()
	OutOfCombat(Relayout)
	RefreshPreview()
end)
ns.OnSettingChanged("healGridStyle", function()
	for _, button in ipairs(buttons) do
		ApplyStyle(button)
	end
	QueueUpdate()
	RefreshPreview()
end)

-- Shows or hides the heal buttons (Shift-click on the minimap button, /holy heals): the same as the Heal buttons
-- checkbox in the settings. Secure buttons can't be hidden in combat, so then it happens when the fight ends.
function ns.ToggleHealGrid()
	local shown = not ns.Get("healGrid")
	ns.Set("healGrid", shown)
	local when = InCombatLockdown() and " when this fight ends" or ""
	print(("Holy Moly: heal buttons %s%s."):format(shown and "shown" or "hidden", when))
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("SPELLS_CHANGED")
frame:RegisterUnitEvent("UNIT_PET", "player") -- Mind Control starting and ending
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_HEALTH")
frame:RegisterEvent("UNIT_MAXHEALTH")
frame:RegisterEvent("UNIT_CONNECTION")
frame:RegisterEvent("UNIT_NAME_UPDATE")
frame:RegisterEvent("UNIT_AURA")
-- The mana line: power changes (gathered like health), a new maximum, a druid changing form.
frame:RegisterEvent("UNIT_POWER_UPDATE")
frame:RegisterEvent("UNIT_MAXPOWER")
frame:RegisterEvent("UNIT_DISPLAYPOWER")
pcall(frame.RegisterEvent, frame, "UNIT_IN_RANGE_UPDATE")
-- Role changes; an event this client doesn't have would raise an error, so it is tried.
pcall(frame.RegisterEvent, frame, "PLAYER_ROLES_ASSIGNED")
-- The PvP click set can follow the talent spec or the zone (a battleground or arena).
pcall(frame.RegisterEvent, frame, "ACTIVE_TALENT_GROUP_CHANGED")
pcall(frame.RegisterEvent, frame, "PLAYER_TALENT_UPDATE")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		-- Settings.lua has set up HolyMolyDB on ADDON_LOADED.
		OutOfCombat(RestorePosition)
		OutOfCombat(Build)
	elseif event == "PLAYER_REGEN_ENABLED" then
		for fn in pairs(waiting) do
			waiting[fn] = nil
			fn()
		end
	elseif event == "SPELLS_CHANGED" then
		OutOfCombat(ApplySpells)
	elseif event == "UNIT_PET" then
		-- A moment later, when your own spells are back.
		C_Timer.After(1, function()
			OutOfCombat(ApplySpells)
		end)
	elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
		OutOfCombat(RefreshDebuffs)
		OutOfCombat(ApplySpells) -- the come-close lines carry names
	elseif event == "UNIT_NAME_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_TALENT_UPDATE"
		or event == "ZONE_CHANGED_NEW_AREA" then
		OutOfCombat(ApplySpells)
	end
	QueueUpdate()
end)

-- Your mana, in two places (each can be turned off in the settings):
--   1. on the heal grid's top row, beside the drag icon and above the tank; it shows with the drag icon, so only in
--      a group ("Mana on the heal buttons");
--   2. as its own bar anywhere on the screen, in and out of a group, dragged to move it (unless the box is locked),
--      with a width setting ("Mana bar", "Mana bar width").
-- Both are blue, orange under the low-mana threshold (20% by default), with your mana percent at the left and what's
-- missing at the right ("-850", or "Full"). Only displays: no clicks.
-- Mana can be secret in combat, so the code never compares it: the bars get the raw values, the orange layer and the
-- "-850" / "Full" texts get their alpha from step curves, and the texts are formatted from the secret values (if this
-- client refuses that, they keep their last readable value).
local MANA = Enum.PowerType.Mana
local MANA_ORANGE = { 1, 0.55, 0.05 }
local GRID_MANA_HEIGHT = 12
local OWN_MANA_HEIGHT = 18

local manaLowCurve = C_CurveUtil.CreateCurve()
manaLowCurve:SetType(Enum.LuaCurveType.Step)
local manaFullCurve = C_CurveUtil.CreateCurve() -- 1 at full mana, 0 below
manaFullCurve:SetType(Enum.LuaCurveType.Step)
manaFullCurve:AddPoint(0, 0)
manaFullCurve:AddPoint(1, 1)
local manaPercentCurve = C_CurveUtil.CreateCurve() -- 0 to 100, for the percent text
manaPercentCurve:SetType(Enum.LuaCurveType.Linear)
manaPercentCurve:AddPoint(0, 0)
manaPercentCurve:AddPoint(1, 100)

-- A mana bar inside parent, filling it: background, the blue bar, the orange bar over it, and the texts.
local function BuildManaBar(parent, font)
	local strip = CreateFrame("Frame", nil, parent)
	strip:SetAllPoints()
	local background = strip:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.55)

	local function Bar(r, g, b, level)
		local bar = CreateFrame("StatusBar", nil, strip)
		bar:SetPoint("TOPLEFT", 1, -1)
		bar:SetPoint("BOTTOMRIGHT", -1, 1)
		bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		bar:SetStatusBarColor(r, g, b)
		bar:SetFrameLevel(strip:GetFrameLevel() + level)
		return bar
	end
	strip.blue = Bar(0, 0.45, 1, 1)
	strip.orange = Bar(MANA_ORANGE[1], MANA_ORANGE[2], MANA_ORANGE[3], 2)

	local text = CreateFrame("Frame", nil, strip)
	text:SetAllPoints()
	text:SetFrameLevel(strip:GetFrameLevel() + 3)
	local function Label(justify)
		local label = text:CreateFontString(nil, "OVERLAY", font)
		label:SetPoint(justify, justify == "LEFT" and 4 or -4, 0)
		label:SetJustifyH(justify)
		label:SetShadowColor(0, 0, 0, 1)
		label:SetShadowOffset(1, -1)
		return label
	end
	strip.percent = Label("LEFT")
	strip.missing = Label("RIGHT")
	strip.full = Label("RIGHT")
	strip.full:SetText("Full")
	return strip
end

-- 1. On the heal grid's top row, from the drag icon to the grid's right edge.
local gridManaHolder = CreateFrame("Frame", nil, handle)
gridManaHolder:SetPoint("LEFT", handle, "RIGHT", 3, 0)
gridManaHolder:SetPoint("RIGHT", grid, "TOPRIGHT", 0, -HANDLE_HEIGHT / 2)
gridManaHolder:SetHeight(GRID_MANA_HEIGHT)
local gridManaBar = BuildManaBar(gridManaHolder, "GameFontHighlightSmall")

local previewManaHolder = CreateFrame("Frame", nil, previewHandle)
previewManaHolder:SetPoint("LEFT", previewHandle, "RIGHT", 3, 0)
previewManaHolder:SetPoint("RIGHT", preview, "TOPRIGHT", 0, -HANDLE_HEIGHT / 2)
previewManaHolder:SetHeight(GRID_MANA_HEIGHT)
local previewManaBar = BuildManaBar(previewManaHolder, "GameFontHighlightSmall")

-- 2. Its own bar: dragged to move it, its spot saved.
local ownMana = CreateFrame("Frame", "HolyMolyManaBar", UIParent)
ownMana:SetHeight(OWN_MANA_HEIGHT)
ownMana:SetClampedToScreen(true)
ownMana:SetMovable(true)
ownMana:EnableMouse(true)
ownMana:RegisterForDrag("LeftButton")
ownMana:Hide()
ownMana:SetScript("OnDragStart", function(self)
	if not ns.Get("lock") then
		self:StartMoving()
	end
end)
ownMana:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relativePoint, x, y = self:GetPoint()
	HolyMolyDB.manaBarPosition = { point, relativePoint, x, y }
end)
local ownManaBar = BuildManaBar(ownMana, "GameFontHighlight")

local function PlaceOwnMana()
	local pos = HolyMolyDB and HolyMolyDB.manaBarPosition
	ownMana:ClearAllPoints()
	if pos then
		ownMana:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else
		-- Under the middle of the screen, above the action bars.
		ownMana:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	end
end

local function FillManaBar(strip)
	local maxMana = UnitPowerMax("player", MANA)
	local mana = UnitPower("player", MANA)
	for _, bar in ipairs({ strip.blue, strip.orange }) do
		bar:SetMinMaxValues(0, maxMana)
		bar:SetValue(mana)
	end
	strip.orange:SetAlpha(UnitPowerPercent("player", MANA, false, manaLowCurve))
	strip.full:SetAlpha(UnitPowerPercent("player", MANA, false, manaFullCurve))
	strip.missing:SetAlpha(UnitPowerPercent("player", MANA, false, missingCurve))
	if not issecretvalue(mana) and not issecretvalue(maxMana) then
		strip.percent:SetText(maxMana > 0 and ("%d%%"):format(math.floor(mana / maxMana * 100 + 0.5)) or "")
		strip.missing:SetText("-" .. AbbreviateLargeNumbers(maxMana - mana))
		return
	end
	local ok, percent = pcall(function()
		return ("%d%%"):format(UnitPowerPercent("player", MANA, false, manaPercentCurve))
	end)
	if ok then
		strip.percent:SetText(percent)
	end
	local okMissing, missing = pcall(function()
		return "-" .. AbbreviateLargeNumbers(UnitPowerMissing("player", MANA))
	end)
	if okMissing then
		strip.missing:SetText(missing)
	end
end

-- Both are filled even while hidden, so one that appears (joining a group) is right at once, also at full mana when
-- no power event comes.
local function UpdateManaBars()
	FillManaBar(gridManaBar)
	FillManaBar(ownManaBar)
end

-- The preview's strip: a made-up 64% (orange only if the low-mana threshold is set above that).
local function FillPreviewManaBar()
	local maxMana, mana = 3100, 1984
	for _, bar in ipairs({ previewManaBar.blue, previewManaBar.orange }) do
		bar:SetMinMaxValues(0, maxMana)
		bar:SetValue(mana)
	end
	previewManaBar.orange:SetAlpha(mana / maxMana * 100 < ns.Get("lowManaPercent") and 1 or 0)
	previewManaBar.percent:SetText("64%")
	previewManaBar.missing:SetText("-" .. AbbreviateLargeNumbers(maxMana - mana))
	previewManaBar.full:SetAlpha(0)
	previewManaHolder:SetShown(ns.Get("gridMana"))
end

local function SafeUpdateManaBars()
	local ok, err = pcall(UpdateManaBars)
	if not ok and not reportedError then
		reportedError = true
		print("Holy Moly mana bar error: " .. tostring(err))
	end
end

ns.OnSettingChanged("lowManaPercent", function(percent)
	manaLowCurve:ClearPoints()
	manaLowCurve:AddPoint(0, 1)
	manaLowCurve:AddPoint(percent / 100, 0)
	SafeUpdateManaBars()
	FillPreviewManaBar()
end)
ns.OnSettingChanged("gridMana", function(shown)
	gridManaHolder:SetShown(shown)
	SafeUpdateManaBars()
	FillPreviewManaBar()
end)
ns.OnSettingChanged("manaBar", function(shown)
	ownMana:SetShown(shown)
	SafeUpdateManaBars()
end)
ns.OnSettingChanged("manaBarWidth", function(width)
	ownMana:SetWidth(width)
end)

local manaFrame = CreateFrame("Frame")
manaFrame:RegisterEvent("PLAYER_LOGIN")
manaFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
manaFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
manaFrame:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
manaFrame:RegisterUnitEvent("UNIT_MAXPOWER", "player")
manaFrame:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
manaFrame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		PlaceOwnMana()
	end
	SafeUpdateManaBars()
end)
