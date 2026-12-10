-- Settings: the saved variables, their defaults, and Holy Moly's page in Blizzard's Options > AddOns panel.
--
-- Loads first. The other files read values with ns.Get(key) and react to changes with ns.OnSettingChanged(key, fn).
-- Everything is ready on ADDON_LOADED, before any PLAYER_LOGIN handler runs.

local addonName, ns = ...

local DEFAULTS = {
	lock = false,
	scale = 1,
	minimapButton = true,
	reportChannel = "YELL", -- the social row's chat: "SAY", "YELL", "PARTY" or "RAID" (old saves may say "GROUP")
	timers = false, -- box v2: the panel under the box is gone (migrated off once, see MigrateBoxV2)
	dispels = true,
	buffCheck = true,
	healGrid = true,
	healGridScale = 1,
	healGridWidth = 120, -- one heal button's width; a party's tank row spans two
	healGridStyle = "GILDED", -- "CLASSIC", "GILDED" or "CLASS" (gilded with class colors), see HealGrid.lua
	healGridPercent = 30,
	healRank = "HIGH", -- the spell ranks the heal clicks cast: "LOW", "LOWPLUS", "MID", "MIDPLUS" or "HIGH" (the selector)
	healLeft = "Flash Heal", -- a spell name, "BIGGEST" (the biggest heal known) or "TARGET"
	healShiftLeft = "Lesser Heal",
	healMiddle = "Renew",
	healShiftMiddle = "Power Word: Shield",
	healRight = "Penance", -- the biggest heal until it is learned
	healShiftRight = "BIGGEST",
	healCtrlLeft = "Dispel Magic",
	healCtrlRight = "Abolish Disease", -- Cure Disease until it is learned
	healAltLeft = "COMECLOSE", -- the "come close, you are out of my range" line (HealGrid.lua)
	healGridRange = true, -- the heal buttons gray out beyond about 40 yards
	healGridDebuffs = true, -- the glow and icons of debuffs you can dispel on the heal buttons (HealGrid.lua)
	lowMana = true,
	lowManaPercent = 20,
	lowManaTell = true, -- after a fight under the threshold, ask the group to wait (Mana.lua)
	lowManaOom = true, -- and do the /oom emote with it
	gridMana = true, -- your mana on the heal buttons' top row (HealGrid.lua)
	manaBar = true, -- your mana as its own bar, dragged anywhere (HealGrid.lua)
	manaBarWidth = 220,
	history = true,
	castPop = "OFF", -- the cast pop-up for videos (CastPop.lua): "OFF", "CLICKS" (heal-button clicks) or "ALL" (every spell)
	castPopScale = 1,
	castPopSeconds = 1,
	castPopTrail = true,
	pvpClicks = "NEVER", -- when the PvP click set is on: "NEVER", "ALWAYS", "BATTLEGROUND", "PRIMARY" or "SECONDARY"
}

-- The settings a second, PvP set has: the clicks and the spell-rank level. Each gets a "pvp" twin ("healLeft" ->
-- "pvpHealLeft") with the same default; ns.ClickKey picks the twin while the PvP clicks are on.
local CLICK_KEYS = {
	"healRank", "healLeft", "healShiftLeft", "healMiddle", "healShiftMiddle", "healRight", "healShiftRight",
	"healCtrlLeft", "healCtrlRight", "healAltLeft",
}
local function PvpKey(key)
	return "pvp" .. key:sub(1, 1):upper() .. key:sub(2)
end
for _, key in ipairs(CLICK_KEYS) do
	DEFAULTS[PvpKey(key)] = DEFAULTS[key]
end

-- Spells the heal buttons' clicks can cast, offered in the dropdowns when the player knows them.
local CLICK_SPELLS = {
	"Flash Heal", "Greater Heal", "Heal", "Lesser Heal", "Renew", "Power Word: Shield", "Prayer of Mending",
	"Binding Heal", "Penance", "Circle of Healing", "Dispel Magic", "Purify", "Cure Disease", "Abolish Disease",
	"Resurrection",
}

local listeners = {}

