"""R4-146: the small data files for the game share two load-on-demand add-ons instead of one add-on each.

OmniView_History (title "Data"): directory of the history and the queries that crashed the game, opened at login.
OmniView_CombatLog (title "Results"): combat log results, ability damage and farm values, opened by elements that
show them. Every writer keeps its own file; the manifest lists what is there. An installed OmniView that does not
know the shared files (no READS_V6 marker) keeps its separate add-ons.
"""
import os
from pathlib import Path

INTERFACE = 16001
READS_V6 = "H.READS=6"
DATA, RESULTS = "OmniView_History", "OmniView_CombatLog"
SETS = {
    DATA: (("Data", "Daten"), ("Safety.lua", "History.lua", "Receipt.lua")),
    RESULTS: (("Results", "Auswertungen"), ("CombatLog.lua", "Damage.lua", "FarmValues.lua")),
}


def place(folder):
    """R4-264: where a data add-on stands in the game's list. Every one belongs to one heading that can be folded away
    (the client remembers it). The list only knows headings for add-ons that lead a group, so each leads its own."""
    return f"## Category: OmniView data\n## Category-deDE: OmniView-Daten\n## Group: {folder}\n"


def tidy_list(addons):
    """Manifests written before R4-264 get their place without writing the data again. Only our own, by title."""
    for toc in sorted(Path(addons).glob("OmniView_*/OmniView_*.toc")):
        folder = toc.parent
        if toc.stem != folder.name or toc.is_symlink() or folder.is_symlink() or folder.is_junction():
            continue
        text = toc.read_bytes()
        if b"\n## Title: OmniView - " in text and text.count(b"## Group: OmniView\n") == 1:
            tmp = folder / ("." + toc.name + ".tmp")
            tmp.write_bytes(text.replace(b"## Group: OmniView\n", place(folder.name).encode()))
            os.replace(tmp, toc)


def shared(addons):
    path = Path(addons) / "OmniView" / "Workspace" / "History.lua"
    return path.is_file() and READS_V6 in path.read_text(encoding="utf-8")


def manifest(addons, folder, adding=()):
    (en, de), files = SETS[folder]
    there = [name for name in files if name in adding or (Path(addons) / folder / name).is_file()]
    return ("## Interface: %d\n## Title: OmniView - %s\n## Title-deDE: OmniView - %s\n%s"
            "## Notes: Data only, created by the Companion, read on demand\n"
            "## Notes-deDE: Nur Daten, vom Companion erzeugt, bei Bedarf gelesen\n"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\n%s\n"
            % (INTERFACE, en, de, place(folder), "\n".join(there))).encode("utf-8") if there else None


def refresh(addons, folder):
    """Manifest after a file came or went; without any file the add-on disappears from the list."""
    target = Path(addons) / folder
    if not target.is_dir() or target.is_symlink() or target.is_junction():
        return
    toc, text = target / (folder + ".toc"), manifest(addons, folder)
    if text is None:
        toc.unlink(missing_ok=True)
        (target / ".publish.lock").unlink(missing_ok=True)
        if not any(target.iterdir()):
            target.rmdir()
    elif not toc.is_file() or toc.read_bytes() != text:
        if toc.is_symlink():
            raise ValueError("The manifest is a link")
        tmp = target / ("." + toc.name + ".tmp")
        tmp.write_bytes(text)
        os.replace(tmp, toc)


def retire(addons, folder, data, head):
    """Remove the separate add-on of one file, only when it holds exactly our own files."""
    old = Path(addons) / folder
    if not old.is_dir() or old.is_symlink() or old.is_junction():
        return
    path = old / data
    if path.is_file() and not path.read_bytes()[:200].startswith(head):
        raise ValueError("Unknown file in the folder " + folder)
    for name in (data, folder + ".toc", ".publish.lock"):
        (old / name).unlink(missing_ok=True)
    if not any(old.iterdir()):
        old.rmdir()
