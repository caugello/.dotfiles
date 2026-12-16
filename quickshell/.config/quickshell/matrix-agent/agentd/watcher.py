"""watcher — P2: notices trouble on its own (docs/agent/adr.md).

Plain code, no model: Sampler reads /proc and /sys every INTERVAL_S,
Detector applies fixed rules to the snapshots and returns typed Anomaly
objects, describe() turns one into the notification text. agentd runs the
loop and sends the notification; a click opens the window, which offers the
fix behind the usual approval card. No outside text (process names, command
lines) ever reaches the model from here.

Rules (sustained = every sample over the hold time, so short bursts are quiet):
  heat      CPU >= 95 °C for 60 s (this laptop idles near 80) -> offer to end the top process
  runaway   one process >= 80% of a core for 3 min            -> offer to end it
  memory    >= 90% used for 60 s                               -> offer to end the biggest
  battery   < 10% and discharging, once per discharge (re-arms at 15% or on charge)
  disk      < 5% free on / or ~
Each alert has a cooldown (30 min, disk 6 h). Protected session processes
and names in ~/.config/matrix/config.json watcher.ignore get no kill offer.
"""
import json
import os
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Literal

from pydantic import BaseModel

from matrix_mcp import PROTECTED          # never offered for killing: the tool server's own list

INTERVAL_S = 15
HEAT_C, HEAT_HOLD_S = 95, 60
RUNAWAY_PCT, RUNAWAY_HOLD_S = 80.0, 180
MEM_PCT, MEM_HOLD_S = 90, 60
BATTERY_PCT, BATTERY_REARM_PCT = 10, 15
DISK_FREE_PCT = 5
OFFER_MIN_CPU = 50.0            # heat: only blame a process that is actually busy
COOLDOWN_S = 30 * 60
DISK_COOLDOWN_S = 6 * 3600
CONFIG = Path.home() / ".config/matrix/config.json"



class Anomaly(BaseModel):
    kind: Literal["heat", "runaway", "memory", "battery", "disk"]
    value: float                 # °C, % of a core, % used, % battery, % free
    since_s: int = 0             # how long it has held
    pid: int | None = None       # the process to offer ending (None: nothing to offer)
    comm: str | None = None      # kernel name, for the window's pid-reuse check
    name: str | None = None      # what the text calls it (no pids: people read names)
    detail: str = ""             # e.g. the mount point, the process's memory


@dataclass
class Proc:
    pid: int
    comm: str                    # the kernel's name (15 chars max): what the window re-checks
    cpu: float                   # % of one core over the last interval
    rss_mb: int
    name: str = ""               # readable name for people (display_name), "" = comm

    @property
    def label(self) -> str:
        return self.name or self.comm


INTERPRETERS = {"python", "python2", "python3", "node", "bun", "deno", "bash", "sh", "zsh", "dash", "perl", "ruby"}


def display_name(comm: str, argv: list[str], exe: str = "") -> str:
    """what a person calls the process: the script for an interpreter
    (python3 train.py -> train.py), the program for a truncated kernel name
    (Isolated Web Co -> firefox), else the kernel's name"""
    base = lambda p: p.rstrip("/").rsplit("/", 1)[-1]
    if comm in INTERPRETERS or comm.startswith("python3."):
        args = iter(argv[1:])
        for a in args:
            if a == "-m":
                return next(args, comm)
            if a == "-c":
                return comm
            if not a.startswith("-"):
                return base(a)
        return comm
    if len(comm) == 15:                          # TASK_COMM_LEN: the kernel cut it
        for p in (exe, argv[0] if argv else ""):
            if p and base(p):
                return base(p)
    return comm


@dataclass
class Snapshot:
    t: float
    temp: int
    mem_pct: int
    battery: int | None
    charging: bool
    disks: dict[str, tuple[float, float]] = field(default_factory=dict)   # mount -> (free %, free GB)
    procs: list[Proc] = field(default_factory=list)


def load_ignore() -> set[str]:
    try:
        return set(json.loads(CONFIG.read_text()).get("watcher", {}).get("ignore", []))
    except (OSError, ValueError, AttributeError):
        return set()