-- The click defaults before 11 Nov 2026 (the second set). A saved click still on its old default moves to the new
-- one; a click someone picked themselves stays. Runs once, before the panel registers the settings.
local OLD_CLICK_DEFAULTS = {
	healRight = "BIGGEST",
	healShiftLeft = "Power Word: Shield",
	healShiftRight = "Dispel Magic",
	healShiftMiddle = "Cure Disease",
}
local CLICK_DEFAULTS_VERSION = 2

local function MigrateClickDefaults()
	if (HolyMolyDB.clickDefaults or 1) >= CLICK_DEFAULTS_VERSION then
		return
	end
	local settings = HolyMolyDB.settings
	for key, old in pairs(OLD_CLICK_DEFAULTS) do
		if settings[key] == old then
			settings[key] = nil
		end
	end
	HolyMolyDB.clickDefaults = CLICK_DEFAULTS_VERSION
end

-- Box v2 (December 2026) drops the HoT and shield panel under the box; turn it off once for saves that had it on.
local function MigrateBoxV2()
	if HolyMolyDB.boxV2 then
		return
	end
	if HolyMolyDB.settings then
		HolyMolyDB.settings.timers = nil
	end
	HolyMolyDB.boxV2 = true
end

-- The PvP set (5 Dec 2026) starts as a copy of the clicks and rank level someone already has, once.
local function MigratePvpClicks()
	if HolyMolyDB.pvpCopied then
		return
	end
	local settings = HolyMolyDB.settings
	for _, key in ipairs(CLICK_KEYS) do
		if settings[PvpKey(key)] == nil then
			settings[PvpKey(key)] = settings[key]
		end
	end
	HolyMolyDB.pvpCopied = true
end

function ns.Get(key)
	local settings = HolyMolyDB and HolyMolyDB.settings
	if settings and settings[key] ~= nil then
		return settings[key]
	end
	return DEFAULTS[key]
end

-- fn(value) runs when the setting changes in the panel, and once at login with the saved value.
function ns.OnSettingChanged(key, fn)
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], fn)
end

local function Notify(key, value)
	for _, fn in ipairs(listeners[key] or {}) do
		-- One broken listener must not stop the others (this also runs at load, before the player exists).
		local ok, err = pcall(fn, value)
		if not ok then
			print(("Holy Moly: applying the %s setting failed: %s"):format(key, tostring(err)))
		end
	end
end

-- The active talent group: 1 for the Primary talents, 2 for the Secondary (dual spec).
local function TalentGroup()
	for _, get in ipairs({ GetActiveTalentGroup or false,
		C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or false }) do
		if get then
			local ok, group = pcall(get, false, false)
			if ok and type(group) == "number" then
				return group
			end
		end
	end
	return 1
end

-- Whether the heal buttons use the PvP click set right now, from the "Use PvP clicks" setting.
function ns.PvpClicksOn()
	local when = ns.Get("pvpClicks")
	if when == "ALWAYS" then
		return true
	elseif when == "BATTLEGROUND" then
		local _, kind = IsInInstance()
		return kind == "pvp" or kind == "arena"
	elseif when == "PRIMARY" or when == "SECONDARY" then
		return TalentGroup() == (when == "PRIMARY" and 1 or 2)
	end
	return false
end

-- A click or rank setting of the set in use: "healLeft", or "pvpHealLeft" when pvp is true.
function ns.ClickKey(key, pvp)
	return pvp and PvpKey(key) or key
end

-- When the PvP clicks are on, for chat and /holy check.
function ns.PvpClicksWhen()
	local when = ns.Get("pvpClicks")
	return (when == "ALWAYS" and "always") or (when == "BATTLEGROUND" and "in battlegrounds and arenas")
		or (when == "PRIMARY" and "with the Primary talents") or (when == "SECONDARY" and "with the Secondary talents")
		or "never"
end

local category, layout
local registered = {} -- key -> the panel's setting object

function ns.OpenSettings()
	if category then
		Settings.OpenToCategory(category:GetID())
	end
end

local function AddSetting(key, varType, label, tooltip, makeControl)
	local setting = Settings.RegisterAddOnSetting(category, "HOLYMOLY_" .. key:upper(), key, HolyMolyDB.settings,
		varType, label, DEFAULTS[key])
	setting:SetValueChangedCallback(function(_, value)
		Notify(key, value)
	end)
	registered[key] = setting
	makeControl(setting, tooltip)
end

