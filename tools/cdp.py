"""Drive a dedicated browser over CDP, no OS focus required.

Chrome on this box steals the foreground every ~4 s, which makes pixel clicking
unreliable. A separate browser instance with its own user-data-dir plus
--remote-debugging-port is immune to that and never touches the user's profile.

Usage:
    python tools/cdp.py launch [edge|chrome] [port]
    python tools/cdp.py nav https://example.com
    python tools/cdp.py eval "document.title"
    python tools/cdp.py text                    # visible innerText
    python tools/cdp.py shot out.png
    python tools/cdp.py hrefs
    python tools/cdp.py close
Every command except launch/close attaches to the first page target.
"""
import json
import os
import subprocess
import sys
import time

import requests
import websocket

PROFILE = r"C:\Users\kang\ssc-cdp-profile"
DEFAULT_PORT = 9224

BROWSERS = {
    "edge": r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "chrome": r"C:\Program Files\Google\Chrome\Application\chrome.exe",
}


def port():
    return int(os.environ.get("CDP_PORT", DEFAULT_PORT))


def base():
    return f"http://127.0.0.1:{port()}"


def targets():
    try:
        return requests.get(base() + "/json/list", timeout=3).json()
    except Exception:
        return []


def launch(which="edge", p=None):
    exe = BROWSERS[which]
    p = p or DEFAULT_PORT
    os.makedirs(PROFILE, exist_ok=True)
    args = [
        exe,
        f"--user-data-dir={PROFILE}",
        f"--remote-debugging-port={p}",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-features=msEdgeSidebarV2",
        "--window-size=1440,900",
        "about:blank",
    ]
    subprocess.Popen(args, close_fds=True)
    for _ in range(60):
        time.sleep(0.5)
        try:
            v = requests.get(f"http://127.0.0.1:{p}/json/version", timeout=2).json()
            print("up:", v.get("Browser"))
            return True
        except Exception:
            continue
    print("failed to start")
    return False


class Page:
    def __init__(self, wsurl):
        self.ws = websocket.create_connection(wsurl, timeout=45)
        self.id = 0

    def send(self, method, **params):
        self.id += 1
        self.ws.send(json.dumps({"id": self.id, "method": method, "params": params}))
        while True:
            msg = json.loads(self.ws.recv())
            if msg.get("id") == self.id:
                if "error" in msg:
                    raise RuntimeError(msg["error"])
                return msg.get("result", {})

    def eval(self, expr):
        r = self.send(
            "Runtime.evaluate",
            expression=expr,
            returnByValue=True,
            awaitPromise=True,
            userGesture=True,
        )
        res = r.get("result", {})
        if r.get("exceptionDetails"):
            return {"error": r["exceptionDetails"].get("text", "js error")}
        return res.get("value")

    def nav(self, url):
        self.send("Page.navigate", url=url)

    def shot(self, path, full=False):
        r = self.send("Page.captureScreenshot", format="png", captureBeyondViewport=full)
        import base64
        with open(path, "wb") as f:
            f.write(base64.b64decode(r["data"]))
        return path


def page():
    ts = [t for t in targets() if t["type"] == "page"]
    if not ts:
        raise SystemExit("no page target; run launch first")
    return Page(ts[0]["webSocketDebuggerUrl"])


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return
    cmd = sys.argv[1]
    if cmd == "launch":
        which = sys.argv[2] if len(sys.argv) > 2 else "edge"
        p = int(sys.argv[3]) if len(sys.argv) > 3 else None
        launch(which, p)
        return
    if cmd == "close":
        try:
            requests.get(base() + "/json/close/" + targets()[0]["id"], timeout=3)
        except Exception:
            pass
        return
    pg = page()
    if cmd == "nav":
        pg.nav(sys.argv[2])
        print("nav", sys.argv[2])
    elif cmd == "eval":
        print(json.dumps(pg.eval(sys.argv[2]), ensure_ascii=False, indent=1))
    elif cmd == "text":
        print(pg.eval("document.body ? document.body.innerText.slice(0,6000) : ''"))
    elif cmd == "hrefs":
        print(pg.eval(
            "JSON.stringify([...document.querySelectorAll('a')].map(a=>({t:a.innerText.trim().slice(0,60),h:a.href})).filter(x=>x.t),null,1)"
        ))
    elif cmd == "shot":
        print(pg.shot(sys.argv[2] if len(sys.argv) > 2 else "cdp.png"))
    elif cmd == "url":
        print(pg.eval("location.href"))
    elif cmd == "type":
        pg.send("Input.insertText", text=sys.argv[2])
        print("typed", len(sys.argv[2]), "chars")
    elif cmd == "key":
        name = sys.argv[2]
        codes = {"ENTER": (13, "Enter", "\r"), "TAB": (9, "Tab", "\t"),
                 "ESC": (27, "Escape", ""), "BACKSPACE": (8, "Backspace", "")}
        vk, keyname, text = codes[name]
        pg.send("Input.dispatchKeyEvent", type="keyDown", windowsVirtualKeyCode=vk,
                key=keyname, text=text)
        pg.send("Input.dispatchKeyEvent", type="keyUp", windowsVirtualKeyCode=vk, key=keyname)
        print("key", name)
    elif cmd == "click":
        sel = sys.argv[2]
        r = pg.eval(
            "(()=>{const e=document.querySelector(%r);if(!e)return 'missing';"
            "const b=e.getBoundingClientRect();"
            "return JSON.stringify({x:b.x+b.width/2,y:b.y+b.height/2,tag:e.tagName,"
            "t:(e.innerText||e.value||'').slice(0,40)});})()" % sel
        )
        print("target", r)
        if r and r != "missing" and not r.startswith("{"):
            pass
        else:
            try:
                box = json.loads(r)
            except Exception:
                raise SystemExit("cannot locate " + sel)
            pg.send("Input.dispatchMouseEvent", type="mousePressed", x=box["x"], y=box["y"],
                    button="left", clickCount=1)
            pg.send("Input.dispatchMouseEvent", type="mouseReleased", x=box["x"], y=box["y"],
                    button="left", clickCount=1)
            print("clicked", box)
    elif cmd == "waitfor":
        sel, timeout = sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 20
        t0 = time.time()
        while time.time() - t0 < timeout:
            if pg.eval("!!document.querySelector(%r)" % sel):
                print("found", sel)
                return
            time.sleep(0.7)
        print("timeout waiting", sel)
    elif cmd == "cookies":
        print(json.dumps(pg.send("Network.getAllCookies").get("cookies", [])[:5], ensure_ascii=False))
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
