"""Compatibility of add-on and Companion (R4-162, owner 18.12.2026).

"nicht wichtig dass exakt der gleiche build bei beiden vorhanden ist, sondern wichtig ist dass es sich um kompatible
builds handelt, was auch sein kann wenn man den companion oder das addon eins von beiden mal nicht updatet."

The add-on names one interface level: what the Companion reads (journal format, export orders). It is written as
"## X-OmniView-Compat: N" into both TOC files and into each export order. The level rises only with a real break.
Every Companion names the range of levels it reads. Add-ons before the level existed (0.2.66 and older) are level 1.
"""
from pathlib import Path
import re

# the add-on interface levels this Companion reads
ADDON_LEVELS = (1, 2)   # 2: running clocks and the rest of long meter texts (add-on 0.2.82)
# outputs of export orders this Companion writes
ORDER_OUTPUTS = (None, "sqlite")
# the line in the notes of a Companion release that names its range (read by older Companions before an update)
NOTE_PATTERN = re.compile(r"add-on interface (\d+) to (\d+)", re.I)


def note_line(levels=ADDON_LEVELS):
    return f"Supports OmniView add-on interface {levels[0]} to {levels[1]}."


def levels_from_notes(body):
    """The range a Companion release names; releases before the range existed read level 1."""
    match = NOTE_PATTERN.search(body or "")
    return (int(match[1]), int(match[2])) if match else (1, 1)


def toc_fields(text):
    fields = {}
    for line in (text or "").splitlines():
        match = re.match(r"##\s*([\w-]+)\s*:\s*(.*?)\s*$", line)
        if match:
            fields[match[1].casefold()] = match[2]
    return fields


def toc_info(text):
    """(version, level) of an add-on from its TOC text; level 1 when the field is missing."""
    fields = toc_fields(text)
    level = fields.get("x-omniview-compat", "1")
    return fields.get("version"), int(level) if level.isdigit() else None


def installed_addon(game):
    """(version, level) of the add-on in this game folder, or None when it is not installed."""
    toc = Path(game) / "Interface" / "AddOns" / "OmniView" / "OmniView.toc"
    try:
        return toc_info(toc.read_text(encoding="utf-8", errors="replace"))
    except OSError:
        return None


def verdict(level, levels=ADDON_LEVELS):
    """"ok", "companion_old" (the add-on is newer than this Companion reads) or "addon_old"."""
    if level is None:
        return "companion_old"
    if level > levels[1]:
        return "companion_old"
    if level < levels[0]:
        return "addon_old"
    return "ok"


def order_verdict(job, levels=ADDON_LEVELS):
    """An order this Companion cannot carry out waits for a Companion update (never dropped)."""
    level = job.get("compat", 1)
    if type(level) is float and level.is_integer():
        level = int(level)
    if type(level) is not int:
        return "companion_old"
    if job.get("output") not in ORDER_OUTPUTS:
        return "companion_old"
    return verdict(level, levels)
