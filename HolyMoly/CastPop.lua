-- The cast pop-up, for videos and streams: what you clicked and what it cast. A mouse with the pressed button lit (and
-- Shift, Ctrl or Alt beside it), the spell's icon filling up while it casts, and the name of whoever it is for. Your
-- last two casts stay beside it, small.
--
-- It shows only when a spell really starts: the click is kept until the game says the cast began or went off, so
-- clicking again and again doesn't flood it. Your own casts are not secret in Forever; where one is anyway, the click
-- right before it is taken at its word.

local _, ns = ...

local MEDIA = "Interface\\AddOns\\HolyMoly\\Media\\"
local ICON, MOUSE, KEY_HEIGHT, SMALL, GAP = 52, 52, 24, 28, 8
local CLICK_WAIT = 1.5 -- how long a click waits for its cast to begin
local BOUNCE, BURST, SHAKE, FADE = 0.22, 0.45, 0.25, 0.35
local LONGEST = 20 -- a cast whose end never came is dropped after this many seconds
local DEFAULT_X, DEFAULT_Y = 0, -130 -- from the middle of the screen

local GOLD, GREEN, BLUE, VIOLET = { 1, 0.8, 0.3 }, { 0.45, 1, 0.5 }, { 0.6, 0.8, 1 }, { 0.8, 0.55, 1 }
local COLORS = {
	["Renew"] = GREEN, ["Prayer of Mending"] = GREEN, ["Power Word: Shield"] = BLUE,
	["Dispel Magic"] = VIOLET, ["Purify"] = VIOLET, ["Cure Disease"] = VIOLET, ["Abolish Disease"] = VIOLET,
}
local KEYS = { ["shift-"] = "Shift", ["ctrl-"] = "Ctrl", ["alt-"] = "Alt" }

local function Known(value)
	return value ~= nil and not issecretvalue(value)
end

-- The look. Everything that bounces is a frame in the middle of a holder that stays put, so its scale never moves it.
local pop = CreateFrame("Frame", "HolyMolyCastPop", UIParent)
pop:SetSize(380, 84)
pop:SetFrameStrata("HIGH")
pop:SetClampedToScreen(true)
pop:SetMovable(true)
pop:EnableMouse(false)
pop:Hide()

local function Bouncy(width, height)
	local holder = CreateFrame("Frame", nil, pop)
	holder:SetSize(width, height)
	local inner = CreateFrame("Frame", nil, holder)
	inner:SetSize(width, height)
	inner:SetPoint("CENTER")
	inner.holder = holder
	return inner
end

local function Sliced(texture, file, margin)
	texture:SetTexture(MEDIA .. file)
	pcall(texture.SetTextureSliceMargins, texture, margin, margin, margin, margin)
end

local function AddIcon(frame, outside)
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetAllPoints()
	frame.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	-- The gold rim sits in its own frame, above the cast's dark sweep.
	local rim = CreateFrame("Frame", nil, frame)
	rim:SetPoint("TOPLEFT", -outside, outside)
	rim:SetPoint("BOTTOMRIGHT", outside, -outside)
	local gold = rim:CreateTexture(nil, "OVERLAY")
	gold:SetAllPoints()
	Sliced(gold, "Bars\\Frame", 5)
	frame.rim = rim
end

local art = Bouncy(ICON, ICON)
art.holder:SetPoint("CENTER")
local burst = art:CreateTexture(nil, "BACKGROUND", nil, -2)
burst:SetTexture(MEDIA .. "Pop\\Burst")
burst:SetBlendMode("ADD")
burst:SetPoint("CENTER")
local glow = art:CreateTexture(nil, "BACKGROUND", nil, -1)
glow:SetPoint("TOPLEFT", -6, 6)
glow:SetPoint("BOTTOMRIGHT", 6, -6)
Sliced(glow, "Bars\\Glow", 8)
glow:SetBlendMode("ADD")
AddIcon(art, 2)
local sweep = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
sweep:SetAllPoints(art.icon)
sweep:SetDrawBling(false)
sweep:SetDrawEdge(true)
sweep:SetHideCountdownNumbers(true)
art.rim:SetFrameLevel(sweep:GetFrameLevel() + 1)

