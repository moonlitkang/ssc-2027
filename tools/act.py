"""Focus a window and immediately run input ops, so focus-stealing apps lose.

Chrome on this machine keeps grabbing the foreground a second or two after
tools/focus.py returns, which made every click land in the wrong window.
Doing focus + input + screenshot inside one process closes that gap.

Usage:
    python tools/act.py <pid-or-title> "click 1333 143" "type foo@bar.com" "key ENTER" "wait 3" "shot out.png"

Ops:
    click X Y        left click, coords in screenshot space (1800x1012)
    dblclick X Y
    move X Y
    type TEXT        literal text (use \\n for newline)
    key NAME         ENTER TAB ESC BACKSPACE CTRL+A CTRL+V ...
    paste TEXT       clipboard paste (fast + reliable for long strings)
    wait SEC
    shot PATH
"""
import ctypes
import sys
import time
from ctypes import wintypes

u32 = ctypes.windll.user32
k32 = ctypes.windll.kernel32
u32.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))

SHOT_W, SHOT_H = 1800, 1012
PHYS_W = u32.GetSystemMetrics(0)
PHYS_H = u32.GetSystemMetrics(1)

VERT_SCALE = PHYS_H / SHOT_H
HORZ_SCALE = PHYS_W / SHOT_W

WNDENUMPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
u32.EnumWindows.argtypes = [WNDENUMPROC, wintypes.LPARAM]


def windows():
    out = []

    def cb(hwnd, _):
        if not u32.IsWindowVisible(hwnd):
            return True
        n = u32.GetWindowTextLengthW(hwnd)
        if not n:
            return True
        buf = ctypes.create_unicode_buffer(n + 1)
        u32.GetWindowTextW(hwnd, buf, n + 1)
        pid = wintypes.DWORD()
        u32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        out.append((hwnd, pid.value, buf.value))
        return True

    u32.EnumWindows(WNDENUMPROC(cb), 0)
    return out


def _try_activate(hwnd):
    VK_MENU, KEYUP = 0x12, 0x0002
    u32.keybd_event(VK_MENU, 0, 0, None)
    u32.keybd_event(VK_MENU, 0, KEYUP, None)
    u32.SetForegroundWindow(hwnd)
    if u32.GetForegroundWindow() == hwnd:
        return True
    fg = u32.GetForegroundWindow()
    t1 = u32.GetWindowThreadProcessId(fg, None)
    t2 = k32.GetCurrentThreadId()
    u32.AttachThreadInput(t2, t1, True)
    u32.BringWindowToTop(hwnd)
    u32.SetForegroundWindow(hwnd)
    u32.AttachThreadInput(t2, t1, False)
    return u32.GetForegroundWindow() == hwnd


def focus(needle):
    """Activate a window for real.

    A foreground-window lock means SetForegroundWindow silently fails, which
    previously left every click landing in whatever app owned the screen.
    Verified here, and if it still fails the current foreground window is
    minimised (Chrome on this box hogs focus) and we retry.
    """
    cands = [w for w in windows()
             if w[2] == needle or str(w[1]) == needle or needle.lower() in w[2].lower()]
    if not cands:
        sys.exit(f"no window matching {needle!r}")
    hwnd, pid, title = cands[0]
    if u32.IsZoomed(hwnd):
        u32.ShowWindow(hwnd, 3)
    else:
        u32.ShowWindow(hwnd, 9)
    time.sleep(0.2)
    for attempt in range(3):
        if _try_activate(hwnd):
            print(f"focus {pid}: {title[:70]}")
            time.sleep(0.25)
            return hwnd
        fg = u32.GetForegroundWindow()
        if fg != hwnd and attempt < 2:
            u32.ShowWindow(fg, 6)  # SW_MINIMIZE the focus hog
            time.sleep(0.35)
    sys.exit(f"could not activate: {title[:60]}")


def to_phys(x, y):
    return int(round(x * HORZ_SCALE)), int(round(y * VERT_SCALE))