class Detector:
    def __init__(self, ignore: set[str] = frozenset()):
        self.no_offer = PROTECTED | set(ignore)
        self.ignore = set(ignore)
        self.since: dict[str, float] = {}         # condition key -> first sample it held
        self.quiet_until: dict[str, float] = {}   # alert key -> end of its cooldown
        self.battery_armed = True

    def _held(self, key: str, cond: bool, t: float, hold: float) -> float | None:
        """seconds the condition has held, once it has held for `hold`"""
        if not cond:
            self.since.pop(key, None)
            return None
        start = self.since.setdefault(key, t)
        return t - start if t - start >= hold else None

    def _fire(self, key: str, t: float, cooldown: float = COOLDOWN_S) -> bool:
        if t < self.quiet_until.get(key, 0):
            return False
        self.quiet_until[key] = t + cooldown
        return True

    def _offer(self, p: Proc | None) -> tuple[int | None, str | None]:
        return (p.pid, p.comm) if p and p.comm not in self.no_offer else (None, None)

    @staticmethod
    def _named(p: Proc | None) -> str | None:
        return p.label if p else None

    def feed(self, s: Snapshot) -> list[Anomaly]:
        out: list[Anomaly] = []
        busiest = max(s.procs, key=lambda p: p.cpu, default=None)

        held = self._held("heat", s.temp >= HEAT_C, s.t, HEAT_HOLD_S)
        if held is not None and self._fire("heat", s.t):
            pid, comm = self._offer(busiest if busiest and busiest.cpu >= OFFER_MIN_CPU else None)
            busy = busiest if busiest and busiest.cpu >= OFFER_MIN_CPU else None
            out.append(Anomaly(kind="heat", value=s.temp, since_s=int(held), pid=pid, comm=comm, name=self._named(busy),
                               detail=f"{busy.label} is at {busy.cpu:.0f}%" if busy else ""))

        live = set()
        for p in s.procs:
            key = f"runaway:{p.pid}"
            live.add(key)
            if p.comm in self.ignore or p.label in self.ignore:
                continue
            held = self._held(key, p.cpu >= RUNAWAY_PCT, s.t, RUNAWAY_HOLD_S)
            if held is not None and self._fire(key, s.t):
                pid, comm = self._offer(p)
                out.append(Anomaly(kind="runaway", value=round(p.cpu), since_s=int(held), pid=pid, comm=comm,
                                   name=p.label))
        for key in [k for k in self.since if k.startswith("runaway:") and k not in live]:
            del self.since[key]                    # the process is gone

        held = self._held("memory", s.mem_pct >= MEM_PCT, s.t, MEM_HOLD_S)
        if held is not None and self._fire("memory", s.t):
            biggest = max(s.procs, key=lambda p: p.rss_mb, default=None)
            pid, comm = self._offer(biggest)
            out.append(Anomaly(kind="memory", value=s.mem_pct, since_s=int(held), pid=pid, comm=comm,
                               name=self._named(biggest),
                               detail=f"{biggest.label} holds {biggest.rss_mb / 1024:.1f} GB" if biggest else ""))

        if s.battery is not None:
            if s.charging or s.battery >= BATTERY_REARM_PCT:
                self.battery_armed = True
            elif s.battery < BATTERY_PCT and self.battery_armed:
                self.battery_armed = False
                out.append(Anomaly(kind="battery", value=s.battery))

        for mount, (free_pct, free_gb) in s.disks.items():
            if free_pct < DISK_FREE_PCT and self._fire(f"disk:{mount}", s.t, DISK_COOLDOWN_S):
                out.append(Anomaly(kind="disk", value=round(free_pct, 1), detail=f"{mount}, {free_gb:.0f} GB left"))
        return out


