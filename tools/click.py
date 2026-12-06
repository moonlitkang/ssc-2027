"""Deterministic mouse/keyboard control using physical SetCursorPos.

Why this exists: win-input-ctl/mouse_ctl.py normalises through SendInput's
0..65535 range and lands ~40% off on this machine. SetCursorPos with an
explicit per-monitor-aware context hits the exact pixel every time.

Coordinates given on the command line are in SCREENSHOT space (what screen.py
saves: 1800x1012). They are converted to physical pixels automatically, so
numbers read off a grid.py image can be passed straight in.

Usage:
    python tools/click.py move 668 87
    python tools/click.py click 668 87
    python tools/click.py dblclick 668 87
    python tools/click.py hold 668 87 1.5
    python tools/click.py phys 1336 174      # skip the scaling, raw pixels
"""
import ctypes
import sys
import time
from ctypes import wintypes

u = ctypes.windll.user32
try:
    u.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))  # per-monitor v2
except Exception:
    u.SetProcessDPIAware()

SHOT_W, SHOT_H = 1800, 1012
PHYS_W = u.GetSystemMetrics(0)
PHYS_H = u.GetSystemMetrics(1)

MOUSEEVENTF_LEFTDOWN = 0x0002
MOUSEEVENTF_LEFTUP = 0x0004
MOUSEEVENTF_RIGHTDOWN = 0x0008
MOUSEEVENTF_RIGHTUP = 0x0010
MOUSEEVENTF_WHEEL = 0x0800


def to_phys(x, y):
    return int(round(float(x) * PHYS_W / SHOT_W)), int(round(float(y) * PHYS_H / SHOT_H))


def set_pos(px, py):
    u.SetCursorPos(int(px), int(py))
    time.sleep(0.06)


def left_down():
    u.mouse_event(MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)


def left_up():
    u.mouse_event(MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)


def parse(x, y, raw):
    return (int(x), int(y)) if raw else to_phys(x, y)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    cmd = sys.argv[1]
    args = sys.argv[2:]
    raw = "--phys" in args
    args = [a for a in args if a != "--phys"]

    if cmd in ("move", "click", "dblclick", "hold", "rclick"):
        if len(args) < 2:
            print("need x y")
            return 1
        px, py = parse(args[0], args[1], raw)
        set_pos(px, py)
        if cmd == "move":
            print(f"moved to ({px},{py})")
            return 0
        if cmd == "hold":
            secs = float(args[2]) if len(args) > 2 else 1.0
            left_down()
            time.sleep(secs)
            left_up()
            print(f"held at ({px},{py}) for {secs}s")
            return 0
        if cmd == "rclick":
            u.mouse_event(MOUSEEVENTF_RIGHTDOWN, 0, 0, 0, 0)
            time.sleep(0.05)
            u.mouse_event(MOUSEEVENTF_RIGHTUP, 0, 0, 0, 0)
            print(f"right-clicked ({px},{py})")
            return 0
        left_down()
        time.sleep(0.05)
        left_up()
        if cmd == "dblclick":
            time.sleep(0.09)
            left_down()
            time.sleep(0.05)
            left_up()
            print(f"double-clicked ({px},{py})")
        else:
            print(f"clicked ({px},{py})")
        return 0

    if cmd == "scroll":
        amount = int(args[0]) if args else -500
        u.mouse_event(MOUSEEVENTF_WHEEL, 0, 0, amount, 0)
        print(f"scrolled {amount}")
        return 0

    if cmd == "pos":
        p = wintypes.POINT()
        u.GetCursorPos(ctypes.byref(p))
        sx, sy = p.x * SHOT_W / PHYS_W, p.y * SHOT_H / PHYS_H
        print(f"physical ({p.x},{p.y})  -> screenshot space ({sx:.0f},{sy:.0f})")
        return 0

    print(f"unknown command: {cmd}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
