# AutoTrack

A small World of Warcraft: Forever addon for hunters. When you target an enemy, it switches your tracking to the matching Track spell so the **Improved Tracking** talent's damage bonus applies.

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

- **On entering** a dungeon or raid: a raid-warning style message and chat line, "Remember to set your tracking!", showing what is active now. Once per instance; a reload inside doesn't repeat it.
- **While inside with no creature tracking active:** a pulsing "No creature tracking active!" message near the top of the screen until you pick a Track spell. Shift+drag to move it, right-click to hide it for this instance.

## Commands

| Command | What it does |
| --- | --- |
| `/autotrack` | Status and switches this session |
| `/autotrack on` / `/autotrack off` | Switch it on or off (saved per character, on by default) |
| `/autotrack reminder on` / `off` | The on-screen reminder (on by default) |
| `/autotrack reminder reset` | Move the reminder back to its default spot |
| `/autotrack enter on` / `off` | The message when entering a dungeon or raid (on by default) |
| `/autotrack debug` | Target info, which values are hidden, the tracking list and the talent check |

## Install

Copy the `AutoTrack` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
