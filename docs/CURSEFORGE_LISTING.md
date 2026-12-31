# CurseForge listing

Copy-ready text for the CurseForge project form. Keep it aligned with README.md
and the tested client; do not advertise clients or versions that have not been
tested.

## Project fields

| Field | Value |
| --- | --- |
| Name | Weapon Skills Forever |
| Class | Addons |
| Main category | Quests & Leveling. Keep it identical to the TOC `## Category`, which groups the AddOn in the in-game AddOn list when Dyre's Toolkit is missing (with it, `## Group: DyresToolkit` nests WSK under the toolkit). |
| Relations | Dyre's Toolkit (slug `dyres-toolkit`), required dependency. CI uploads set it; add it by hand on any file uploaded through the website. |
| Additional categories | Professions, Warrior, Rogue, Hunter (CurseForge allows up to 4; unrelated ones can send the project back for changes). |
| Author shown | Dyre, set through the CurseForge account's username |
| License | MIT License |
| Source | https://github.com/Dyres-Addons/WeaponSkillsForever |
| Issues | https://github.com/Dyres-Addons/WeaponSkillsForever/issues |
| Donation | Ko-fi, https://ko-fi.com/dyre_janelle (the project's Donation field) |

## Summary

Shows the weapon skills and professions you're leveling as bars on your screen, and turns each one green when it hits the cap. For WoW: Forever and Classic Era.

## Description

Paste this with the description editor in Markdown mode. Pasted into the rich
text editor, the headings, bullets, and bold show as raw, escaped markdown.

Per-file changelogs need no manual text: each CI upload uses the version's
`CHANGELOG.md` section, through `release-notes.md`.

```markdown
I got tired of opening the Character window every few pulls to see if my staff skill had capped yet. Weapon skills and professions live on the Skills tab, where you never see them while you play. Weapon Skills Forever puts the ones you care about in a small box on your screen. You can see at a glance which skills are capped, so you know when it's time to switch weapons.

### What you get
- **A bar for each skill you track.** Each bar runs from 0 to the skill's current cap, fills up to your rank, and shows the numbers.
- **Cap colors.** A bar is red when it has more than 5 points to go, yellow when it's within 5, and green when it's capped.
- **Profession goals.** Profession bars have a line at your level x5, so you can see if your crafting is keeping up with you. The bar turns yellow within 5 points of the line and green once you reach it. You can turn it off in `/wsk`.
- **Weapons and professions in one box.** Track up to 15 weapon skills and 15 other skills, like professions, First Aid, Cooking, or Fishing. Click the sword or book icon on the box to switch between them.
- **Skill picker.** Click the gear on the box, or type `/wsk config`, and tick the skills you want. The groups match the Skills tab, and the plus and minus buttons on the headers work the same way.
- **Racial bonuses.** A bonus shows in green, for example `297 (+5) / 300`. It doesn't count toward the cap, so a bar turns green only when your own rank can't go any higher, just like on Blizzard's Skills tab.
- **Make it as small as you like.** Fold the box down to one line with a click, and it shows just the skill you're leveling. Compact rows put each name and number inside its bar, and sliders set the size and width.
- **Your colors.** Pick your own bar colors for low, near cap, and capped skills, and set the opacity of the background and the rows.
- **Stays where you put it.** Drag the box wherever you like. It grows down from its top edge, or up from its bottom edge if you turn on Grow upward.
- **Data bars.** If you use a data bar AddOn like Titan Panel or Bazooka, you can put the skill you're leveling on it. Point at it to see all your tracked skills.
- **Combat.** The game hides skill values in combat, so the box keeps the last numbers it saw and catches up when the game shows them again.
- **Per character.** Each character keeps its own skills, box position, and settings.

### Commands
- `/wsk` opens the settings page, and `/wsk config` opens the skill picker.
- `/wsk show` and `/wsk hide` show or hide the box.
- `/wsk lock`, `/wsk unlock`, and `/wsk reset` control the box's position.
- `/wsk help` lists every command.
- `/weaponskills` works the same as `/wsk`, in case another AddOn already uses `/wsk`.

### Dyre's Toolkit
The CurseForge app installs Dyre's Toolkit along with Weapon Skills Forever. The Toolkit puts the settings for all my AddOns in one place under Dyre's AddOns and adds a minimap menu. It also gives them one shared layout mode. Type `/dyre unlock` and drag the box, and it snaps next to the frames of my other AddOns, or to a grid if you turn that on. Type `/dyre lock` when you're done.

With Dyre's Toolkit 2.10.0 or newer, your Weapon Skills Forever settings are part of your Toolkit profile, so you can copy them from another character or export and import them as one line of text. With 2.14.0 or newer, you can turn off the welcome message at login, and problems still show in chat. Weapon Skills Forever also works without the Toolkit.

### Compatibility
Weapon Skills Forever is for World of Warcraft: Forever 1.60.1, tested on build 70450, and it also runs on WoW Classic Era 1.15.9. If a game update ever removes the skill information it reads, it turns itself off and tells you once in chat.

WowUp 2.24.0 or later can install it from the repository URL. The GitHub releases carry the Forever metadata that WowUp needs.

Questions, ideas, or bugs? Tell me in the comments, or open an issue at https://github.com/Dyres-Addons/WeaponSkillsForever/issues.

Dyre's AddOns are free. If you enjoy them, you can support them on Ko-fi:

[![Buy Me a Coffee at ko-fi.com](https://raw.githubusercontent.com/Dyres-Addons/DyresToolkit/main/artwork/kofi-button.png)](https://ko-fi.com/dyre_janelle)

The source code is at https://github.com/Dyres-Addons/WeaponSkillsForever (MIT).
```
