"""Create a local mail attachment from the displayed technical data only."""
import json
import os
from datetime import datetime
from pathlib import Path
import re
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ADDRESS = "omniview.feedback@proton.me"
MAILTO = "mailto:" + ADDRESS + "?subject=OmniView%20Feedback"


_LOG_HEADER = re.compile(
    r"^(\d{4}-\d\d-\d\d (?:\d\d:){2}\d\d\.\d{3}) \d+ \S.*? "
    r"(WARNING|ERROR|CRITICAL) ([a-z][a-z._]{0,40}): "
)
_PY_FRAME = re.compile(r'File "[^"\r\n]*[\\/]([a-z][a-z0-9_]*\.py)", line (\d{1,6})', re.IGNORECASE)
_PROJECT_FILES = {
    "app.py", "applog.py", "core.py", "tasks.py", "feedback.py", "report_delivery.py", "crash_guard.py",
    "journal_archive.py", "journal_offload.py", "journal_sqlite.py", "history_views.py", "combatlog_cache.py",
}
_EXCEPTION = re.compile(r"^([A-Z][A-Za-z]*(?:Error|Exception|Interrupt)):")


def diagnostic_log(path, *, crash=False):
    """Return bounded log metadata, with neither raw paths nor arbitrary exception messages."""
    try:
        with Path(path).open("rb") as file:
            end = file.seek(0, os.SEEK_END)
            file.seek(max(0, end - 128 * 1024))
            rows = file.read().decode("utf-8", errors="replace").splitlines()[-160:]
    except OSError:
        rows = []
    entries, frames, errors = [], {}, {}
    for row in rows:
        header = _LOG_HEADER.match(row)
        if header:
            _, level, _ = header.groups()
            entries.append({"level": level})
        for name, line in _PY_FRAME.findall(row):
            if name.lower() in _PROJECT_FILES:
                frames.setdefault(f"{name}:{line}", None)
        error = _EXCEPTION.match(row)
        if error:
            errors.setdefault(error[1], None)
    if crash:
        return {"fatal_marker": any(row.startswith("Fatal Python error:") for row in rows),
                "frames": list(frames)[-20:], "error_types": list(errors)[-20:]}
    return {"recent_entries": entries[-40:], "frames": list(frames)[-20:], "error_types": list(errors)[-20:]}


def preview(data):
    return json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + "\n"


def save_zip(payload, folder):
    """Write only the preview, never the source files or paths."""
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / f"OmniView-Diagnose-{datetime.now():%Y%m%d-%H%M%S-%f}.zip"
    with NamedTemporaryFile(dir=folder, prefix=".omniview-", suffix=".tmp", delete=False) as tmp:
        pending = Path(tmp.name)
    try:
        with ZipFile(pending, "w") as archive:
            archive.writestr(ZipInfo("OmniView-Diagnose.json"), payload.encode("utf-8"), compress_type=ZIP_DEFLATED)
        pending.replace(target)
    finally:
        pending.unlink(missing_ok=True)
    return target
