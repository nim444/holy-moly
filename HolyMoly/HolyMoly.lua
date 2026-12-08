-- Holy Moly: a small box with the healing, shields and dispels you have done, the group's deaths and the players
-- you raised, and a row of buttons that post short lines to the group (box v2, December 2026).
--
-- Combat log events are not available to addons in Forever, so the numbers come from Blizzard's built-in
-- damage meter (C_DamageMeter, "Overall" session). In combat those numbers are secret values: addon code may
-- pass them to AbbreviateLargeNumbers and FontString:SetText, but must not compare or do math on them.

local _, ns = ...

local REFRESH_SECONDS = 0.5

local OVERALL = Enum.DamageMeterSessionType.Overall
local HEALING = Enum.DamageMeterType.HealingDone
local ABSORBS = Enum.DamageMeterType.Absorbs
local DISPELS = Enum.DamageMeterType.Dispels

local playerGUID

-- Shared with Mana.lua (the mana rows at the bottom of the box) and BuffCheck.lua (the buttons under it).
local box = CreateFrame("Frame", "HolyMolyBox", UIParent, "BackdropTemplate")
ns.box = box
-- Box v2: a compact panel; the stats in two columns, then where lines go and the four line buttons.
local BOX_WIDTH, BOX_HEIGHT = 236, 116
box:SetSize(BOX_WIDTH, BOX_HEIGHT)
box:SetClampedToScreen(true)
box:SetMovable(true)
box:EnableMouse(true)
box:RegisterForDrag("LeftButton")
-- Blizzard's dark dialog background inside the gold dialog border, scaled down to suit a small box.
ns.BACKDROP = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
	tile = true,
	tileSize = 16,
	edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
box:SetBackdrop(ns.BACKDROP)
box:SetBackdropColor(1, 1, 1, 0.9)

function ns.AddRow(label, r, g, b, y)
	local name = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	name:SetPoint("TOPLEFT", 10, y)
	name:SetText(label)
	name:SetTextColor(r, g, b)
	local value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	value:SetPoint("TOPRIGHT", -10, y)
	value:SetJustifyH("RIGHT")
	return value
end

-- The Holy Moly logo (tools/make_icons.py), the same one the AddOn List shows.
local logo = box:CreateTexture(nil, "ARTWORK")
logo:SetSize(16, 16)
logo:SetPoint("TOPLEFT", 8, -7)
logo:SetTexture("Interface\\AddOns\\HolyMoly\\Media\\Icon")

local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("LEFT", logo, "RIGHT", 4, 0)
title:SetText("Holy Moly")

-- Fight timer in the header: counts up during a fight (our own clock, so never secret), then shows how long the
-- last fight took, until the next one starts.
local fightTimer = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
fightTimer:SetPoint("TOPRIGHT", -32, -11)
fightTimer:SetText("")
local fightStartedAt, lastFightSeconds
local function Clock(seconds)
	seconds = math.floor(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
local function UpdateFightTimer()
	if fightStartedAt then
		fightTimer:SetText("Fight " .. Clock(GetTime() - fightStartedAt))
		fightTimer:SetTextColor(1, 0.82, 0.3)
	elseif lastFightSeconds then
		fightTimer:SetText("Last " .. Clock(lastFightSeconds))
		fightTimer:SetTextColor(0.71, 0.66, 0.53)
	end
end
local fightClock = CreateFrame("Frame")
fightClock:RegisterEvent("PLAYER_REGEN_DISABLED")
fightClock:RegisterEvent("PLAYER_REGEN_ENABLED")
fightClock:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		fightStartedAt = GetTime()
	elseif fightStartedAt then
		lastFightSeconds = GetTime() - fightStartedAt
		fightStartedAt = nil
	end
	UpdateFightTimer()
end)

local divider = box:CreateTexture(nil, "ARTWORK")
divider:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")
divider:SetPoint("TOPLEFT", 8, -22)
divider:SetPoint("TOPRIGHT", -8, -22)
divider:SetHeight(8)

-- One stat in the two-column grid: its label at the left of its half, the value at the right.
local function StatCell(label, r, g, b, column, y)
	local left = column == 1 and 10 or (BOX_WIDTH / 2 + 4)
	local right = column == 1 and -(BOX_WIDTH / 2 + 4) or -10
	local name = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	name:SetPoint("TOPLEFT", left, y)
	name:SetText(label)
	name:SetTextColor(r, g, b)
	local value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	value:SetPoint("TOPRIGHT", right, y)
	value:SetJustifyH("RIGHT")
	return value
end

local healValue = StatCell("Healing", 0.56, 0.85, 0.56, 1, -31)
local absorbValue = StatCell("Shields", 0.61, 0.8, 1, 2, -31)
local dispelValue = StatCell("Dispels", 0.82, 0.69, 1, 1, -47)
local deathValue = StatCell("Deaths", 1, 0.62, 0.58, 2, -47)
deathValue:SetText("0")

-- The player's total for one meter type, or nil when the meter has nothing for us yet.
local function PlayerTotal(meterType)
	local source = C_DamageMeter.GetCombatSessionSourceFromType(OVERALL, meterType, playerGUID)
	if not source or not canaccesstable(source) then
		return nil
	end
	return source.totalAmount
