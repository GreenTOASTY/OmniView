"""Protocol of the OmniView Companion: actions, durations, errors, crashes and window stalls, for bug fixing.

Local only (Documents/OmniView Companion/Logs), nothing is sent anywhere. Home folder paths are replaced by
"~" so a protocol can be attached to a bug report without the Windows user name. Only counts, durations and
error texts are written, never journal contents.

- companion.log: every action with duration, every caught error with its traceback, window stalls with the
  stack of the window thread, the start and the end of every run (an end missing means the run was killed).
- absturz.log: hard crashes of the interpreter (faulthandler), which no Python handler can catch.
"""
import faulthandler
import logging
import os
from pathlib import Path
import platform
import sys
import threading
import time
import traceback

LOGS = Path.home() / "Documents" / "OmniView Companion" / "Logs"
LOG = LOGS / "companion.log"
CRASH = LOGS / "crash.log"
MARKER = LOGS / "running.marker"
OLD_NAMES = {"absturz.log": "crash.log", "absturz.log.1": "crash.log.1", "absturz.log.2": "crash.log.2",
             "absturz.log.3": "crash.log.3", "laeuft.marker": "running.marker"}  # before Companion .62 (QA-014)
MAX_BYTES = 2 * 1024 * 1024
KEEP = 3
VERSION = "0.1.0+companion.85"

_crash_file = None
_HOME_FORMS = None


def _home_forms():
    global _HOME_FORMS
    if _HOME_FORMS is None:
        home = str(Path.home())
        forms = {home, home.replace("\\", "/"), home.replace("\\", "\\\\")}
        try:
            forms.add(os.path.realpath(home))
        except OSError:
            pass
        _HOME_FORMS = sorted((f for f in forms if len(f) > 3), key=len, reverse=True)
    return _HOME_FORMS


def clean(text):
    """Text with the home folder replaced by ~ (case-insensitive, both slash forms)."""
    text = str(text)
    low = text.lower()
    for form in _home_forms():
        f = form.lower()
        start = low.find(f)
        while start >= 0:
            text = text[:start] + "~" + text[start + len(form):]
            low = text.lower()
            start = low.find(f, start + 1)
    return text


class CleanFormatter(logging.Formatter):
    def format(self, record):
        return clean(super().format(record))


class LogStream:
    """Replaces a missing stdout/stderr of the windowed program; writes lines into the protocol."""

    def __init__(self, level):
        self.level = level
        self.buffer = ""

    def write(self, text):
        self.buffer += str(text)
        while "\n" in self.buffer:
            line, self.buffer = self.buffer.split("\n", 1)
            if line.strip():
                logging.getLogger("output").log(self.level, line)
        return len(text)

    def flush(self):
        pass

    def isatty(self):
        return False


def rotate(path, max_bytes=MAX_BYTES, keep=KEEP):
    try:
        if not path.exists() or path.stat().st_size < max_bytes:
            return
        for i in range(keep - 1, 0, -1):
            older = path.with_name(f"{path.name}.{i}")
            if older.exists():
                os.replace(older, path.with_name(f"{path.name}.{i + 1}"))
        os.replace(path, path.with_name(f"{path.name}.1"))
        last = path.with_name(f"{path.name}.{keep + 1}")
        if last.exists():
            last.unlink()
    except OSError:
        pass