-- Changes a setting from code (a slash command or a click), through the panel's setting when there is one so the
-- panel shows the new value; its callback saves it and tells the listeners.
function ns.Set(key, value)
	local setting = registered[key]
	if setting then
		setting:SetValue(value)
	else
		HolyMolyDB.settings[key] = value
		Notify(key, value)
	end
end

local function Checkbox(key, label, tooltip)
	AddSetting(key, Settings.VarType.Boolean, label, tooltip, function(setting)
		Settings.CreateCheckbox(category, setting, tooltip)
	end)
end

local function Slider(key, label, tooltip, minValue, maxValue, step, format)
	AddSetting(key, Settings.VarType.Number, label, tooltip, function(setting)
		local options = Settings.CreateSliderOptions(minValue, maxValue, step)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, format)
		Settings.CreateSlider(category, setting, options, tooltip)
	end)
end

-- choices: a list of { value, label }, or a function returning one (called each time the dropdown opens).
local function Dropdown(key, label, tooltip, choices)
	AddSetting(key, Settings.VarType.String, label, tooltip, function(setting)
		local function GetOptions()
			local container = Settings.CreateControlTextContainer()
			for _, choice in ipairs(type(choices) == "function" and choices() or choices) do
				container:Add(choice[1], choice[2])
			end
			return container:GetData()
		end
		Settings.CreateDropdown(category, setting, GetOptions, tooltip)
	end)
end

-- The heal buttons' click choices: the biggest heal, targeting, and the spells from CLICK_SPELLS the player knows
-- (plus the saved one, so the dropdown can always show it).
local function ClickChoices(key)
	return function()
		local choices = { { "BIGGEST", "Biggest heal you know" }, { "TARGET", "Target them" },
			{ "COMECLOSE", "Tell them to come close" } }
		for _, spell in ipairs(CLICK_SPELLS) do
			if ns.Knows(spell) then
				choices[#choices + 1] = { spell, spell }
			elseif spell == ns.Get(key) then
				choices[#choices + 1] = { spell, spell .. " (not learned yet)" }
			end
		end
		return choices
	end
end

-- A button row in the panel; quietly left out on a client without settings buttons (/holy preview still works).
local function Button(label, buttonText, tooltip, onClick)
	if CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer(label, buttonText, onClick, tooltip, true))
	end
end

local function Header(name)
	layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name))
end

local function Percent(value)
	return ("%d%%"):format(value)
end