def describe(a: Anomaly, clickable: bool = True) -> tuple[str, str]:
    """notification summary and body, in his voice; built from fields, not a
    model. clickable=False: the window's version (it asks with the card)"""
    mins = max(1, round(a.since_s / 60))
    offer = f" Click, and I will end {a.name}." if a.pid and clickable else ""
    if a.kind == "heat":
        cause = f" {a.detail}." if a.detail else " No single process to blame."
        return f"Heat: {a.value:.0f} °C", f"{a.value:.0f} degrees for {mins} minute{'s' * (mins > 1)}.{cause}{offer}"
    if a.kind == "runaway":
        return (f"{a.name} is running away",
                f"{a.name} has held {a.value:.0f}% of a core for {mins} minutes.{offer}")
    if a.kind == "memory":
        detail = f" {a.detail}." if a.detail else ""
        return f"Memory: {a.value:.0f}% used", f"Memory at {a.value:.0f} percent.{detail}{offer}"
    if a.kind == "battery":
        return f"Battery: {a.value:.0f}%", f"Battery at {a.value:.0f} percent and falling. Find a charger."
    return f"Disk: {a.value:.1f}% free", f"Disk space is nearly gone: {a.detail}."


class Sampler:
    """one Snapshot from /proc and /sys; CPU per process is the delta since the last call"""

    def __init__(self):
        self.hz = os.sysconf("SC_CLK_TCK")
        self.prev: dict[int, int] = {}
        self.prev_t: float | None = None
        self.page_mb = os.sysconf("SC_PAGE_SIZE") / 2**20
        self.hwmon = self._find_hwmon()

    @staticmethod
    def _find_hwmon() -> Path | None:
        for h in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
            try:
                if (h / "name").read_text().strip() in ("coretemp", "k10temp", "zenpower", "cpu_thermal", "acpitz"):
                    return h / "temp1_input"
            except OSError:
                pass
        return None

    def sample(self) -> Snapshot:
        t = time.monotonic()
        temp = 0
        if self.hwmon:
            try:
                temp = int(self.hwmon.read_text()) // 1000
            except (OSError, ValueError):
                pass
        mem = {}
        for line in Path("/proc/meminfo").read_text().splitlines():
            k, v = line.split(":", 1)
            mem[k] = int(v.split()[0])
        mem_pct = round(100 * (mem["MemTotal"] - mem["MemAvailable"]) / mem["MemTotal"])

        battery, charging = None, False
        for b in sorted(Path("/sys/class/power_supply").glob("BAT*")):
            try:
                battery = int((b / "capacity").read_text())
                charging = (b / "status").read_text().strip() in ("Charging", "Full", "Not charging")
                break
            except (OSError, ValueError):
                pass

        disks, seen = {}, set()
        for mount in ("/", str(Path.home())):
            st = os.statvfs(mount)
            dev = os.stat(mount).st_dev
            if dev in seen or not st.f_blocks:
                continue
            seen.add(dev)
            disks[mount] = (100 * st.f_bavail / st.f_blocks, st.f_bavail * st.f_frsize / 2**30)

        procs, ticks = [], {}
        dt = t - self.prev_t if self.prev_t else None
        for d in os.scandir("/proc"):
            if not d.name.isdigit():
                continue
            pid = int(d.name)
            try:
                raw = Path(f"/proc/{pid}/stat").read_text()
                rss_pages = int(Path(f"/proc/{pid}/statm").read_text().split()[1])
            except (OSError, ValueError, IndexError):
                continue
            comm = raw[raw.index("(") + 1:raw.rindex(")")]
            rest = raw[raw.rindex(")") + 2:].split()
            used = int(rest[11]) + int(rest[12])        # utime + stime
            ticks[pid] = used
            cpu = 100 * (used - self.prev[pid]) / self.hz / dt if dt and pid in self.prev else 0.0
            name = ""
            if comm in INTERPRETERS or comm.startswith("python3.") or len(comm) == 15:   # the few worth a closer look
                try:
                    argv = Path(f"/proc/{pid}/cmdline").read_bytes().decode(errors="replace").split("\0")
                except OSError:
                    argv = []
                try:
                    exe = os.readlink(f"/proc/{pid}/exe")
                except OSError:
                    exe = ""
                name = display_name(comm, [a for a in argv if a], exe)
            procs.append(Proc(pid=pid, comm=comm, cpu=round(cpu, 1), rss_mb=round(rss_pages * self.page_mb), name=name))
        self.prev, self.prev_t = ticks, t
        return Snapshot(t=t, temp=temp, mem_pct=mem_pct, battery=battery, charging=charging, disks=disks, procs=procs)
