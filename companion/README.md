# OmniView Companion · source code

Windows program that goes with the World of Warcraft addon OmniView. It runs outside the game, reads copies of the addon's save files and the game's own combat log, and writes exports, an archive and data files for the addon. It never changes the game's save files and never touches the running game.

Update checks use GitHub and can be disabled. Reports stay local. Attach the reviewed diagnostic ZIP to an email to omniview.feedback@proton.me yourself.

- Code: this folder and the modules in [`tools`](../tools). Standard library only.
- Start: `pythonw companion/app.py` from the top folder (Python 3.13 or newer, Windows)
- Build: `python -m pip install pyinstaller`, then `python -B companion/build.py`
- Finished program, direct download: [OmniViewCompanion-windows.zip](https://github.com/GreenTOASTY/OmniView/releases/latest/download/OmniViewCompanion-windows.zip)

**Windows shows a warning at the first start. That is normal.** OmniView is the hobby project of a single person, built with AI. The signature that makes Windows trust a program costs money I cannot spare for it right now. Maybe later. To start it, choose "More info", then "Run anyway". Not sure? Let a virus scanner check the file first, or read the source code. The addon also works without the Companion.

Unofficial. Not affiliated with, endorsed by or supported by Blizzard Entertainment.

Copyright (c) 2026 GreenTOASTY. GNU General Public License, version 3 (GPL-3.0), see [LICENSE](../LICENSE).
