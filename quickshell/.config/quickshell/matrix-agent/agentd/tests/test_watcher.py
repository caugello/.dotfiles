#!/usr/bin/env python3
"""Watcher rules on synthetic snapshots: what fires, what stays quiet.
No model, no /proc: runs in milliseconds.

  ~/.local/share/agent/venv/bin/python tests/test_watcher.py      (or pytest, if installed)
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from watcher import COOLDOWN_S, INTERVAL_S, Detector, Proc, Sampler, Snapshot, describe, display_name   # noqa: E402

IDLE = [Proc(1730, "Hyprland", 4.0, 300), Proc(2412, "firefox", 12.0, 2100)]


def snap(t, temp=80, mem=50, battery=60, charging=False, procs=IDLE, disks=None):
    return Snapshot(t=t, temp=temp, mem_pct=mem, battery=battery, charging=charging,
                    disks=disks or {"/": (40.0, 180.0)}, procs=procs)


def run(det, seconds, **kw):
    """feed one snapshot every INTERVAL_S for `seconds`, from det's clock; return all anomalies"""
    out = []
    for _ in range(seconds // INTERVAL_S + 1):
        out += det.feed(snap(det.clock, **kw))
        det.clock += INTERVAL_S
    return out


def detector(**kw):
    d = Detector(**kw)
    d.clock = 0.0
    return d


HOG = [Proc(4199, "stress-ng", 390.0, 40)] + IDLE


def test_quiet_when_idle():
    assert run(detector(), 600) == []


def test_heat_fires_after_hold_and_blames_the_busy_process():
    out = run(detector(), 90, temp=96, procs=HOG)
    heat = [a for a in out if a.kind == "heat"]
    assert len(heat) == 1 and heat[0].pid == 4199 and heat[0].since_s >= 60
    summary, body = describe(heat[0])
    assert "96" in summary and "stress-ng" in body and "Click" in body


def test_heat_brief_spike_is_quiet():
    d = detector()
    out = run(d, 30, temp=97, procs=HOG) + run(d, 30, temp=85, procs=HOG) + run(d, 30, temp=97, procs=HOG)
    assert not [a for a in out if a.kind == "heat"]


def test_heat_at_94_is_quiet():
    assert not [a for a in run(detector(), 600, temp=94, procs=HOG) if a.kind == "heat"]


def test_heat_without_a_busy_process_offers_nothing():
    heat = [a for a in run(detector(), 90, temp=96) if a.kind == "heat"]
    assert len(heat) == 1 and heat[0].pid is None
    assert "Click" not in describe(heat[0])[1]


def test_heat_cooldown():
    d = detector()
    first = [a for a in run(d, 600, temp=96, procs=HOG) if a.kind == "heat"]
    assert len(first) == 1
    later = [a for a in run(d, COOLDOWN_S, temp=96, procs=HOG) if a.kind == "heat"]
    assert len(later) == 1                           # once more after the cooldown, not every sample


def test_runaway_after_three_minutes():
    d = detector()
    assert not [a for a in run(d, 165, procs=HOG) if a.kind == "runaway"]
    out = [a for a in run(d, 30, procs=HOG) if a.kind == "runaway"]
    assert len(out) == 1 and out[0].pid == 4199 and out[0].comm == "stress-ng"


def test_runaway_dip_resets():
    d = detector()
    calm = [Proc(4199, "stress-ng", 20.0, 40)] + IDLE
    out = run(d, 150, procs=HOG) + run(d, 15, procs=calm) + run(d, 150, procs=HOG)
    assert not [a for a in out if a.kind == "runaway"]


def test_runaway_protected_is_reported_without_offer():
    hot_wm = [Proc(1730, "Hyprland", 100.0, 300)]
    out = [a for a in run(detector(), 240, procs=hot_wm) if a.kind == "runaway"]
    assert len(out) == 1 and out[0].pid is None and "Click" not in describe(out[0])[1]


def test_runaway_ignored_name_is_quiet():
    render = [Proc(5000, "ffmpeg", 300.0, 500)] + IDLE
    assert not [a for a in run(detector(ignore={"ffmpeg"}), 600, procs=render) if a.kind == "runaway"]


def test_runaway_pid_reuse_starts_over():
    d = detector()
    run(d, 150, procs=HOG)
    run(d, 15, procs=IDLE)                            # 4199 exits
    out = run(d, 60, procs=[Proc(4199, "make", 100.0, 10)] + IDLE)
    assert not [a for a in out if a.kind == "runaway"]


def test_memory_offers_the_biggest():
    procs = [Proc(6001, "chromium", 30.0, 9000)] + IDLE
    out = [a for a in run(detector(), 90, mem=93, procs=procs) if a.kind == "memory"]
    assert len(out) == 1 and out[0].pid == 6001 and "9" in describe(out[0])[1]


def test_battery_once_per_discharge():
    d = detector()
    out = run(d, 60, battery=9) + run(d, 60, battery=7)
    assert len([a for a in out if a.kind == "battery"]) == 1
    run(d, 15, battery=8, charging=True)              # plugged in: re-armed
    assert len([a for a in run(d, 30, battery=8) if a.kind == "battery"]) == 1


def test_battery_charging_is_quiet():
    assert not [a for a in run(detector(), 120, battery=5, charging=True) if a.kind == "battery"]


def test_disk_low_fires_once_per_cooldown():
    disks = {"/": (40.0, 180.0), "/home/u": (3.2, 14.0)}
    out = [a for a in run(detector(), 3600, disks=disks) if a.kind == "disk"]
    assert len(out) == 1 and "/home/u" in out[0].detail and "14 GB" in describe(out[0])[1]


def test_texts_name_the_process_never_the_pid():
    d = detector()
    heat = [a for a in run(d, 90, temp=96, procs=HOG) if a.kind == "heat"][0]
    run_ = [a for a in run(d, 200, procs=HOG) if a.kind == "runaway"][0]
    mem = [a for a in run(detector(), 90, mem=93, procs=[Proc(6001, "Isolated Web Co", 30.0, 9000, name="firefox")])
           if a.kind == "memory"][0]
    for a in (heat, run_, mem):
        summary, body = describe(a)
        assert "4199" not in summary + body and "6001" not in summary + body, body
        assert a.comm in ("stress-ng", "Isolated Web Co")          # the window still checks the kernel name
    assert describe(run_)[0] == "stress-ng is running away"
    assert "firefox holds 8.8 GB" in describe(mem)[1] and "end firefox" in describe(mem)[1]


def test_display_name():
    assert display_name("python3", ["python3", "-u", "/home/u/ml/train.py", "--epochs", "3"]) == "train.py"
    assert display_name("python3", ["python3", "-m", "http.server"]) == "http.server"
    assert display_name("python3", ["python3", "-c", "while 1: pass"]) == "python3"
    assert display_name("bash", ["bash", "./backup.sh"]) == "backup.sh"
    assert display_name("Isolated Web Co", ["/usr/lib64/firefox/firefox", "-contentproc"], "/usr/lib64/firefox/firefox") == "firefox"
    assert display_name("Isolated Web Co", ["/usr/lib64/firefox/firefox"]) == "firefox"     # exe unreadable
    assert display_name("stress-ng", ["stress-ng", "--cpu", "4"]) == "stress-ng"
    assert display_name("node", ["node"]) == "node"


def test_sampler_reads_this_machine():
    s = Sampler()
    s.sample()
    snap_ = s.sample()
    assert snap_.procs and 0 < snap_.mem_pct <= 100 and "/" in snap_.disks
    assert all(p.cpu >= 0 for p in snap_.procs)


if __name__ == "__main__":
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_")]
    failed = 0
    for name, fn in tests:
        try:
            fn()
            print(f"  ✓ {name}")
        except AssertionError as e:
            failed += 1
            print(f"  ✗ {name}  {e}")
    print(f"{len(tests) - failed}/{len(tests)} passed")
    sys.exit(1 if failed else 0)
