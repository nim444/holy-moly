# Changelog

One section per release, newest first. The release workflow uses the section whose heading matches the tag.

## Unreleased

- Heal buttons: Mind Control no longer leaves clicks showing Flash Heal, Renew, Heal or Power Word: Shield as not learned.
- Heal buttons in a 20- or 40-man raid: the tanks first, five to a row (the game's tank role, the raid's main tanks and your /holy tank marks), then your own group, then the other groups, a row each. A tank's button moves out of their group's row. Settings get two more previews, "Raid of 20" and "Raid of 40" (/holy preview 20 and /holy preview 40).
- Cast pop-up, for videos and streams (off by default): a mouse with the button you pressed lit, Shift, Ctrl or Alt beside it, the spell's icon filling up while it casts and bursting when it goes off, and who it is for, with your last two casts small beside it. It shows only when a spell really starts; a cancelled cast turns gray and shakes. "Show my casts" in the settings picks heal-button clicks or every spell; `/holy pop` turns it on and lets you drag it and size it with the mouse wheel.
- Heal buttons in battlegrounds: one small debuff icon at the far left instead of up to three over the name and beside the health text. The colored glow for a debuff you can dispel stays. Dungeons and raids keep the three icons.
- Heal buttons in Warsong Gulch (a battleground of 10 or fewer): two by two and ordered for the fight instead of the 10-man dungeon layout by role. The front line first (whoever you marked with /holy tank, warriors, rogues, then paladins, shamans and druids), a small gap, then the back line (hunters, mages, warlocks, priests and healers), you last. Arathi Basin and Darkspear Islands (up to 15) get the same order with three narrower buttons to a row, about as wide as the spell-rank row. Alterac Valley keeps one row per group.
- Heal buttons: a PvP set of clicks beside the usual ones, with its own spell-rank level. "Use PvP clicks" in the settings turns it on always, in battlegrounds and arenas, or with the Primary or Secondary talents, so switching your spec switches the clicks; chat says which set is on when it changes. The PvP set starts as a copy of your clicks.
- The addon list's description names what Holy Moly does now (heal buttons with spell ranks, line buttons, low-mana warnings) instead of the old timers panel and heal report. New README with current screenshots.
- Line buttons: about ten lines per button instead of three to five, some of them funny again (none claim deaths or threaten anyone). Low mana lines, the button's and the one after a fight, start with the skull marker and LOW MANA in capitals. The Dispels lines no longer mention curses or poisons, which a priest can't remove.
- Heal buttons: the health text on the right has two lines, the health they have in white over the health they are missing in red ("1.2K" over "-600"), level with the name and mana line. "Dead" and "Offline" stay one line; both lines hide at full health.
- Heal buttons: each spell-rank level shows a PvP rank badge left of its name, low to high (ranks 1, 4, 7, 10 and 14), in colour on the chosen level and gray on the others; text only where the client lacks the badges.
- The box: deaths are counted by Holy Moly instead of Blizzard's meter, which also counted a hunter's Feign Death. Someone counts as dead after 10 seconds dead (not in Feign Death) or when still dead as the fight ends; each death once. The count shows during fights too and survives a /reload.
- Heal buttons: a role mark left of the class icon for everyone: the tank's shield (moved from the right, where it covered the missing health), a cross for healers and a sword for damage dealers.
- Heal buttons: the name is a size smaller, with a mana line under it for mana users: percent and mana left ("72% · 3.1K"), orange under the low-mana threshold, also in combat.
- Heal buttons: the spell-rank selector has five levels, Low, Low+, Mid, Mid+ and High, coloured green to red. Low, Mid and High cast the same ranks as before; Low+ and Mid+ sit half way between (Flash Heal 3 and 6, Renew and Power Word: Shield 4 and 8). The selector now hides outside a party or raid, like the heal buttons.
- Heal buttons: a Low / Mid / High spell-rank selector above the buttons. Low and Mid cast a lower rank of Flash Heal, Lesser Heal, Heal, Greater Heal, Renew and Power Word: Shield (a quarter and half way up the ranks you know) to save mana; High casts the top rank. Switches in combat too; the tooltip lists the exact ranks; the choice is saved.
- Settings: two previews, "Party of 5" and "Raid of 10" (/holy preview 10). The preview opens left of the settings when there is no room on the right, and prints an error instead of staying empty.
- Heal buttons in a 10-man (a raid of 10 or fewer): laid out by role. Each tank alone and full width on its own row, then the healers two by two (you always count as one), then the damage dealers two by two. Bigger raids keep one row per group.
- Box v2: new report lines with raid markers: green triangle for Healing, yellow star for Shields, purple diamond for Dispels, orange circle for Supplies. Three lines each, picked at random.
- Box v2: the Healing report no longer mentions deaths, and the "Name who you kept up" setting is gone.
- Box v2: Report > Healing works after a wipe. When the game keeps the death list secret, the line goes out without the death note instead of not at all; if nothing fits, it says so in chat.
- Buff check: when two or more people need Fortitude, Spirit or Shadow Protection and you carry a Sacred Candle, the button casts the group Prayer version on that party; otherwise the single-target buff. The tooltip shows the candles left.
- Box v2: a fight timer in the header, counting up during a fight and then showing how long the last one took.
- Settings: the HoT and shield panel checkboxes are gone with the panel; the Buff check description gives each buff's reminder time.
- Box v2: a compact box. Healing, Shields, Dispels and Deaths (with how many you raised) in two columns; "Send to" S/Y/P/R; four line buttons: Report (a menu: Healing, Shields or Dispels, with real numbers), Supplies (asks for mana potions, flasks or elixirs), Thanks (a menu: during the run or at the end) and Low mana (every line starts "Low mana:").
- Lines rewritten in a calm healer's voice. The Healing report never says nobody died when someone did: it says "3 went down, 3 got back up." from the real deaths and your Resurrection casts.
- The HoT and shield panel under the box and the box's mana rows are gone (your mana stays on the heal buttons' bar and your own mana bar). The low-mana message after a fight starts with "Low mana:" too.
- Buff reminders: Shadow Protection (10 minutes) shows at 1 minute left instead of 5; Fortitude and Divine Spirit (1 hour in Forever) at 5 minutes; Fear Ward once it is gone.
- Heal buttons: a Prayer of Mending icon on the button of whoever holds yours, with the jumps left in its corner, moving as it jumps. Read from the buff itself; if the game keeps it secret in combat, the icon hides and chat says so once.
- The box: the healing total shows millions as "1.2M" instead of "1223K".
- Heal buttons in a raid: one row per group, your own group on the top row, then a small gap and the other groups, so you heal your group first and still see everyone. A group change during a fight moves the buttons when it ends.
- Heal buttons: a button turns gray while that person is out of range (about 40 yards, your heals' range), also in combat. "Gray when out of range" in the settings, on by default.
- Heal buttons: Alt + left click sends "<name>, come close to me! You are out of my range!" to the box's social-row chat (Yell by default). "Tell them to come close" is a choice for every click.
- Heal buttons: debuffs you can dispel show on the button, also in combat: a glow in the debuff's color (Magic blue, Disease brown, Curse purple, Poison green) and up to three of their icons with the time left, drawn by the game itself the way X-Perl does it. "Debuffs you can dispel" in the settings, on by default; the preview shows two.
- Heal buttons: Ctrl + left click casts Dispel Magic and Ctrl + right click Abolish Disease (Cure Disease until it is learned), each changeable in the settings, next to the Shift clicks.
- Mana bar: your mana as its own bar too, in and out of a group, dragged anywhere, with a width setting (100 to 500). Both it and the heal buttons' mana bar can be turned off in the settings' Mana section.
- Heal buttons: your mana on the top row, above the tank: a blue bar that turns orange under the low-mana threshold (20% by default), with your mana percent and what's missing ("-850", or "Full"). Display only, no clicks.
- The box: a social row along the bottom replaces the speaker and drink buttons. S, Y, P and R pick Say, Yell, Party or Raid; Report, Bill, Thanks and Drink each send one of 20 short lines with the star icon, names only in some. The report no longer turns into the bill by chance.
- The box: its details (healing per spell, who you healed, recent fights) show only while you hold Alt over it, like the heal buttons.
- Low mana: the "wait for me" line after a fight also does the /oom emote ("Also /oom" in the settings, on by default).
- Low mana: when a fight ends with your mana under the low-mana threshold, a random line in party, raid or instance chat asks the group to wait before the next pull, with your mana percent ("Ask the group to wait" in the settings, on by default, at most every 20 seconds).
- Heal report: half the time it sends the bill: what the healing cost in mana, with tips in gold and mana potions, flasks and elixirs welcome as donations (20 new lines).
- Heal buttons: a Preview button in the settings shows a sample party (tank, a low one with a gold flash, a dead one) in the chosen bar style, width, size and threshold, until the settings close; `/holy preview` shows it where the heal buttons sit, for screenshots.
- Heal buttons: three bar styles in the settings: 1. Classic, 2. Gilded (our own textures: a brushed bar with a sheen in a thin gold frame, a spark at the edge of the health, a gold flash when your heal from a button lands), 3. Gilded with class colors. Gilded is the new default.
- Heal buttons: Shift-click the minimap button, or type `/holy heals`, to turn them on or off (in combat it happens when the fight ends).
- Heal buttons: new click defaults covering six spells: left Flash Heal, Shift + left Lesser Heal, middle Renew, Shift + middle Power Word: Shield, right Penance, Shift + right the biggest heal. Clicks still on the old defaults move to the new ones; clicks you picked yourself stay.
- Heal buttons: the tooltip shows only while you hold Alt over a button, so it no longer covers the grid while healing.
- Heal buttons: Shift + right click and Shift + middle click, each with its own spell in the settings (Dispel Magic and Cure Disease to start).
- Heal buttons: the health someone is missing ("-600") instead of their health and percent, hidden at full health, so you see what a heal has to fill.
- Heal buttons: a class icon before each name.
- Heal buttons: a Width setting (80 to 260, default 120) in Options > AddOns > Holy Moly; a change in combat waits for the fight to end.

- Heal report: healing only (no shield number), a star instead of the moon and a second star between its two halves, names together as `[A, B, C]`, and many more random lines.
- Heal buttons: a Renew timer next to Weakened Soul (15 s from your click in combat, read from the buff out of combat).
- Weakened Soul in combat: the heal buttons time it from your own Power Word: Shield click (15 s), since Forever blocks debuff reads in combat; no more Lua errors from it.
- Weakened Soul: shows on others in combat again (a secret "is this you" check broke it and caused a Lua taint message).
- Heal buttons: the Weakened Soul timer sits on top of the button and the name no longer moves for it.
- Heal buttons: names and health stay fully readable while a bar is faint.
- Weakened Soul: other debuffs you put on yourself no longer show as Weakened Soul (heal buttons and timers panel).
- Heal buttons: a small Holy Moly icon to drag them instead of the "Holy Moly heals" title.
- Heal buttons: twice as wide, with health and percent ("1.2K 85%"); in a party the tank gets the first row to themselves, everyone else two by two under them.
- Heal buttons: Weakened Soul shows at the left of a button with its countdown, so you see when you can shield again.
- Report: one line instead of two, the names in [brackets], and more lines to pick from.
- Buff check: Fear Ward (3 minutes in Forever) shows once it is gone, not all the time.
- Heal buttons: their own size setting, apart from the box's.
- Heal buttons: the tank has a blue border and a shield mark (the tank role, a raid's main tank, or whoever you
  mark with `/holy tank`; `/holy tank clear` clears the marks).
- Heal buttons: a grid with a button for each party or raid member, the missing health in red, faint while they
  are fine and with a red border under 30% health (set in the options). Left click casts Flash Heal on them, right click a bigger heal,
  middle click Renew,
  Shift + left click Power Word: Shield, also in combat. Drag the grid by its title.
- What each click on a heal button casts can be changed in the settings (any Priest heal you know, the biggest
  heal, or targeting). Until Flash Heal is learned (level 20) it casts Lesser Heal; any other spell not learned yet casts the
  biggest heal.
- `/holy check`: prints what each heal-button click is set to and, for a minute, the spell and rank each click
  really casts.
- Minimap button with the Holy Moly logo: a click shows or hides the box, a right-click opens the settings; drag it
  around the minimap. It can be turned off in the settings.
- The settings page is grouped into sections: box, reports, heal buttons, timers and buffs, mana.
- Buff check: the button also shows when a buff has under 5 minutes left, so you can rebuff before it drops; the
  tooltip lists who is running out and how long they have.

## 0.4.0

- Settings page in Options > AddOns > Holy Moly (also `/holy config`, or right-click Holy Moly in the minimap's
  addon menu): lock and size the box, where the speaker button reports (yell, say or group chat), the "kept up"
  line, and on/off switches for timers, dispels, buff check, low-mana warning and fight history.
- Dispel alerts: debuffs you can remove show first in the timers panel, with a red border.
- Low-mana warning: the mana bar glows red below a threshold (20% by default), also in combat.
- Overheal per spell in the box's tooltip, when Blizzard's meter reports it.
- Recent fights in the tooltip: the last five fights with healing, shields and length, and how the last one
  compares to the one before.
- The trash button asks before resetting.

## 0.3.0

- Renamed to Holy Moly, with its own logo in the AddOn List.
- HoT and shield timers: your Renews, shields, other HoTs and Weakened Soul on each group member, with the
  game's own cooldown sweep.
- Healing per spell, with icons and shares, in the box's tooltip.
- New look: Blizzard's dark dialog background with the gold border, the Priest icon and a gold title.

## 0.2.0

- Dispels and group deaths in the box.
- Mana bar, mana used per fight and mana per minute, and a drink button that asks the group to wait.
- Buff check: out-of-combat buttons for missing Priest buffs.
- The speaker button yells one of several Priest lines and names the three others you kept up.

## 0.1.0

- First version: healing and absorb totals from Blizzard's damage meter, who you healed, and a button to
  announce your totals.
