"""Read local add-on reports. Never include a journal excerpt in diagnostics."""
import json
from pathlib import Path
import re

MAX_DIAGNOSTIC_BYTES = 16_384
STACK = re.compile(
    r"(?i)(?:^|[\\/])OmniView[\\/]((?:[a-z][a-z0-9_-]*[\\/])*[a-z][a-z0-9_-]*\.lua):(\d{1,6})"
)


def report_words(path):
    """R4-114: kind and the user's own words of an add-on report (already pseudonymized by the add-on)."""
    with Path(path).open("rb") as file:
        head = file.read(MAX_DIAGNOSTIC_BYTES).decode("utf-8", errors="replace")
    head = head.partition("\nOMNIVIEW-AI/1")[0]
    kind, comment = "bug", ""
    for line in head.splitlines():
        if line == "@kind idea":
            kind = "idea"
        elif line.startswith("@comment ") and not comment:
            comment = line[9:].strip()
    return kind, comment


def diagnosis(path):
    """Read only the report header and safe metadata, never its journal excerpt."""
    with Path(path).open("rb") as file:
        head = file.read(MAX_DIAGNOSTIC_BYTES).decode("utf-8", errors="replace")
    result = diagnostic_header(head)
    return json.dumps(result, indent=2, ensure_ascii=False)


def diagnostic_header(head):
    if not head.startswith("OMNIVIEW-REPORT/1"):
        raise ValueError("Unknown format of the local report.")
    head = head.partition("\nOMNIVIEW-AI/1")[0]
    fields = {}
    for line in head.splitlines():
        if line.startswith("@") and " " in line:
            key, value = line[1:].split(" ", 1)
            fields.setdefault(key, value)
    result = {}
    addon = re.search(r"\baddon=([0-9A-Za-z.+-]{1,48})(?= |$)", fields.get("meta", ""))
    if addon:
        result["addon"] = addon[1]
    client = re.fullmatch(r"([0-9.]{1,20}) (\d{1,8}) ([a-z]{2}[A-Z]{2})", fields.get("client", ""))
    if client:
        result["client"] = list(client.groups())
    for name in ("log", "journal"):
        result[name] = {key: int(count) for key, count in
                        re.findall(r"\b(entries|info|warn|error|errors|size|base|version)=(\d{1,12})(?= |$)",
                                   fields.get(name, ""))}
    errors = [cols[3] for line in head.splitlines()
              if len(cols := line.split("\t", 3)) == 4 and cols[1] == "error"]
    frames = addon_frames(errors)
    if frames:
        result["frames"] = frames
    return {"format": "OMNIVIEW-DIAGNOSTIC/1", **result}


def addon_frames(errors):
    frames = dict.fromkeys(f"{path.replace(chr(92), chr(47))}:{number}"
                           for message in errors for path, number in STACK.findall(message))
    return list(frames)[:12]