local function RegisterPanel()
	category, layout = Settings.RegisterVerticalLayoutCategory("Holy Moly")

	Header("Box")
	Checkbox("lock", "Lock the box", "Stops the box and the heal buttons from being dragged.")
	Slider("scale", "Size", "Makes the box and everything under it bigger or smaller. The heal buttons have their own size.", 0.6, 1.6,
		0.05, function(value) return Percent(value * 100 + 0.5) end)
	Checkbox("history", "Recent fights", "Your last fights in the box's tooltip, with a comparison to the one before.")
	Checkbox("minimapButton", "Minimap button", "Holy Moly's button on the minimap: a click shows or hides the box, a right-click opens these settings. Drag it around the minimap.")

	Header("Reports")
	Dropdown("reportChannel", "Line buttons send to", "Where the Report, Supplies, Thanks and Low mana buttons on the box send their lines. The S, Y, P and R letters on the box change it too.", {
		{ "SAY", "Say" },
		{ "YELL", "Yell" },
		{ "PARTY", "Party (instance chat in a finder group)" },
		{ "RAID", "Raid (party chat outside a raid)" },
	})

	Header("Heal buttons")
	Checkbox("healGrid", "Heal buttons", "A button for each party or raid member that lights up red below the threshold. Click it to heal them, also in combat. Hold Alt over a button to see what each click does. Shift-click the minimap button or type /holy heals to turn them on or off quickly (in combat it happens when the fight ends).")
	Dropdown("healGridStyle", "Bar style", "How the heal buttons' bars look. Gilded: a textured bar in a thin gold frame, a spark at the edge of the health and a gold flash when your heal lands.", {
		{ "CLASSIC", "1. Classic" },
		{ "GILDED", "2. Gilded" },
		{ "CLASS", "3. Gilded, class colors" },
	})
	Button("Preview", "Party of 5", "Shows a sample party with the chosen bar style, width, size and threshold beside these settings, until you close them or click again. /holy preview shows it where the heal buttons sit, for screenshots.", function()
		ns.TogglePreview(true, 5)
	end)
	Button("Preview 10-man", "Raid of 10", "Shows a sample 10-man: each tank on its own row, then the healers and the damage dealers two by two. /holy preview 10 shows it where the heal buttons sit.", function()
		ns.TogglePreview(true, 10)
	end)
	Button("Preview 20-man", "Raid of 20", "Shows a sample 20-man: the tanks on the top row, your group under them, then the other groups, a row each. /holy preview 20 shows it where the heal buttons sit.", function()
		ns.TogglePreview(true, 20)
	end)
	Button("Preview 40-man", "Raid of 40", "Shows a sample 40-man, laid out like the 20-man with eight groups. /holy preview 40 shows it where the heal buttons sit.", function()
		ns.TogglePreview(true, 40)
	end)

	Slider("healGridScale", "Size", "Makes the heal buttons bigger or smaller, apart from the box.", 0.6, 2, 0.05,
		function(value) return Percent(value * 100 + 0.5) end)
	Slider("healGridWidth", "Width", "How wide each heal button is, for longer names or a narrower grid. In a party the tank's button spans two. A change made in combat waits for the fight to end.",
		80, 260, 10, function(value) return ("%d"):format(value) end)
	Slider("healGridPercent", "Low-health threshold", "The health percent where a heal button lights up.", 10, 60, 5,
		Percent)
	Dropdown("healLeft", "Left click", "What a left click on a heal button casts.", ClickChoices("healLeft"))
	Dropdown("healShiftLeft", "Shift + left click", "What a left click with Shift held casts on a heal button.",
		ClickChoices("healShiftLeft"))
	Dropdown("healMiddle", "Middle click", "What a middle click on a heal button casts.", ClickChoices("healMiddle"))
	Dropdown("healShiftMiddle", "Shift + middle click", "What a middle click with Shift held casts on a heal button.",
		ClickChoices("healShiftMiddle"))
	Dropdown("healRight", "Right click", "What a right click on a heal button casts.", ClickChoices("healRight"))
	Dropdown("healShiftRight", "Shift + right click", "What a right click with Shift held casts on a heal button.",
		ClickChoices("healShiftRight"))
	Dropdown("healCtrlLeft", "Ctrl + left click", "What a left click with Ctrl held casts on a heal button.",
		ClickChoices("healCtrlLeft"))
	Dropdown("healCtrlRight", "Ctrl + right click", "What a right click with Ctrl held casts on a heal button.",
		ClickChoices("healCtrlRight"))
	Dropdown("healAltLeft", "Alt + left click", "What a left click with Alt held does on a heal button. \"Tell them to come close\" sends \"<name>, come close to me! You are out of my range!\" to the chat the box's S, Y, P and R letters pick (Yell by default).",
		ClickChoices("healAltLeft"))
	Checkbox("healGridRange", "Gray when out of range", "A heal button turns gray while that person is beyond about 40 yards, the range of your heals. Works in combat.")
	Checkbox("healGridDebuffs", "Debuffs you can dispel", "A glow in the debuff's color around a heal button (Magic blue, Disease brown, Curse purple, Poison green) and up to three icons of debuffs you can remove, with their time left. In battlegrounds one small icon at the left, so the name and health stay readable. Works in combat. A change made in combat waits for the fight to end.")

	Header("PvP clicks")
	Dropdown("pvpClicks", "Use PvP clicks", "A second set of clicks and spell-rank level for PvP: set both sets once and Holy Moly switches between them. Never: always the clicks above. Always: always the PvP clicks below. In battlegrounds and arenas: the PvP clicks there, the clicks above everywhere else. With the Primary or Secondary talents: the PvP clicks while that talent spec is active, so switching your spec switches the clicks. Chat says which set is on when it changes; a change in combat waits for the fight to end.", {
		{ "NEVER", "Never" },
		{ "ALWAYS", "Always" },
		{ "BATTLEGROUND", "In battlegrounds and arenas" },
		{ "PRIMARY", "With the Primary talents" },
		{ "SECONDARY", "With the Secondary talents" },
	})
	for _, click in ipairs({
		{ "healLeft", "left click" }, { "healShiftLeft", "Shift + left click" }, { "healMiddle", "middle click" },
		{ "healShiftMiddle", "Shift + middle click" }, { "healRight", "right click" },
		{ "healShiftRight", "Shift + right click" }, { "healCtrlLeft", "Ctrl + left click" },
		{ "healCtrlRight", "Ctrl + right click" }, { "healAltLeft", "Alt + left click" },
	}) do
		local key = PvpKey(click[1])
		Dropdown(key, "PvP " .. click[2], ("What a %s on a heal button does while the PvP clicks are on."):format(click[2]),
			ClickChoices(key))
	end

	Header("Cast pop-up (for videos)")
	Dropdown("castPop", "Show my casts", "A pop-up that shows people watching what you click: a mouse with the button you pressed lit, Shift, Ctrl or Alt beside it, the spell's icon filling up while it casts, and who it is for. It shows only when a spell really starts. Every spell: casts from your action bars too, without the mouse.", {
		{ "OFF", "Off" },
		{ "CLICKS", "Heal button clicks" },
		{ "ALL", "Every spell" },
	})
	Button("Move and size", "Place it", "Closes these settings and shows sample casts: drag the pop-up where you want it and turn the mouse wheel over it for the size, then click Done. /holy pop does the same.", function()
		ns.PlaceCastPop()
	end)
	Slider("castPopScale", "Size", "How big the cast pop-up is.", 0.5, 3, 0.1,
		function(value) return Percent(value * 100 + 0.5) end)
	Slider("castPopSeconds", "Stays for", "How long the pop-up stays after the spell goes off, before it fades.", 0.5, 4, 0.25,
		function(value) return ("%.2f s"):format(value) end)
	Checkbox("castPopTrail", "Show the last two casts", "Your last two casts beside the pop-up, small and faded, while it is showing.")

	Header("Buffs")
	Checkbox("buffCheck", "Buff check", "Out of combat, buttons under the box for Priest buffs someone in the group is missing or about to lose: Fortitude and Divine Spirit at 5 minutes left (they last 1 hour), Shadow Protection at 1 minute (it lasts 10), Fear Ward once it is gone.")

	Header("Mana")
	Checkbox("manaBar", "Mana bar", "Your mana as its own bar, in and out of a group: blue, orange under the low-mana threshold, with your mana percent and what's missing (\"-850\", or \"Full\"). Drag it to move it.")
	Slider("manaBarWidth", "Mana bar width", "How wide your own mana bar is.", 100, 500, 10,
		function(value) return ("%d"):format(value) end)
	Checkbox("gridMana", "Mana on the heal buttons", "The same mana bar on the heal buttons' top row, above the tank (shows in a group).")
	Checkbox("lowMana", "Low-mana warning", "The mana bar glows red below the threshold, also in combat.")
	Slider("lowManaPercent", "Low-mana threshold", "The mana percent where the warning starts. The heal buttons' mana lines turn orange under it too.", 10, 50, 5, Percent)
	Checkbox("lowManaTell", "Ask the group to wait", "When a fight ends with your mana under the threshold, a random line in party, raid or instance chat asks them to wait for you before the next pull, with your mana percent. At most every 20 seconds.")
	Checkbox("lowManaOom", "Also /oom", "Does the /oom emote along with the line, so your character says it is out of mana too.")

	Settings.RegisterAddOnCategory(category)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loaded)
	if loaded ~= addonName then
		return
	end
	self:UnregisterEvent("ADDON_LOADED")
	HolyMolyDB = HolyMolyDB or {}
	HolyMolyDB.settings = HolyMolyDB.settings or {}
	HolyMolyDB.healed = HolyMolyDB.healed or {}
	HolyMolyDB.history = HolyMolyDB.history or {}
	HolyMolyDB.tanks = HolyMolyDB.tanks or {}
	HolyMolyDB.deathLog = HolyMolyDB.deathLog or {}
	HolyMolyDB.downNow = HolyMolyDB.downNow or {}
	MigrateClickDefaults()
	MigrateBoxV2()
	MigratePvpClicks()
	local ok, err = pcall(RegisterPanel)
	if not ok then
		print("Holy Moly: the settings page could not be added: " .. tostring(err))
	end
	for key in pairs(DEFAULTS) do
		Notify(key, ns.Get(key))
	end
end)