def click(x, y, double=False):
    px, py = to_phys(x, y)
    u32.SetCursorPos(px, py)
    time.sleep(0.05)
    for _ in range(2 if double else 1):
        u32.mouse_event(0x0002, 0, 0, 0, 0)
        time.sleep(0.03)
        u32.mouse_event(0x0004, 0, 0, 0, 0)
        time.sleep(0.06)


VK = {
    "ENTER": 0x0D, "TAB": 0x09, "ESC": 0x1B, "BACKSPACE": 0x08,
    "DELETE": 0x2E, "SPACE": 0x20, "LEFT": 0x25, "UP": 0x26,
    "RIGHT": 0x27, "DOWN": 0x28, "HOME": 0x24, "END": 0x23,
    "CTRL": 0x11, "ALT": 0x12, "SHIFT": 0x10, "A": 0x41, "C": 0x43,
    "V": 0x56, "L": 0x4C, "F": 0x46, "R": 0x52, "T": 0x54, "W": 0x57,
}


def key(name):
    parts = [p.strip().upper() for p in name.replace("+", " ").split()]
    downs = []
    for p in parts:
        code = VK.get(p)
        if code is None:
            sys.exit(f"unknown key {p!r}")
        u32.keybd_event(code, 0, 0, None)
        downs.append(code)
        time.sleep(0.02)
    for code in reversed(downs):
        u32.keybd_event(code, 0, 0x0002, None)
        time.sleep(0.02)


def paste(text):
    # clipboard via user32/kernel32
    k32.OpenClipboard(None)
    k32.EmptyClipboard()
    CF_UNICODETEXT = 13
    GMEM_MOVEABLE = 0x0002
    buf = ctypes.create_unicode_buffer(text)
    size = ctypes.sizeof(buf)
    h = k32.GlobalAlloc(GMEM_MOVEABLE, size)
    p = k32.GlobalLock(h)
    ctypes.memmove(p, buf, size)
    k32.GlobalUnlock(h)
    k32.SetClipboardData(CF_UNICODETEXT, h)
    k32.CloseClipboard()
    time.sleep(0.15)
    key("CTRL V")


def shot(path):
    from PIL import ImageGrab
    img = ImageGrab.grab()
    if img.width > SHOT_W:
        r = SHOT_W / img.width
        img = img.resize((SHOT_W, int(img.height * r)))
    img.save(path)
    print(f"shot {path}: {img.width}x{img.height}")


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    focus(sys.argv[1])
    time.sleep(0.25)
    for raw in sys.argv[2:]:
        op, _, rest = raw.partition(" ")
        op = op.lower()
        if op in ("click", "dblclick", "move"):
            x, y = (int(v) for v in rest.split())
            if op == "move":
                u32.SetCursorPos(*to_phys(x, y))
            else:
                click(x, y, double=(op == "dblclick"))
            print(f"{op} {x},{y}")
        elif op == "type":
            text = rest.replace("\\n", "\n")
            # send as unicode key events
            for ch in text:
                vk = u32.VkKeyScanW(ord(ch))
                if vk == -1:
                    paste(ch)
                    continue
                code, shift = vk & 0xFF, (vk >> 8) & 0xFF
                if shift & 1:
                    u32.keybd_event(0x10, 0, 0, None)
                u32.keybd_event(code, 0, 0, None)
                u32.keybd_event(code, 0, 2, None)
                if shift & 1:
                    u32.keybd_event(0x10, 0, 2, None)
                time.sleep(0.012)
            print(f"type {text[:40]!r}")
        elif op == "paste":
            paste(rest)
            print(f"paste {rest[:40]!r}")
        elif op == "key":
            key(rest)
            print(f"key {rest}")
        elif op == "wait":
            time.sleep(float(rest))
            print(f"wait {rest}")
        elif op == "shot":
            shot(rest)
        else:
            sys.exit(f"bad op {raw!r}")


if __name__ == "__main__":
    main()