end

local function ShowTotal(fontString, total)
	-- A secret number is still truthy, so this test is allowed; the value itself only goes to secret-safe APIs.
	-- AbbreviateNumbers knows M and B; Forever's AbbreviateLargeNumbers stops at K ("1223K"). The total can be a
	-- secret value, so the game's own shorteners do it, the better one first.
	local text = "0"
	if total then
		local ok, short = false, nil
		if AbbreviateNumbers then
			ok, short = pcall(AbbreviateNumbers, total)
		end
		text = (ok and short) or AbbreviateLargeNumbers(total)
	end
	fontString:SetText(text)
end

-- Deaths: Holy Moly counts them itself instead of reading Blizzard's meter, which also lists a hunter's Feign Death as
-- a death. Once a second it looks at everyone in the group (you too): someone counts as dead once they have been dead,
-- not in Feign Death, for DEATH_SECONDS in a row, or are still dead when your fight ends. Each death counts once, until
-- they are alive again. The list (one name per death) and who is down right now are saved, so a /reload neither loses
-- nor repeats a death. The list clears with the totals (the trash button, /holy reset or a reset of Blizzard's meter);
-- someone lying dead at that moment is not counted again.
local DEATH_SECONDS = 10
local downSince = {} -- unit key -> when they were first seen dead this time (not saved; a /reload starts it again)

local function GroupUnits()
	local units = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			units[#units + 1] = "raid" .. i
		end
	else
		units[1] = "player"
		for i = 1, GetNumSubgroupMembers() do
			units[#units + 1] = "party" .. i
		end
	end
	return units
end

-- Who a unit is, to follow them between looks: the GUID, or the name where the game keeps the GUID secret.
local function UnitKey(unit)
	local guid = UnitGUID(unit)
	if guid and not issecretvalue(guid) then
		return guid
	end
	local name = UnitName(unit)
	if name and not issecretvalue(name) then
		return name
	end
	return nil
end

-- Dead and not in Feign Death. When the game keeps the Feign Death answer secret, the 10 seconds still sort it out.
local function IsReallyDead(unit)
	local dead = UnitIsDeadOrGhost(unit)
	if issecretvalue(dead) or not dead then
		return false
	end
	local feign = UnitIsFeignDeath and UnitIsFeignDeath(unit)
	if feign ~= nil and issecretvalue(feign) then
		return true
	end
	return not feign
end

local function CheckDeaths(fightOver)
	local db = HolyMolyDB
	if not db then
		return
	end
	db.deathLog = db.deathLog or {}
	db.downNow = db.downNow or {}
	local now = GetTime()
	local seen = {}
	for _, unit in ipairs(GroupUnits()) do
		local key = UnitExists(unit) and UnitKey(unit)
		if key then
			seen[key] = true
			if IsReallyDead(unit) then
				downSince[key] = downSince[key] or now
				if not db.downNow[key] and (fightOver or now - downSince[key] >= DEATH_SECONDS) then
					db.downNow[key] = true
					local name = UnitName(unit)
					db.deathLog[#db.deathLog + 1] = (name and not issecretvalue(name)) and name or "?"
				end
			else
				downSince[key] = nil
				db.downNow[key] = nil
			end
		end
	end
	-- Someone who left the group is forgotten here; "down now" keeps them until they are seen alive again.
	for key in pairs(downSince) do
		if not seen[key] then
			downSince[key] = nil
		end
	end
end

-- One name per death this session (see CheckDeaths).
local function GroupDeaths()
	return (HolyMolyDB and HolyMolyDB.deathLog) or {}
end

-- How many group members you raised this session: your successful Resurrection casts, from the cast log.
local function RaisedCount()
	local n = 0
	for _, spells in pairs((HolyMolyDB and HolyMolyDB.healed) or {}) do
		n = n + (spells["Resurrection"] or 0)
	end
	return n
end
ns.RaisedCount = RaisedCount

local lastDeaths = 0
local function DeathText(deaths)
	local raised = RaisedCount()
	if raised > 0 then
		return ("%d |cffb5a888· %d up|r"):format(deaths, raised)
	end
	return tostring(deaths)
end

local reportedError = false

local function Refresh()
	pcall(UpdateFightTimer)
	if not playerGUID then
		return
	end
	-- The beta changes often: on an error show "?" and print it once instead of every tick.
	local ok, err = pcall(function()
		ShowTotal(healValue, PlayerTotal(HEALING))
		ShowTotal(absorbValue, PlayerTotal(ABSORBS))
		ShowTotal(dispelValue, PlayerTotal(DISPELS))
	end)
	local deathsOk, deaths = pcall(GroupDeaths)
	if deathsOk and deaths then
		lastDeaths = #deaths
		deathValue:SetText(DeathText(lastDeaths))
	end
	if not ok then
		healValue:SetText("?")
		absorbValue:SetText("?")
		dispelValue:SetText("?")
		if not reportedError then
			reportedError = true
			print("Holy Moly error: " .. tostring(err))
		end
	end
end

-- Who you healed. The meter has no per-target numbers and the combat log is closed to addons, so this counts
-- your own casts per target name; a report keeps only spells the meter lists under healing or absorbs.
local hiddenCasts = 0
local pendingCasts, pendingCount = {}, 0

-- Your healing and shields per spell from the meter, most first:
-- { { name = "Flash Heal", amount = 2100, over = 600, icon = ... }, ... }.
-- "over" is the meter's overkillAmount, which for heals should be overhealing; Blizzard's own meter never shows
-- it, so the tooltip only mentions it when it is above 0. Spells whose numbers are secret (in combat) are left out.
local function SpellBreakdown()
	local byName, list = {}, {}
	for _, meterType in ipairs({ HEALING, ABSORBS }) do
		local source = C_DamageMeter.GetCombatSessionSourceFromType(OVERALL, meterType, playerGUID)
		if source and canaccesstable(source) and source.combatSpells and canaccesstable(source.combatSpells) then
			for _, spell in ipairs(source.combatSpells) do
				if not issecretvalue(spell.spellID) and not issecretvalue(spell.totalAmount) then
					local name = C_Spell.GetSpellName(spell.spellID)
					if name then
						local entry = byName[name]
						if not entry then
							entry = { name = name, amount = 0, over = 0, icon = C_Spell.GetSpellTexture(spell.spellID) }
							byName[name] = entry
							list[#list + 1] = entry
						end
						entry.amount = entry.amount + spell.totalAmount
						local over = meterType == HEALING and spell.overkillAmount
						if over and not issecretvalue(over) then
							entry.over = entry.over + over
						end
					end
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.amount > b.amount end)
	return list
end

local function HealSpellNames()
	local names = {}
	for _, entry in ipairs(SpellBreakdown()) do
		names[entry.name] = true
	end
	return names
end

-- Heal counts per target, most first: { { name = "Pestilen", count = 12 }, ... }
local function HealedTargets()
	local healNames = HealSpellNames()
	local list = {}
	for target, spells in pairs(HolyMolyDB.healed) do
		local count = 0
		for spellName, n in pairs(spells) do
			if healNames[spellName] then
				count = count + n
			end
		end
		if count > 0 then
			list[#list + 1] = { name = target, count = count }
		end
	end
	table.sort(list, function(a, b) return a.count > b.count end)
	return list
end

-- Forever names have a first and a last name: UnitName("player") returns them apart ("Nima", "Ka") while cast
-- targets come in full ("Nima Ka").
local function PlayerFullName()
	local first, last = UnitName("player")
	return (last and last ~= "") and first .. " " .. last or first
end

-- "Parliament Funkedelic" -> "Parliament", for short reports.
local function FirstName(name)
	return name:match("^[^%s%-]+") or name
end

local function ClearHealLog()
	if HolyMolyDB and HolyMolyDB.healed then
		wipe(HolyMolyDB.healed)
	end
	if HolyMolyDB then
		HolyMolyDB.deathLog = {}
	end
	wipe(pendingCasts)
	pendingCount = 0
	hiddenCasts = 0
end

local castFrame = CreateFrame("Frame")
castFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "UNIT_SPELLCAST_SENT" then
		local _, target, castGUID = ...
		-- In restricted content Blizzard can hide the cast details; those casts are not counted.
		if issecretvalue(target) or issecretvalue(castGUID) then
			hiddenCasts = hiddenCasts + 1
			return
		end
		if not castGUID then
			return
		end
		if pendingCount >= 20 then
			-- Casts that never went off (interrupted, out of range, ...).
			wipe(pendingCasts)
			pendingCount = 0
		end
		if not target or target == "" then
			target = PlayerFullName()
		end
		pendingCasts[castGUID] = target
		pendingCount = pendingCount + 1
	else -- UNIT_SPELLCAST_SUCCEEDED
		local _, castGUID, spellID = ...
		if issecretvalue(castGUID) or issecretvalue(spellID) then
			return
		end
		local target = castGUID and pendingCasts[castGUID]
		if not target then
			return
		end
		pendingCasts[castGUID] = nil
		pendingCount = pendingCount - 1
		local spellName = C_Spell.GetSpellName(spellID)
		if spellName then
			local spells = HolyMolyDB.healed[target] or {}
			HolyMolyDB.healed[target] = spells
			spells[spellName] = (spells[spellName] or 0) + 1
		end
	end
end)

-- Recent fights: after each fight, its healing and shields from the meter's "Current" session (readable again
-- once combat is over), how long it lasted and the mana it cost.
local CURRENT = Enum.DamageMeterSessionType.Current
local HISTORY_SIZE = 10
local HISTORY_SHOWN = 5

local function RecordFight()
	local function Total(meterType)
		local source = C_DamageMeter.GetCombatSessionSourceFromType(CURRENT, meterType, playerGUID)
		local amount = source and canaccesstable(source) and source.totalAmount or 0
		return not issecretvalue(amount) and amount or nil
	end
	local heal, absorb = Total(HEALING), Total(ABSORBS)
	local seconds = C_DamageMeter.GetSessionDurationSeconds(CURRENT)
	if not heal or not absorb or heal + absorb == 0 or not seconds or issecretvalue(seconds) then
		return
	end
	table.insert(HolyMolyDB.history, 1, {
		when = time(),
		seconds = math.floor(seconds + 0.5),
		heal = heal,
		absorb = absorb,
		mana = ns.LastFightMana(),
	})
	while #HolyMolyDB.history > HISTORY_SIZE do
		table.remove(HolyMolyDB.history)
	end
end

local function AddSection(heading)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(heading, NORMAL_FONT_COLOR:GetRGB())
end

local function AddHistory()
	local history = HolyMolyDB.history
	if not ns.Get("history") or #history == 0 then
		return
	end
	AddSection("Recent fights")
	for i = 1, math.min(HISTORY_SHOWN, #history) do
		local fight = history[i]
		GameTooltip:AddDoubleLine(("%s  (%ds)"):format(date("%H:%M", fight.when), fight.seconds),
			("%s healed, %s shielded"):format(ns.ShortNumber(fight.heal), ns.ShortNumber(fight.absorb)),
			1, 1, 1, 1, 1, 1)
	end
	if #history >= 2 then
		local function PerSecond(fight)
			return (fight.heal + fight.absorb) / math.max(fight.seconds, 1)
		end
		local change = math.floor((PerSecond(history[1]) / PerSecond(history[2]) - 1) * 100 + 0.5)
		GameTooltip:AddLine(("Last fight vs the one before: %+d%% healing per second"):format(change), 0.6, 0.8, 1)
	end
end

-- Alt + hovering the box: healing per spell, who you healed and recent fights. The first two are secret in combat,
-- so they wait for the end. Only with Alt, like the heal buttons, so it doesn't pop up while healing.
local function ShowDetails(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText("Holy Moly")
	if InCombatLockdown() then
		GameTooltip:AddLine("Details are shown after the fight.", 1, 1, 1)
		AddHistory()
		GameTooltip:Show()
		return
	end

	AddSection("Healing by spell")
	local spellsOk, spells = pcall(SpellBreakdown)
	local total = 0
	for _, entry in ipairs(spellsOk and spells or {}) do
		total = total + entry.amount
	end
	if total == 0 then
		GameTooltip:AddLine("No healing yet.", 1, 1, 1)
	else
		for _, entry in ipairs(spells) do
			if entry.amount > 0 then
				local name = entry.icon and ("|T%s:14:14|t %s"):format(entry.icon, entry.name) or entry.name
				local share = math.floor(entry.amount / total * 100 + 0.5)
				local value = ("%s  (%d%%)"):format(ns.ShortNumber(entry.amount), share)
				if entry.over > 0 then
					value = ("%s, %d%% over"):format(value, entry.over / (entry.amount + entry.over) * 100 + 0.5)
				end
				GameTooltip:AddDoubleLine(name, value, 1, 1, 1, 1, 1, 1)
			end
		end
	end

	AddSection("Who you healed")
	local ok, list = pcall(HealedTargets)
	if not ok or #list == 0 then
		GameTooltip:AddLine("No heals yet.", 1, 1, 1)
	else
		for _, entry in ipairs(list) do
			GameTooltip:AddDoubleLine(FirstName(entry.name), entry.count == 1 and "1 heal" or entry.count .. " heals",
				1, 1, 1, 1, 1, 1)
		end
	end
	if hiddenCasts > 0 then
		GameTooltip:AddLine(hiddenCasts .. " casts were hidden by Blizzard and not counted.", 0.6, 0.6, 0.6, true)
	end
	AddHistory()
	GameTooltip:Show()
end
local boxHovered = false
box:SetScript("OnEnter", function(self)
	boxHovered = true
	if IsAltKeyDown() then
		ShowDetails(self)
	end
end)
box:SetScript("OnLeave", function(self)
	boxHovered = false
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end)

-- Pressing or letting go of Alt while over the box shows or hides the details.
local boxAltFrame = CreateFrame("Frame")
boxAltFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
boxAltFrame:SetScript("OnEvent", function(_, _, key)
	if not boxHovered or (key ~= "LALT" and key ~= "RALT") then
		return
	end
	if IsAltKeyDown() then
		ShowDetails(box)
	elseif GameTooltip:IsOwned(box) then
		GameTooltip:Hide()
	end
end)

local function ResetTotals()
	-- This also clears Blizzard's own damage meter.
	C_DamageMeter.ResetAllCombatSessions()
	ClearHealLog()
	Refresh()
end

-- The trash button asks first, in Blizzard's own Yes/No dialog.
StaticPopupDialogs.HOLYMOLY_RESET = {
	text = "Reset Holy Moly's totals and heal list?\nThis also resets Blizzard's damage meter.",
	button1 = YES,
	button2 = NO,
	OnAccept = ResetTotals,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

-- A small icon button from a texture file (a path) or one of Blizzard's atlases; falls back to a text label if
-- the atlas is missing.
local function IconButton(atlas, fallbackText, title, note, onClick)
	local button = CreateFrame("Button", nil, box)
	button:SetSize(14, 14)
	if atlas:find("\\", 1, true) then
		button:SetNormalTexture(atlas)
		button:SetHighlightTexture(atlas, "ADD")
	elseif C_Texture.GetAtlasInfo(atlas) then
		button:SetNormalAtlas(atlas)
		button:SetHighlightAtlas(atlas, "ADD")
	else
		local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("RIGHT")
		label:SetText(fallbackText)
		button:SetWidth(label:GetStringWidth())
	end
	button:SetScript("OnClick", onClick)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		GameTooltip:AddLine(note, 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	return button
end

ns.IconButton = IconButton

-- Forever has no trash-can atlas, so the icon is our own (tools/make_icons.py).
local resetButton = IconButton("Interface\\AddOns\\HolyMoly\\Media\\Trash.tga", "Reset", "Reset totals",
	"Asks first. Also resets Blizzard's damage meter.", function()
		StaticPopup_Show("HOLYMOLY_RESET")
	end)
resetButton:SetPoint("TOPRIGHT", -10, -8)

-- The line buttons (box v2): Report (Healing, Shields or Dispels), Supplies, Thanks (during or at the end of the run)
-- and Low mana. Lines are short, in a healer's voice, some of them silly, and never claim what didn't happen (no death
-- counts: the game keeps deaths secret too often) or threaten anyone. Placeholders: {heal} the healing total,
-- {shield} the damage your shields absorbed, {dispels} the debuffs you removed, {pct} your mana percent. Raid markers
-- lead each report so it stands out in chat: {triangle} green for healing, {star} yellow for shields, {diamond} purple
-- for dispels, {circle} orange for supplies, {skull} for low mana (with LOW MANA in capitals). A priest removes magic
-- and diseases, so no line mentions curses or poisons. A line is only picked when everything it names is known right
-- now. Each click sends one line at random, never the same twice in a row.
local SOCIAL_LINES = {
	heal = {
		"{triangle} {heal} healing done this run. Keep it up.",
		"{triangle} Holy Light report: {heal} healed. You're welcome.",
		"{triangle} {heal} HP put back where it belongs.",
		"{triangle} The Light delivered {heal} healing today.",
		"{triangle} {heal} healed and I didn't even spill my drink.",
		"{triangle} Today's miracle count: {heal} healing.",
		"{triangle} {heal} healed. Complaints go to the tank.",
		"{triangle} Health restored: {heal}. Dignity not included.",
		"{triangle} {heal} healing poured in. Not a drop wasted. Mostly.",
		"{triangle} {heal} healed. Next time, try dodging.",
		"{triangle} {heal} healing so far. Same time next pull?",
		"{triangle} Healer shift report: {heal} healed, coffee still warm.",
	},
	shield = {
		"{star} Shields soaked {shield} damage before it touched you.",
		"{star} {shield} damage never happened. Power Word: Shield says hi.",
		"{star} Bubble count: {shield} absorbed.",
		"{star} {shield} damage absorbed. The bubble provides.",
		"{star} Shield report: {shield} damage stopped at the door.",
		"{star} {shield} absorbed. Consider it free armor.",
		"{star} Bubble wrap applied: {shield} damage absorbed.",
		"{star} {shield} damage bounced off a priest's good mood.",
		"{star} Shields up: {shield} absorbed so far.",
		"{star} {shield} damage the tank never even noticed.",
	},
	dispel = {
		"{diamond} {dispels} debuffs cleansed. Stay clean.",
		"{diamond} {dispels} spells and diseases sent back where they came from.",
		"{diamond} Dispel tally: {dispels}. Nothing sticks.",
		"{diamond} {dispels} debuffs removed. Germs not welcome here.",
		"{diamond} Cleanup crew: {dispels} dispels and counting.",
		"{diamond} {dispels} nasty effects gone. You're welcome, itchy people.",
		"{diamond} {dispels} dispels. Turns out the Light is also good soap.",
		"{diamond} Debuff removal service: {dispels} jobs done.",
		"{diamond} {dispels} magic effects and diseases evicted.",
		"{diamond} {dispels} dispels this run. Wash your hands, everyone.",
	},
	supplies = {
		"{circle} Healer request: spare mana potions or water? Keeps you alive longer.",
		"{circle} Mana is the healing budget. Spare potions welcome.",
		"{circle} Fuel stop: any mana potions or Major Healing Potions to share?",
		"{circle} Will heal for mana potions. Water also accepted.",
		"{circle} Mage friends: a stack of water keeps the heals coming.",
		"{circle} Spare mana potions? The healer runs on them.",
		"{circle} Accepting donations: water, mana potions, kind words.",
		"{circle} A mana potion now saves a corpse run later.",
		"{circle} Healer's shopping list: mana potions, water, Major Healing Potions.",
		"{circle} Any Major Mana Potions spare? Your health bar says thanks.",
	},
	thanksMid = {
		"Nice pull, keep it up.",
		"Clean boss. Good work, everyone.",
		"Good pace, team.",
		"Well handled. On to the next.",
		"Smooth so far, nice work.",
		"Great pull. The healer approves.",
		"That went well. Keep it rolling.",
		"Nice teamwork, everyone.",
		"Textbook pull. Nice.",
		"Easy mode. Well played.",
	},
	thanksEnd = {
		"Thanks for the run, all. Good luck with the loot.",
		"Great group, thanks everyone.",
		"GG, thanks for the smooth run.",
		"Thanks all, that was a pleasure to heal.",
		"Good run. Safe travels, everyone.",
		"GG all. May your loot be purple.",
		"Thanks everyone. See you in the next one.",
		"Fun run, thanks all. The Light be with you.",
		"That's a wrap. Thanks for the great group.",
		"Thanks for the run. Healing you lot was fun.",
	},
	mana = {
		"{skull} LOW MANA: {pct}. Drinking now, back in a moment.",
		"{skull} LOW MANA: {pct}. Give me 20 seconds before the next pull.",
		"{skull} LOW MANA: {pct}. Please hold the pull.",
		"{skull} LOW MANA: {pct}. Refilling the holy tank.",
		"{skull} LOW MANA: {pct}. The healer needs a juice box.",
		"{skull} LOW MANA. Drinking, please hold the pull.",
		"{skull} LOW MANA. Give me a moment before the next pull.",
		"{skull} LOW MANA. Even the Light needs a coffee break.",
		"{skull} LOW MANA. Quick drink, then we go.",
		"{skull} LOW MANA. Refill in progress, back shortly.",
	},
}
-- The raid markers' chat codes.
local MARKERS = { star = "{rt1}", circle = "{rt2}", diamond = "{rt3}", triangle = "{rt4}", skull = "{rt8}" }
ns.SOCIAL_LINES = SOCIAL_LINES

-- 33143 -> "33.1k", 2000000 -> "2M"
local function ShortNumber(n)
	if n >= 1e6 then
		return (("%.1fM"):format(n / 1e6):gsub("%.0M", "M"))
	elseif n >= 1e3 then
		return (("%.1fk"):format(n / 1e3):gsub("%.0k", "k"))
	end
	return tostring(n)
end
ns.ShortNumber = ShortNumber

-- A random line from a list, never the same one twice in a row (the list remembers its last pick).
function ns.RandomLine(lines)
	local index = math.random(#lines)
	if index == lines.last then
		index = index % #lines + 1
	end
	lines.last = index
	return lines[index]
end

-- Sends a chat message; prints why when the game refuses it. Returns true when it went out.
function ns.SendChat(message, chatType)
	local sent, err = pcall(C_ChatInfo.SendChatMessage, message, chatType)
	if not sent then
		print(("Holy Moly: %s failed: %s"):format(chatType:lower(), tostring(err)))
	end
	return sent
end

-- The chat for the "GROUP" setting: instance chat in a dungeon-finder group, else raid or party; nil when solo.
local function GroupChannel()
	if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	elseif IsInRaid() then
		return "RAID"
	elseif IsInGroup() then
		return "PARTY"
	end
end
ns.GroupChannel = GroupChannel

-- Where a social line goes. Party is instance chat in a finder group; Raid falls back to party chat outside a raid.
-- "GROUP" is the setting's old value (before the social row) and counts as Party.
local CHANNELS = {
	{ "SAY", "S", "Say" },
	{ "YELL", "Y", "Yell" },
	{ "PARTY", "P", "Party (instance chat in a finder group)" },
	{ "RAID", "R", "Raid (party chat when you're not in a raid)" },
}

local function SocialChannel()
	local pick = ns.Get("reportChannel")
	if pick == "SAY" or pick == "YELL" then
		return pick
	elseif IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	elseif pick == "RAID" and IsInRaid() then
		return "RAID"
	elseif IsInGroup() then
		return "PARTY"
	end
end

ns.SocialChannel = SocialChannel

local lastSocial = {} -- kind -> the line sent last, so a click never repeats it

-- A random line of this kind whose placeholders are all in values, with them filled in; nil when none fits.
local function PickSocial(kind, values)
	local pool = {}
	for _, line in ipairs(SOCIAL_LINES[kind]) do
		local fits = line ~= lastSocial[kind]
		for key in line:gmatch("{(%a+)}") do
			if not MARKERS[key] and values[key] == nil then
				fits = false
			end
		end
		if fits then
			pool[#pool + 1] = line
		end
	end
	if #pool == 0 then
		return nil
	end
	local line = pool[math.random(#pool)]
	lastSocial[kind] = line
	-- A function replacement, so a "%" in a name can't be read as a pattern.
	return (line:gsub("{(%a+)}", function(key)
		return MARKERS[key] or values[key]
	end))
end

-- A total from the meter, shortened, for a line; nil (with the reason printed) when it can't be used now.
local function TotalForLine(meterType, what)
	local ok, total = pcall(function()
		return PlayerTotal(meterType) or 0
	end)
	if not ok then
		print("Holy Moly error: " .. tostring(total))
		return nil
	end
	if issecretvalue(total) then
		print("Holy Moly: totals can't be sent during combat; try again after the fight.")
		return nil
	end
	if total == 0 then
		print(("Holy Moly: no %s yet."):format(what))
		return nil
	end
	return total
end

-- One line button or menu choice. The reports need totals, which are secret in combat, so they wait for the end of
-- the fight; Supplies, Thanks and Low mana work any time.
local function SendSocial(kind)
	local channel = SocialChannel()
	if not channel then
		print("Holy Moly: you're not in a group. Pick S or Y on the box to say it instead.")
		return
	end
	local values = {}
	if kind == "heal" then
		local heal = TotalForLine(HEALING, "healing")
		if not heal then
			return
		end
		values.heal = ShortNumber(heal)
	elseif kind == "shield" then
		local shield = TotalForLine(ABSORBS, "shield absorbs")
		if not shield then
			return
		end
		values.shield = ShortNumber(shield)
	elseif kind == "dispel" then
		local dispels = TotalForLine(DISPELS, "dispels")
		if not dispels then
			return
		end
		values.dispels = tostring(dispels)
	elseif kind == "mana" and ns.ManaPercentText then
		values.pct = ns.ManaPercentText()
	end
	local line = PickSocial(kind, values)
	if line then
		ns.SendChat((line:gsub("%s+$", "")), channel)
	else
		print("Holy Moly: nothing to send for that right now.")
	end
end
ns.SendSocial = SendSocial

local socialDivider = box:CreateTexture(nil, "ARTWORK")
socialDivider:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")
socialDivider:SetPoint("TOPLEFT", 8, -61)
socialDivider:SetPoint("TOPRIGHT", -8, -61)
socialDivider:SetHeight(8)

local channelButtons = {}

local function PaintChannels()
	local pick = ns.Get("reportChannel")
	if pick == "GROUP" then
		pick = "PARTY"
	end
	for _, button in ipairs(channelButtons) do
		local on = button.key == pick
		button.label:SetTextColor(on and 1 or 0.55, on and 0.82 or 0.55, on and 0.3 or 0.55)
		button.mark:SetShown(on)
	end
end

local sendTo = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
sendTo:SetPoint("TOPLEFT", 10, -72)
sendTo:SetText("Send to")

for i, channel in ipairs(CHANNELS) do
	local button = CreateFrame("Button", nil, box)
	button:SetSize(18, 16)
	button:SetPoint("TOPLEFT", 52 + (i - 1) * 19, -69)
	button.key = channel[1]
	button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	button.label:SetPoint("CENTER")
	button.label:SetText(channel[2])
	button.mark = button:CreateTexture(nil, "ARTWORK")
	button.mark:SetColorTexture(1, 0.82, 0.3)
	button.mark:SetHeight(1)
	button.mark:SetPoint("BOTTOMLEFT", 3, 0)
	button.mark:SetPoint("BOTTOMRIGHT", -3, 0)
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.12)
	button:SetScript("OnClick", function()
		ns.Set("reportChannel", channel[1])
		PaintChannels()
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Send to: " .. channel[3])
		GameTooltip:AddLine("Where the line buttons below send their lines.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	channelButtons[i] = button
end
ns.OnSettingChanged("reportChannel", PaintChannels)

-- A small menu above a line button (Report, Thanks): one row per choice; a choice sends its line and closes it, as
-- does a second click on the button or a click on another line button.
local openMenu
local function CloseMenu()
	if openMenu then
		openMenu:Hide()
		openMenu = nil
	end
end

local function MakeMenu(anchor, choices)
	local menu = CreateFrame("Frame", nil, box, "BackdropTemplate")
	menu:SetFrameStrata("DIALOG")
	menu:SetBackdrop(ns.BACKDROP)
	menu:SetBackdropColor(1, 1, 1, 0.95)
	menu:SetSize(140, #choices * 20 + 12)
	menu:SetPoint("BOTTOM", anchor, "TOP", 0, 2)
	for i, choice in ipairs(choices) do
		local row = CreateFrame("Button", nil, menu)
		row:SetSize(128, 20)
		row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 20)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("LEFT", 6, 0)
		text:SetText(choice.label)
		if choice.color then
			text:SetTextColor(unpack(choice.color))
		end
		local highlight = row:CreateTexture(nil, "HIGHLIGHT")
		highlight:SetAllPoints()
		highlight:SetColorTexture(1, 1, 1, 0.12)
		row:SetScript("OnClick", function()
			CloseMenu()
			SendSocial(choice.kind)
		end)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(choice.label)
			GameTooltip:AddLine(choice.note, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
	end
	menu:Hide()
	return menu
end

-- The four line buttons, left to right. "menu" buttons open their choices; the others send straight away.
local LINE_BUTTONS = {
	{ label = "Report", width = 52, note = "Pick a report: Healing, Shields or Dispels. Real numbers, after the fight.", menu = {
		{ kind = "heal", label = "Healing", color = { 0.56, 0.85, 0.56 }, note = "Your healing, who you kept up, and who went down and got back up." },
		{ kind = "shield", label = "Shields", color = { 0.61, 0.8, 1 }, note = "The damage your shields absorbed." },
		{ kind = "dispel", label = "Dispels", color = { 0.82, 0.69, 1 }, note = "The debuffs you removed." },
	} },
	{ label = "Supplies", kind = "supplies", width = 56, note = "Politely asks for spare mana potions, flasks or elixirs. Any time." },
	{ label = "Thanks", width = 52, note = "Pick one: during the run (after a good pull or boss) or at the end.", menu = {
		{ kind = "thanksMid", label = "During the run", note = "Short encouragement after a good pull or boss." },
		{ kind = "thanksEnd", label = "End of the run", note = "Thanks and goodbye at the end." },
	} },
	{ label = "Low mana", kind = "mana", width = 60, note = "\"Low mana:\" with your mana percent when it can be read, and a short ask to hold the pull. Any time." },
}

local x = 8
for _, entry in ipairs(LINE_BUTTONS) do
	local button = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
	button:SetSize(entry.width, 22)
	button:SetPoint("TOPLEFT", x, -88)
	button:SetText(entry.label)
	button:SetNormalFontObject("GameFontNormalSmall")
	button:SetHighlightFontObject("GameFontHighlightSmall")
	x = x + entry.width + 2
	if entry.menu then
		local menu = MakeMenu(button, entry.menu)
		button:SetScript("OnClick", function()
			local wasOpen = openMenu == menu
			CloseMenu()
			if not wasOpen then
				menu:Show()
				openMenu = menu
			end
		end)
	else
		button:SetScript("OnClick", function()
			CloseMenu()
			SendSocial(entry.kind)
		end)
	end
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(entry.label)
		GameTooltip:AddLine(entry.note, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
end
box:HookScript("OnHide", CloseMenu)

local channelSetup = CreateFrame("Frame")
channelSetup:RegisterEvent("PLAYER_LOGIN")
channelSetup:SetScript("OnEvent", function()
	if ns.Get("reportChannel") == "GROUP" then
		ns.Set("reportChannel", "PARTY") -- the old "party, raid or instance chat" choice
	end
	PaintChannels()
end)

local function SavePosition()
	local point, _, relativePoint, x, y = box:GetPoint()
	HolyMolyDB.position = { point, relativePoint, x, y }
end

local function RestorePosition()
	local pos = HolyMolyDB.position
	box:ClearAllPoints()
	if pos then
		box:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else
		box:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
	end
end

box:SetScript("OnDragStart", function(self)
	if not ns.Get("lock") then
		self:StartMoving()
	end
end)
box:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	SavePosition()
end)

ns.OnSettingChanged("scale", function(scale)
	box:SetScale(scale)
end)

box:RegisterEvent("PLAYER_LOGIN")
box:RegisterEvent("PLAYER_REGEN_ENABLED")
box:RegisterEvent("DAMAGE_METER_RESET")
box:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		-- Settings.lua has set up HolyMolyDB on ADDON_LOADED.
		castFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
		castFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		RestorePosition()
		-- Read once out of combat, where the player's own GUID is not secret.
		local guid = UnitGUID("player")
		if not issecretvalue(guid) then
			playerGUID = guid
		end
		local available, reason = C_DamageMeter.IsDamageMeterAvailable()
		if not available then
			print("Holy Moly: Blizzard's damage meter is not available: " .. tostring(reason))
		end
		C_Timer.NewTicker(REFRESH_SECONDS, Refresh)
		C_Timer.NewTicker(1, function()
			pcall(CheckDeaths, false)
		end)
	elseif event == "PLAYER_REGEN_ENABLED" then
		pcall(CheckDeaths, true)
		-- Give the meter a moment to close the fight and lift the secrecy before reading it.
		C_Timer.After(1, function()
			pcall(RecordFight)
		end)
	elseif event == "DAMAGE_METER_RESET" then
		-- Keep the log in step with the totals, also when Blizzard's own meter is reset.
		ClearHealLog()
	end
	Refresh()
end)

SLASH_HOLYMOLY1 = "/holymoly"
SLASH_HOLYMOLY2 = "/holy"
SlashCmdList.HOLYMOLY = function(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "reset" then
		ResetTotals()
		print("Holy Moly: totals reset.")
	elseif msg == "show" then
		box:Show()
	elseif msg == "hide" then
		box:Hide()
	elseif msg == "config" or msg == "options" then
		ns.OpenSettings()
	elseif msg == "check" then
		ns.CheckHealButtons()
	elseif msg == "heals" then
		ns.ToggleHealGrid()
	elseif msg == "preview" or msg == "preview 5" or msg == "preview 10" then
		ns.TogglePreview(false, msg == "preview 10" and 10 or 5)
	elseif msg == "pop" then
		ns.PlaceCastPop()
	elseif msg == "soul" then
		ns.DebugWeakenedSoul()
	elseif msg == "tank" then
		ns.ToggleTank()
	elseif msg == "tank clear" then
		ns.ClearTanks()
	else
		print("Holy Moly: /holy reset | show | hide | heals | preview [10] | pop | config | check | tank | tank clear. Drag the box to move it.")
	end
end

-- Holy Moly in the minimap's addon menu (## AddonCompartmentFunc), also used by the minimap button: a click shows or
-- hides the box, a Shift-click the heal buttons, a right-click opens the settings.
function HolyMoly_OnAddonCompartmentClick(_, buttonName)
	if buttonName == "RightButton" then
		ns.OpenSettings()
	elseif IsShiftKeyDown() then
		ns.ToggleHealGrid()
	else
		box:SetShown(not box:IsShown())
	end
end