local mouse = Bouncy(MOUSE, MOUSE)
-- The mouse fills 60% of its texture's width, so it can sit closer than its box.
mouse.holder:SetPoint("RIGHT", art.holder, "LEFT", 4, 0)
local mouseBody = mouse:CreateTexture(nil, "ARTWORK")
mouseBody:SetAllPoints()
mouseBody:SetTexture(MEDIA .. "Pop\\Mouse")
local lit = {} -- mouse button number -> its lit part
for number, name in pairs({ "Left", "Right", "Middle" }) do
	local texture = mouse:CreateTexture(nil, "OVERLAY")
	texture:SetAllPoints()
	texture:SetTexture(MEDIA .. "Pop\\Mouse" .. name)
	lit[number] = texture
end

local key = Bouncy(40, KEY_HEIGHT)
key.holder:SetPoint("RIGHT", mouse.holder, "LEFT", 6, 0)
local keyCap = key:CreateTexture(nil, "ARTWORK")
keyCap:SetAllPoints()
Sliced(keyCap, "Pop\\Key", 10)
local fontFile = GameFontNormal:GetFont()
local keyText = key:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
keyText:SetFont(fontFile, 12, "")
keyText:SetPoint("CENTER", 0, 2)

local name = pop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
name:SetFont(fontFile, 22, "OUTLINE")
name:SetPoint("LEFT", art.holder, "RIGHT", 12, 0)
name:SetWidth(150)
name:SetJustifyH("LEFT")
name:SetWordWrap(false)

-- The last two casts, the newer one first.
local small = {}
for i = 1, 2 do
	small[i] = Bouncy(SMALL, SMALL)
	AddIcon(small[i], 1)
	small[i].holder:SetAlpha(i == 1 and 0.75 or 0.4)
end
small[2].holder:SetPoint("RIGHT", small[1].holder, "LEFT", -6, 0)

-- What is showing: { guid, spell (its name), texture, click, casting, channel, began, landed, cancelled }.
local active
local placing = false

local function StartSweep(cast, sample)
	sweep:Clear()
	sweep:SetReverse(cast.channel and true or false) -- a cast lights the icon up, a channel runs it down
	if sample then
		sweep:SetCooldown(GetTime(), sample)
		return
	end
	local info = cast.channel and UnitChannelInfo or UnitCastingInfo
	local _, _, _, startMs, endMs = info("player")
	if Known(startMs) and Known(endMs) then
		sweep:SetCooldown(startMs / 1000, (endMs - startMs) / 1000)
		return
	end
	local duration = (cast.channel and UnitChannelDuration or UnitCastingDuration)("player")
	if duration then
		sweep:SetCooldownFromDurationObject(duration)
	end
end

local function Show(cast, who, classFile)
	local previous = active and not active.cancelled and active.texture
	if previous and ns.Get("castPopTrail") then
		if small[1].texture then
			small[2].texture = small[1].texture
			small[2].icon:SetTexture(small[2].texture)
		end
		small[1].texture = previous
		small[1].icon:SetTexture(previous)
	elseif not active then
		small[1].texture, small[2].texture = nil, nil
	end
	active = cast
	cast.began = GetTime()

	local color = COLORS[cast.spell] or GOLD
	art.icon:SetTexture(cast.texture)
	art.icon:SetDesaturated(false)
	art.icon:SetVertexColor(1, 1, 1)
	glow:SetVertexColor(color[1], color[2], color[3])
	burst:SetVertexColor(color[1], color[2], color[3])
	burst:SetAlpha(0)
	art:SetPoint("CENTER")
	sweep:Clear()

	local click = cast.click
	local modifier = click and KEYS[click.mods]
	mouse.holder:SetShown(click ~= nil)
	key.holder:SetShown(modifier ~= nil)
	if click then
		for number, texture in pairs(lit) do
			texture:SetShown(number == click.button)
			texture:SetVertexColor(color[1], color[2], color[3])
		end
	end
	if modifier then
		keyText:SetText(modifier)
		local width = math.max(34, keyText:GetStringWidth() + 18)
		key.holder:SetWidth(width)
		key:SetWidth(width)
	end
	for i = 1, 2 do
		small[i].holder:SetShown(small[i].texture ~= nil and ns.Get("castPopTrail"))
	end
	small[1].holder:ClearAllPoints()
	small[1].holder:SetPoint("RIGHT", (modifier and key or click and mouse or art).holder, "LEFT", -GAP, 0)

	-- The name may be secret in combat, which SetText accepts.
	name:SetText(who)
	local classColor = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if classColor then
		name:SetTextColor(classColor.r, classColor.g, classColor.b)
	else
		name:SetTextColor(1, 1, 1)
	end
	pop:SetAlpha(1)
	pop:Show()
