"""Run only against the explicitly selected, disposable nested compositor."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "seqlinux/backend"))
import displays

assert os.environ.get("SEQSHELL_TEST_COMPOSITOR_INSTANCE") == os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
assert os.environ.get("SEQSHELL_SEQCONF_STATE_DIR", "").startswith("/tmp/")
current = displays.monitors()
heads = [monitor for monitor in current if monitor["name"].startswith("seq-layout")]
assert len(heads) == 2, "Requires two disposable seq-layout outputs"
before = {monitor["name"]: (monitor["x"], monitor["y"]) for monitor in current}
proposal = {"layout": [
    {"output": heads[0]["name"], "mode": "preferred", "scale": 1, "x": 11920, "y": 0},
    {"output": heads[1]["name"], "mode": "preferred", "scale": 1, "x": 10000, "y": 0},
]}

try:
    displays.preview(proposal)
    after = {monitor["name"]: (monitor["x"], monitor["y"]) for monitor in displays.monitors()}
    assert after[heads[0]["name"]] == (11920, 0), after
    assert after[heads[1]["name"]] == (10000, 0), after
    displays.revert()
    restored = {monitor["name"]: (monitor["x"], monitor["y"]) for monitor in displays.monitors()}
    assert restored == before, (before, restored)
    print("PASS: two-display arrangement and whole-layout rollback", flush=True)
    displays.preview(proposal)
    print("Waiting for independent layout watchdog", flush=True)
    time.sleep(21)
    assert not displays.PENDING.exists()
    assert {monitor["name"]: (monitor["x"], monitor["y"]) for monitor in displays.monitors()} == before
    print("PASS: independent whole-layout watchdog", flush=True)
finally:
    if displays.PENDING.exists():
        displays.revert()
