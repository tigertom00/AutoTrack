# AutoTrack

A small World of Warcraft: Forever addon, mainly for hunters. When you target an enemy, it switches your tracking to the matching Track spell so the **Improved Tracking** talent's damage bonus applies.

| Target type | Tracking |
| --- | --- |
| Beast | Track Beasts |
| Demon | Track Demons |
| Dragonkin | Track Dragonkin |
| Elemental | Track Elementals |
| Giant | Track Giants |
| Humanoid | Track Humanoids |
| Undead | Track Undead |

## When it switches

- Only on hunters with points in Improved Tracking (any rank; re-checked on respec and dual spec swaps).
- In or out of combat, but only when the global cooldown is free and you are not casting, so it never cuts into a cast. If you are busy it retries every 0.2 s until you change target.
- Nothing happens for dead or friendly targets, types without a Track spell (Mechanical, Critter), Track spells you haven't learned, or when the right tracking is already on.

## Limits

- **Switching is open world only.** Inside dungeons and raids the game hides the target's creature type, name and GUID from addons (secret values), even out of combat, so the addon can't tell what you are targeting there and doesn't switch there; the reminders below help you set it by hand.
- Each switch costs a global cooldown.
- Uses English creature type names, so it needs an English client.
- If tracking fails to change three times in a row, it pauses and says so in chat.

## Reminders in dungeons and raids

Because the switch can't work in instances, AutoTrack reminds you instead (only with points in Improved Tracking):

- **On entering** a dungeon or raid: a raid-warning style message with the suggested Track spell and what is active now, for example "Stratholme, living side: Track Undead (now: Track Beasts)". Chat also lists the other useful types there and what they are for. Once per instance, and again in a wing or part where another type is better; a reload inside doesn't repeat it.
- **While inside with no creature tracking, or still the one you came in with when another is better:** a pulsing message near the top of the screen until you pick a Track spell. Click it to switch to the suggestion, Shift+drag to move it, right-click to hide it for this instance. If you pick a different Track spell yourself, it leaves you alone.

### Where the suggestions come from

- **Classic dungeons and raids:** the type with the largest share of the enemies' total health, counted from the [CMaNGOS classic database](https://github.com/cmangos/classic-db). Forever may have changed some of them.
- **New Forever dungeons and raids:** the types of their mobs on Wowhead. How many of each there are isn't known, so these are less certain.
- If you haven't learned the best Track spell yet, it suggests the next one on the list that you know.

The list is in `Instances.lua` and easy to change.

## Titan Panel

AutoTrack adds a Titan Panel plugin (it's a LibDataBroker data source, so other LDB bars work too). Add it from Titan's plugin list: right-click the bar → **Plugins** → **AutoTrack**.

- The bar shows the icon and name of your active tracking spell (`Beasts`, `Herbs`, …), or `none`.
- **Left-click** opens the tracking menu. At the top are your tracking spells, one at a time: the hunter Track spells, and under **Gathering** Find Herbs, Find Minerals and the like if you have the profession. Below are two submenus of on/off checkboxes for the minimap markers: **Town** (Flight Master, Innkeeper, Banker, …) and **Quests & map** (quest markers, points of interest, target, digsites).
- **Right-click** (hunters) opens AutoTrack's settings: the automatic switch, the dungeon reminder and the message on entering an instance.
- Hovering shows the active tracking, whether the automatic switch is on and, in a dungeon or raid, the suggested tracking. The tracking menu marks it too.

The plugin works on every class, so it's handy for gathering tracking too. On a hunter with the automatic switch on, targeting an enemy switches back to creature tracking. Turn the automatic switch off from the right-click menu while you gather.

## Commands

| Command | What it does |
| --- | --- |
| `/autotrack` | Status and switches this session |
| `/autotrack on` / `/autotrack off` | Switch it on or off (saved per character, on by default) |
| `/autotrack reminder on` / `off` | The on-screen reminder (on by default) |
| `/autotrack reminder reset` | Move the reminder back to its default spot |
| `/autotrack enter on` / `off` | The message when entering a dungeon or raid (on by default) |
| `/autotrack debug` | Target info, which values are hidden, the tracking list and the talent check |

## Installation

- **With [WowUp](https://wowup.io):** choose **Get Addons**, then **Install from URL**, and paste `https://github.com/tigertom00/AutoTrack`. WowUp then keeps it up to date.
- **By hand:** download the zip of the [latest release](https://github.com/tigertom00/AutoTrack/releases/latest) and unpack it in `World of Warcraft/_forever_/Interface/AddOns/`.

Restart the game if it's running, as it only finds new addons when it starts.