end

local function Land()
	if active and not active.landed then
		active.casting, active.channel = false, false
		active.landed = GetTime()
		sweep:Clear()
	end
end

-- The cast was stopped: the icon turns gray, shakes and goes.
local function Cancel()
	if active and not active.landed then
		active.casting, active.channel = false, false
		active.cancelled, active.landed = true, GetTime()
		sweep:Clear()
		art.icon:SetDesaturated(true)
		art.icon:SetVertexColor(1, 0.45, 0.45)
	end
end

local function Finish()
	active = nil
	small[1].texture, small[2].texture = nil, nil
	pop:Hide()
end

-- From small past full size and back (an ease-out with a little overshoot).
local function BounceScale(t)
	if t >= BOUNCE then
		return 1
	end
	local x = t / BOUNCE - 1
	return 0.35 + 0.65 * (1 + 3.6 * x ^ 3 + 2.6 * x ^ 2)
end

local function Animate()
	local cast = active
	if not cast then
		pop:SetAlpha(1)
		return
	end
	local now = GetTime()
	local age = now - cast.began
	local scale = BounceScale(age)
	art:SetScale(scale)
	mouse:SetScale(scale)
	key:SetScale(scale)
	-- The cast before jumps from the big icon's size into its small spot.
	small[1]:SetScale(1 + (ICON / SMALL - 1) * math.max(0, 1 - age / 0.15))

	if not cast.landed then
		glow:SetAlpha(0.6 + 0.3 * math.sin(age * 9))
		if age > LONGEST then
			Finish()
		end
		return
	end
	local since = now - cast.landed
	if cast.cancelled then
		glow:SetAlpha(0)
		local left = math.max(0, 1 - since / SHAKE)
		art:SetPoint("CENTER", math.sin(since * 70) * 5 * left, 0)
	else
		local t = math.min(1, since / BURST)
		local size = ICON * (2.2 + 1.6 * t)
		burst:SetSize(size, size)
		burst:SetAlpha((1 - t) ^ 1.5)
		glow:SetAlpha(1 - 0.5 * t)
	end
	if placing then
		return
	end
	local stay = cast.cancelled and SHAKE or ns.Get("castPopSeconds")
	if since >= stay + FADE then
		Finish()
	elseif since > stay then
		pop:SetAlpha(1 - (since - stay) / FADE)
	end
end

