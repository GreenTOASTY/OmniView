<p align="center"><img src="OmniView/Media/OmniView.svg" alt="OmniView logo" width="560"></p>

# OmniView

**Your adventure deserves better than a chat log.** OmniView remembers what you do in WoW Forever and turns it into displays you design yourself: in a free workspace and right on your screen.

*Unofficial World of Warcraft addon for WoW Forever. Beta (version 0.x).*

## What you get

| You like to … | OmniView shows you |
|---|---|
| farm | gold per hour, loot value, herbs and ore by place, loot heat maps |
| trade | income and expenses by cause, auction house and vendor sales |
| level and fight | experience per hour, kills, deaths, quests, time in combat |
| travel | your own trail on the map, visited zones, distance and speed |
| collect | achievements, collections, where things were found |
| fight other players | battleground results, honor, duels, encounters, their look as a 3D figure |

- **Ask later.** OmniView records first. Any display you build next month can look back at today.
- **Build it your way.** More than 70 ready-made displays, free shapes and colours, formulas and filters, maps with layers, notes, checklists and stopwatches.
- **A HUD that thinks along.** Displays can appear only in a city, on a battleground, in combat or for some seconds after an event such as valuable loot. Your group stands side by side as 3D figures.
- **Share it.** Send your displays, HUD elements, whole pages and looks in the chat to others who use OmniView. Only the layout travels, never your data.
- **Let an AI build it.** Copy the OmniView specification into the AI of your choice and say what you want to see. The specification asks it to show a visual draft first. Confirm the draft, then import the JSON it creates.
- **Ask your data.** Copy a play overview or a topic as a single text package into an AI chat and ask for answers, charts or the story of your evening. For long periods the Windows Companion writes a real database file you simply upload.
- **Easy start.** A short first setup, ready-made pages for every play style, a guided tour and more than 30 short lessons, in English and German.

## Installation

1. Install OmniView from [CurseForge](https://www.curseforge.com/wow/addons/omniview), or download this project as a [ZIP file](https://github.com/GreenTOASTY/OmniView/archive/refs/heads/main.zip).
2. With the ZIP file, unpack it and copy only the folder `OmniView` into `Interface/AddOns` of your WoW Forever installation.
3. Open it with `/omniview`, `/ov` or the minimap button. A short setup shows what you can do with it. `/ov help` opens the help.

Optional: with Auctionator or TradeSkillMaster installed, OmniView uses their prices. Otherwise it uses vendor prices. With OpenMap installed, OmniView can show its maps: all of Azeroth in one piece, down to the minimap.

## Companion (optional, Windows)

The game limits how much an addon can store. The OmniView Companion runs outside the game and

- moves older data out of the game file and keeps it viewable in the game,
- adds damage, healing and deaths from the game's combat log (`/combatlog`),
- writes text files and a real SQLite database with every detail, ideal for an AI,
- keeps backups.

It works after WoW is closed. While you play it also refreshes the combat results every minute (a switch turns this off); they show up after `/reload`. Feedback stays local until you email it yourself.

- Download (starts at once): [OmniViewCompanion-windows.zip](https://github.com/GreenTOASTY/OmniView/releases/latest/download/OmniViewCompanion-windows.zip)
- Unzip and start `OmniViewCompanion/OmniViewCompanion.exe`.
- **Windows shows a warning at the first start. That is normal.** OmniView is the hobby project of a single person, built with AI. The signature that makes Windows trust a program costs money I cannot spare for it right now. Maybe later. To start it, choose "More info", then "Run anyway". Not sure? Let a virus scanner check the file first, or read the source code. The addon also works without the Companion.
- Third-party licences are included in the zip under `licenses/`.
- Source code: [`companion`](companion) and [`tools`](tools). You can read it, start it with Python or build the program yourself.

## Principles

- **Passive.** No automation of game actions, no input simulation, no buying, selling, bidding or mailing on your behalf.
- **Local.** Your data stays in the game's SavedVariables and on your computer. No telemetry. The addon sends something only when you share a layout, through the game's own addon messages.
- **Honest.** Protected values are neither stored nor reconstructed. Where the game withholds something, for example inside dungeons and on battlegrounds, the numbers stay empty instead of being guessed.
- **Free.** No ads, no donation requests in the game.

## Feedback

Found a bug or missing something? Email [omniview.feedback@proton.me](mailto:omniview.feedback@proton.me). Use "Report" in the add-on to save a draft. In Companion 86 or later, review it under "Errors & checks" and attach only the diagnostic ZIP yourself. Your mail app shares your sender address. Do not send raw logs or game files.

Not affiliated with, endorsed by or supported by Blizzard Entertainment.

## License

Copyright (c) 2026 GreenTOASTY. Addon and Companion are free software under the GNU General Public License, version 3 (GPL-3.0), see [`LICENSE`](LICENSE): you may use, change and share them, as long as you pass on your version with its source code under the same license. Versions up to 0.2.61 were published under the MIT License.
