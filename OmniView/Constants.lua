local _,ns=...
-- R4-27: the add-on's version; release tools update this line together with both TOC files.
ns.constants={VERSION="0.2.80"}
-- R4-162 (owner 18.12.2026): "nicht wichtig dass exakt der gleiche build ... wichtig ist dass es sich um kompatible
-- builds handelt". The interface level of what the Companion reads (journal format, export orders). It rises only
-- with a real break; the Companion names the levels it supports. Same number as "## X-OmniView-Compat" in both TOCs.
ns.constants.COMPAT=1
-- R4-62/R4-125 (owner 14.12.2026): where the Companion can be downloaded; shown as text to copy (WoW opens no links)
ns.constants.COMPANION_URL="https://github.com/GreenTOASTY/OmniView/releases/latest/download/OmniViewCompanion-windows.zip"