local reportedError = false
local function Safely(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reportedError then
		reportedError = true
		print("Holy Moly cast pop-up error: " .. tostring(err))
	end
end

-- The sent casts by their cast ID (UNIT_SPELLCAST_SENT comes in the same moment as the click, before PostClick), and
-- the last heal-button click.
local sent, sentCount = {}, 0
local lastSent, lastPress

-- A heal-button click that should cast a spell (HealGrid.lua).
function ns.NotePress(button, click)
	lastPress = { button = button, click = click, spell = click.text, time = GetTime() }
	if lastSent and lastSent.time == lastPress.time and not lastSent.press then
		lastSent.press = lastPress
		lastPress.matched = true
	end
end

local function SpellName(spellID)
	local spell = Known(spellID) and C_Spell.GetSpellName(spellID)
	return Known(spell) and spell or nil
end

-- The click behind a cast: the one that came with it, or the last one for the same spell when the two couldn't be
-- matched by cast ID.
local function PressFor(cast, spell)
	if cast and cast.press then
		return cast.press
	end
	local press = lastPress
	if press and not press.matched and GetTime() - press.time <= CLICK_WAIT and (not spell or spell == press.spell) then
		press.matched = true
		return press
	end
end

-- A cast began or went off at once. Returns true when the pop-up shows it.
local function Begin(guid, spellID, casting, channel)
	local spell = SpellName(spellID)
	local source = guid and sent[guid]
	-- A channel's start may come without the cast ID it was sent with.
	if not source and lastSent and (channel or not guid) and GetTime() - lastSent.time <= CLICK_WAIT
		and (not spell or spell == SpellName(lastSent.spellID)) then
		source = lastSent
	end
	if source and source.shown then
		return false
	end
	local press = PressFor(source, spell)
	if not press and not (source and ns.Get("castPop") == "ALL") then
		return false
	end
	spell = spell or (press and press.spell)
	local texture = spell and C_Spell.GetSpellTexture(Known(spellID) and spellID or spell)
	if not texture then
		return false
	end
	if casting and not press then
		local _, _, _, _, _, isTradeskill = UnitCastingInfo("player")
		if Known(isTradeskill) and isTradeskill then
			source.shown = true -- crafting a stack would show every piece; its end must not show it either
			return false
		end
	end
	local who, classFile
	if press then
		who, classFile = UnitName(press.button.unit), press.button.classFile
	elseif issecretvalue(source.target) then
		who = source.target
	else
		who = source.target and source.target:match("^[^%s%-]+") or "" -- the first name, as on the heal buttons
	end
	local cast = { guid = guid, spell = spell, texture = texture, click = press and press.click, casting = casting,
		channel = channel }
	if source then
		source.shown = true
	end
	Show(cast, who, classFile)
	if casting or channel then
		StartSweep(cast)
	end
	return true
end

-- Whether an event's cast is the one showing; an unknown cast ID counts as it.
local function IsActive(guid)
	return active ~= nil and (guid == nil or active.guid == nil or guid == active.guid)
end

local events = CreateFrame("Frame")
local handlers = {}

function handlers.UNIT_SPELLCAST_SENT(target, guid, spellID)
	if sentCount >= 20 then
		wipe(sent)
		sentCount = 0
	end
	lastSent = { target = target, spellID = spellID, time = GetTime() }
	if Known(guid) then
		sent[guid] = lastSent
		sentCount = sentCount + 1
	end
end

function handlers.UNIT_SPELLCAST_START(guid, spellID)
	Begin(guid, spellID, true, false)
end

-- A channel's "went off" can come before or after its start, so one already showing turns into the channel.
function handlers.UNIT_SPELLCAST_CHANNEL_START(guid, spellID)
	local spell = SpellName(spellID)
	if active and not active.casting and GetTime() - active.began < 0.5 and (not spell or spell == active.spell) then
		active.channel, active.landed = true, nil
		StartSweep(active)
	else
		Begin(guid, spellID, false, true)
	end
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(guid, spellID)
	if active and active.casting and IsActive(guid) then
		Land()
	elseif active and (active.channel or (guid and guid == active.guid)) then
		return -- a channel's ticks, or a cast already shown
	elseif Begin(guid, spellID, false, false) then
		Land()
	end
end

function handlers.UNIT_SPELLCAST_CHANNEL_STOP()
	if active and active.channel then
		Land()
	end
end

function handlers.UNIT_SPELLCAST_INTERRUPTED(guid)
	if active and active.casting and IsActive(guid) then
		Cancel()
	end
end

-- Only for the cast itself: clicking another spell meanwhile fails too, with its own cast ID.
function handlers.UNIT_SPELLCAST_FAILED(guid)
	if active and active.casting and guid and guid == active.guid then
		Cancel()
	end
end

-- The end of a cast, good or bad; "went off" may come just after it.
function handlers.UNIT_SPELLCAST_STOP(guid)
	local cast = active
	if cast and cast.casting and IsActive(guid) then
		C_Timer.After(0.2, function()
			if active == cast and cast.casting then
				Cancel()
			end
		end)
	end
end

-- Pushed back by a hit.
function handlers.UNIT_SPELLCAST_DELAYED(guid)
	if active and active.casting and IsActive(guid) then
		StartSweep(active)
	end
end

function handlers.UNIT_SPELLCAST_CHANNEL_UPDATE()
	if active and active.channel then
		StartSweep(active)
	end
end

events:SetScript("OnEvent", function(_, event, _, ...)
	if placing then
		return
	end
	if event == "UNIT_SPELLCAST_SENT" then
		Safely(handlers[event], ...)
	else
		local guid, spellID = ...
		Safely(handlers[event], Known(guid) and guid or nil, spellID)
	end
end)

ns.OnSettingChanged("castPop", function(mode)
	for event in pairs(handlers) do
		if mode == "OFF" then
			events:UnregisterEvent(event)
		else
			events:RegisterUnitEvent(event, "player")
		end
	end
	if mode == "OFF" and not placing then
		Finish()
	end
end)

-- Where it sits: its middle, from the middle of the screen, so a new size keeps the spot.
local function Place()
	local spot = HolyMolyDB.castPopPosition
	local scale = ns.Get("castPopScale")
	pop:SetScale(scale)
	pop:ClearAllPoints()
	pop:SetPoint("CENTER", UIParent, "CENTER", (spot and spot[1] or DEFAULT_X) / scale, (spot and spot[2] or DEFAULT_Y) / scale)
end
ns.OnSettingChanged("castPopScale", Place)

-- Placing it: /holy pop or the settings' button. Sample casts run in a loop while you drag it, size it with the mouse
-- wheel or put it back with a right-click.
local board = CreateFrame("Frame", nil, pop, "BackdropTemplate")
board:SetAllPoints()
board:SetFrameLevel(pop:GetFrameLevel())
board:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
board:SetBackdropColor(0, 0, 0, 0.45)
board:SetBackdropBorderColor(1, 0.8, 0.3, 0.8)
board:Hide()
local hint = board:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
hint:SetPoint("BOTTOM", board, "TOP", 0, 6)
hint:SetText("Drag to move. Mouse wheel: size. Right-click: reset.")
local done = CreateFrame("Button", nil, board, "UIPanelButtonTemplate")
done:SetSize(90, 24)
done:SetPoint("TOP", board, "BOTTOM", 0, -6)
done:SetText("Done")

local SAMPLE_NAMES = { { "Anduin", "PRIEST" }, { "Thrall", "SHAMAN" }, { "Garrosh", "WARRIOR" }, { "Jaina", "MAGE" },
	{ "Valeera", "ROGUE" } }
local SAMPLE_SECONDS, SAMPLE_EVERY = 1.1, 2.2
local sampleIndex, sampleTime = 0, 0

-- Your own clicks, one after the other; the healing ones "cast", the rest go off at once.
local function NextSample()
	local spells = {}
	for _, click in ipairs(ns.clicks) do
		if click.action == "spell" and click.text then
			spells[#spells + 1] = click
		end
	end
	if #spells == 0 then
		spells[1] = { mods = "shift-", button = 3, text = "Power Word: Shield" }
	end
	sampleIndex = sampleIndex + 1
	sampleTime = GetTime()
	local click = spells[(sampleIndex - 1) % #spells + 1]
	local who = SAMPLE_NAMES[(sampleIndex - 1) % #SAMPLE_NAMES + 1]
	local casting = not COLORS[click.text]
	local cast = { spell = click.text, click = click, casting = casting,
		texture = C_Spell.GetSpellTexture(click.text) or "Interface\\Icons\\INV_Misc_QuestionMark" }
	Show(cast, who[1], who[2])
	if casting then
		StartSweep(cast, SAMPLE_SECONDS)
	else
		Land()
	end
end

local function StopPlacing()
	if not placing then
		return
	end
	placing = false
	pop:StopMovingOrSizing()
	pop:EnableMouse(false)
	pop:EnableMouseWheel(false)
	board:Hide()
	Finish()
end
done:SetScript("OnClick", StopPlacing)

function ns.PlaceCastPop()
	if placing then
		StopPlacing()
		return
	end
	if ns.Get("castPop") == "OFF" then
		ns.Set("castPop", "CLICKS")
	end
	if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then
		pcall(HideUIPanel, SettingsPanel)
	end
	placing = true
	active = nil
	pop:EnableMouse(true)
	pop:EnableMouseWheel(true)
	board:Show()
	pop:Show()
	Safely(NextSample)
end

pop:SetScript("OnUpdate", function()
	if placing then
		local age = GetTime() - sampleTime
		if age >= SAMPLE_EVERY then
			Safely(NextSample)
		elseif active and active.casting and age >= SAMPLE_SECONDS then
			Land()
		end
	end
	Safely(Animate)
end)

pop:RegisterForDrag("LeftButton")
pop:SetScript("OnDragStart", function(self)
	self:StartMoving()
end)
pop:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local x, y = self:GetCenter()
	local middleX, middleY = UIParent:GetCenter()
	local scale = self:GetScale()
	HolyMolyDB.castPopPosition = { x * scale - middleX, y * scale - middleY }
	self:SetUserPlaced(false) -- the spot is ours to keep, not the game's layout file's
	Place()
end)
pop:SetScript("OnMouseWheel", function(_, delta)
	local scale = math.floor((ns.Get("castPopScale") + delta * 0.1) * 10 + 0.5) / 10
	ns.Set("castPopScale", math.min(3, math.max(0.5, scale)))
end)
pop:SetScript("OnMouseUp", function(_, mouseButton)
	if placing and mouseButton == "RightButton" then
		HolyMolyDB.castPopPosition = nil
		ns.Set("castPopScale", 1)
		Place()
	end
end)