def setup(role="app", logs=None):
    """Protocol for the window process (role app) or a work process (role worker). Returns whether the
    previous window run ended without its end line (only for role app)."""
    global _crash_file, LOGS, LOG, CRASH, MARKER
    if logs is not None:
        LOGS = Path(logs)
        LOG, CRASH, MARKER = LOGS / "companion.log", LOGS / "crash.log", LOGS / "running.marker"
    LOGS.mkdir(parents=True, exist_ok=True)
    unclean = False
    if role == "app":
        for old, new in OLD_NAMES.items():
            try:
                if (LOGS / old).exists() and not (LOGS / new).exists():
                    os.replace(LOGS / old, LOGS / new)
            except OSError:
                pass  # an older Companion still holds it
        rotate(LOG)
        rotate(CRASH, 512 * 1024)
        unclean = MARKER.exists()
    root = logging.getLogger()
    for h in list(root.handlers):
        root.removeHandler(h)
    handler = logging.FileHandler(LOG, encoding="utf-8")
    handler.setFormatter(CleanFormatter("%(asctime)s.%(msecs)03d %(process)d %(threadName)s %(levelname)s "
                                        "%(name)s: %(message)s", "%Y-%m-%d %H:%M:%S"))
    root.addHandler(handler)
    root.setLevel(logging.INFO)
    if sys.stdout is None:
        sys.stdout = LogStream(logging.INFO)
    if sys.stderr is None:
        sys.stderr = LogStream(logging.WARNING)
    try:
        _crash_file = open(CRASH, "a", encoding="utf-8")  # noqa: SIM115 - stays open for faulthandler
        _crash_file.write(f"--- {time.strftime('%Y-%m-%d %H:%M:%S')} pid {os.getpid()} {role} start\n")
        _crash_file.flush()
        faulthandler.enable(file=_crash_file, all_threads=True)
    except OSError:
        pass
    install_hooks()
    log = logging.getLogger(role)
    log.info("start %s %s python %s windows %s frozen=%s", role, VERSION, platform.python_version(),
             platform.version(), bool(getattr(sys, "frozen", False)))
    if role == "app":
        if unclean:
            log.warning("the previous run ended without its end line (killed, crashed or power off)")
        try:
            MARKER.write_text(str(os.getpid()), encoding="ascii")
        except OSError:
            pass
    return unclean


def finish():
    """Clean end of the window process."""
    logging.getLogger("app").info("end")
    try:
        MARKER.unlink()
    except OSError:
        pass
    logging.shutdown()


def install_hooks():
    def excepthook(kind, value, tb):
        logging.getLogger("crash").critical("uncaught %s", "".join(traceback.format_exception(kind, value, tb)))

    def thread_hook(args):
        if args.exc_type is SystemExit:
            return
        name = args.thread.name if args.thread else "?"
        logging.getLogger("crash").error("uncaught in thread %s: %s", name, "".join(
            traceback.format_exception(args.exc_type, args.exc_value, args.exc_traceback)))

    def unraisable(hook):
        logging.getLogger("crash").warning("unraisable %s: %s", hook.err_msg or "", hook.exc_value)

    sys.excepthook = excepthook
    threading.excepthook = thread_hook
    sys.unraisablehook = unraisable


def stack_of(thread_id):
    frame = sys._current_frames().get(thread_id)  # noqa: SLF001 - diagnosis of a stalled window
    return "".join(traceback.format_stack(frame)) if frame else "(no stack)"


class Watchdog(threading.Thread):
    """Notices when the window thread stops answering (no beat for `limit` seconds) and writes its stack.
    The window calls beat() from its event loop."""

    def __init__(self, limit=3.0):
        super().__init__(name="watchdog", daemon=True)
        self.limit = limit
        self.last = time.monotonic()
        self.main = threading.main_thread().ident
        self.stalled = None
        self.stop = threading.Event()

    def pause(self, seconds=3600):
        """Before a modal system dialog (folder choice): the event loop waits there on purpose."""
        self.last = time.monotonic() + seconds

    def beat(self):
        now = time.monotonic()
        if self.stalled is not None:
            logging.getLogger("watchdog").warning("window answered again after %.1f s", now - self.stalled)
            self.stalled = None
        self.last = now

    def run(self):
        while not self.stop.wait(0.5):
            gap = time.monotonic() - self.last
            if gap > self.limit and self.stalled is None:
                self.stalled = self.last
                logging.getLogger("watchdog").warning("window not answering for %.1f s, window thread at:\n%s",
                                                      gap, stack_of(self.main))
