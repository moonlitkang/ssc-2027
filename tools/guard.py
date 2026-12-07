#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ThirdRow 代码护栏。

把 AGENTS.md / docs/plan/ART_CONTRACT.md 里的规则变成机器判定，
让接手这个项目的 AI 无法凭自己的审美把作品改出界。

    python tools/guard.py                 # 常规检查，0 BLOCK 才算通过
    python tools/guard.py --json          # 机器可读输出
    python tools/guard.py --strict        # 提交前模式：所有 DEBT 升级为 BLOCK
    python tools/guard.py --update --reason "为什么必须突破基线"

两类规则：
  * 绝对规则（G01/G02/G04/G08/G09/G11/G13/G14/G26/G27）—— 没有白名单，--update 也豁免不了。
  * 基线规则（G03/G05/G06/G07/G12/G15）—— 只能通过 --update 扩大，且理由会写进
    docs/plan/guard_baseline.json 的 changelog，评审可见。
  * DEBT（G10/G16/G20~G24）—— 已知债务，报但不阻塞；--strict 下升级为 BLOCK。

退出码：0 = 无 BLOCK；1 = 有 BLOCK；2 = 参数或环境错误。
"""
import argparse
import datetime
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PKG = pathlib.Path(os.environ.get("THIRDROW_PKG", ROOT / "ThirdRow.swiftpm"))
BASELINE_PATH = pathlib.Path(
    os.environ.get("THIRDROW_BASELINE", ROOT / "docs" / "plan" / "guard_baseline.json"))
# CI 文件所在的根。单独一个变量是为了让自测能指向临时目录：
# 这两条规则检查的是 workflow 文本，不是 Swift 源码，靠拷 PKG 测不到。
CI_ROOT = pathlib.Path(os.environ.get("THIRDROW_ROOT", ROOT))

THEME = "Utilities/AppTheme.swift"
L10N = "Core/Models/L10n.swift"
EYESTATE = "Core/Models/EyeState.swift"
CONTACT_SHADOW = "Utilities/ContactShadow.swift"

# ---------------------------------------------------------------- 工具函数

def strip_comments(src: str) -> str:
    """把注释替换成空格，保留换行，保证行号不变。"""
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            while i < n and src[i] != "\n":
                out.append(" ")
                i += 1
        elif c == "/" and i + 1 < n and src[i + 1] == "*":
            out.append("  ")
            i += 2
            while i < n and not (src[i] == "*" and i + 1 < n and src[i + 1] == "/"):
                out.append("\n" if src[i] == "\n" else " ")
                i += 1
            out.append("  ")
            i += 2
        elif c == '"':
            out.append(c)
            i += 1
            while i < n and src[i] != '"':
                if src[i] == "\\" and i + 1 < n:
                    out.append(src[i])
                    i += 1
                out.append(src[i])
                i += 1
            if i < n:
                out.append(src[i])
                i += 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def balanced_arg(src: str, open_idx: int):
    """src[open_idx] 必须是 '('，返回括号内的文本与结束下标。"""
    depth = 0
    i = open_idx
    while i < len(src):
        if src[i] == "(":
            depth += 1
        elif src[i] == ")":
            depth -= 1
            if depth == 0:
                return src[open_idx + 1:i], i
        i += 1
    return src[open_idx + 1:], len(src) - 1


def find_calls(src: str, marker: str):
    """找出所有 marker(...) 调用，返回 [(行号, 参数文本)]。"""
    res = []
    for m in re.finditer(re.escape(marker), src):
        j = m.end()
        while j < len(src) and src[j] in " \t\n":
            j += 1
        if j < len(src) and src[j] == "(":
            arg, _ = balanced_arg(src, j)
            line = src.count("\n", 0, m.start()) + 1
            res.append((line, arg))
    return res


def rel(p: pathlib.Path) -> str:
    return p.relative_to(PKG).as_posix()


# ---------------------------------------------------------------- 事实抽取

def collect():
    files = sorted(PKG.rglob("*.swift"))
    facts = {
        "color_literals": [], "theme_bases": [], "font_sizes": {}, "font_size_locs": [],
        "font_dynamic": 0,
        "durations": {}, "duration_locs": [], "delays": [], "shadows": [], "blurs": [],
        "gradients": {}, "forbidden": [], "network": [], "chinese": [],
        "rotations": [], "timers": [], "accessibility": 0, "ios17": [],
    }
    for f in files:
        r = rel(f)
        raw = f.read_text(encoding="utf-8", errors="replace")
        src = strip_comments(raw)

        for m in re.finditer(r"(?<![\w.])(?:UI)?Color\(\s*red:", src):
            facts["color_literals"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1})
        for m in re.finditer(r"static\s+let\s+(\w+)\s*=\s*(?:UI)?Color\(\s*red:", src):
            facts["theme_bases"].append({"name": m.group(1), "file": r,
                                         "line": src.count("\n", 0, m.start()) + 1})

        for m in re.finditer(r"\.font\(\s*\.system\(\s*size:\s*([0-9]+(?:\.[0-9]+)?)", src):
            k = m.group(1)
            facts["font_sizes"][k] = facts["font_sizes"].get(k, 0) + 1
            facts["font_size_locs"].append({"size": k, "file": r,
                                            "line": src.count("\n", 0, m.start()) + 1})
        for m in re.finditer(r"\.font\(\s*\.system\(\s*size:\s*(?![0-9])", src):
            facts["font_dynamic"] += 1

        for m in re.finditer(r"\.(?:easeIn|easeOut|easeInOut|linear)\(\s*duration:\s*([0-9]+(?:\.[0-9]+)?)", src):
            k = m.group(1)
            facts["durations"][k] = facts["durations"].get(k, 0) + 1
            facts["duration_locs"].append({"duration": k, "file": r,
                                           "line": src.count("\n", 0, m.start()) + 1})
        for m in re.finditer(r"\.delay\(\s*([0-9]+(?:\.[0-9]+)?)", src):
            facts["delays"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1,
                                    "value": float(m.group(1))})

        for line, arg in find_calls(src, ".shadow"):
            xm = re.search(r"\bx:\s*(-?[0-9]+(?:\.[0-9]+)?)", arg)
            ym = re.search(r"\by:\s*(-?[0-9]+(?:\.[0-9]+)?)", arg)
            facts["shadows"].append({"file": r, "line": line,
                                     "x": float(xm.group(1)) if xm else 0.0,
                                     "y": float(ym.group(1)) if ym else 0.0})

        for line, arg in find_calls(src, ".blur"):
            a = re.sub(r"\s+", " ", arg.strip())
            facts["blurs"].append({"file": r, "line": line, "arg": a})

        for g in ("LinearGradient", "RadialGradient", "AngularGradient", "MeshGradient"):
            c = len(re.findall(g, src))
            if c:
                facts["gradients"][g] = facts["gradients"].get(g, 0) + c

        for pat, why in (
            (r"spring\(", "弹性动画"), (r"repeatForever", "循环动画"),
            (r"phaseAnimator", "相位动画"), (r"keyframeAnimator", "关键帧动画"),
            (r"symbolEffect", "符号动效"), (r"TimelineView", "自建时钟"),
        ):
            for m in re.finditer(pat, src):
                facts["forbidden"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1,
                                           "token": m.group(0), "why": why})

        for pat in (r"URLSession", r"AuthenticationServices", r"ASAuthorization",
                    r"https?://", r"Firebase", r"Crashlytics", r"Analytics",
                    r"WKWebView", r"SFSafariViewController", r"NWConnection"):
            for m in re.finditer(pat, src):
                facts["network"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1,
                                         "token": m.group(0)})

        for m in re.finditer(r"[\u4e00-\u9fff]", src):
            facts["chinese"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1})

        for m in re.finditer(r"rotationEffect\(\s*\.degrees\(\s*(-?[0-9]+(?:\.[0-9]+)?)", src):
            facts["rotations"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1,
                                       "deg": float(m.group(1))})

        for m in re.finditer(r"\bTimer\b", src):
            facts["timers"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1})

        facts["accessibility"] += len(re.findall(
            r"accessibility(?:Label|Hint|Value|AddTraits|Hidden|Element)", src))

        for pat, why in ((r"Color\.mix\(", "iOS 18"), (r"scrollPosition", "iOS 17"),
                         (r"onChange\([^)]*\)\s*\{\s*\w+\s*,\s*\w+\s+in", "iOS 17 双参 onChange")):
            for m in re.finditer(pat, src):
                facts["ios17"].append({"file": r, "line": src.count("\n", 0, m.start()) + 1,
                                       "token": m.group(0)[:40], "why": why})

    pkg = PKG / "Package.swift"
    facts["package"] = {
        "exists": pkg.exists(),
        "apple_product_types": bool(pkg.exists() and "import AppleProductTypes" in pkg.read_text(encoding="utf-8", errors="replace")),
        "path_dot": bool(pkg.exists() and re.search(r'path:\s*"\."', pkg.read_text(encoding="utf-8", errors="replace"))),
        "ios16": bool(pkg.exists() and re.search(r'\.iOS\("16\.0"\)', pkg.read_text(encoding="utf-8", errors="replace"))),
        "placeholder_icon": bool(pkg.exists() and ".placeholder(" in pkg.read_text(encoding="utf-8", errors="replace")),
    }
    return facts


OPTICAL = re.compile(r"^(?:defocus|Defocus|discBlur|DiscBlur)\b")

# A second argument is allowed after the radius, e.g.
#   .blur(radius: defocus.radius(at: 4.0, width: w), opaque: false)
# `find_calls` hands back the whole argument list, so the optical test has to
# look at the `radius:` value rather than at the list. The old pattern anchored
# at the start of the argument list, which meant *no* call ever matched it —
# every optical blur in the project was passing on its baseline whitelist
# entry instead, and a brand new optical blur was indistinguishable from a
# hand-tuned magic number. That is the exact failure this rule exists to catch,
# so the rule itself had to be fixed rather than the new call whitelisted.
RADIUS_VALUE = re.compile(r"^radius:\s*(.+?)(?:,\s*\w+\s*:|$)", re.S)


def is_optical(arg: str) -> bool:
    arg = arg.strip()
    if OPTICAL.match(arg):
        return True
    m = RADIUS_VALUE.match(arg)
    return bool(m and OPTICAL.match(m.group(1).strip()))


# ---------------------------------------------------------------- 判定

def judge(facts, base, strict=False):
    allow = base.get("allow", {})
    budgets = base.get("budgets", {})
    F = []

    def add(rule, level, msg, where=""):
        F.append({"rule": rule, "level": level, "msg": msg, "where": where})

    # G01 颜色字面量只在 AppTheme
    for c in facts["color_literals"]:
        if c["file"] != THEME:
            add("G01", "BLOCK", f"颜色字面量出现在 {THEME} 之外", f'{c["file"]}:{c["line"]}')

    # G02 中文只在 L10n
    for c in facts["chinese"]:
        if c["file"] != L10N:
            add("G02", "BLOCK", "中文字符出现在 L10n.swift 之外（提交版必须全英文）",
                f'{c["file"]}:{c["line"]}')

    # G03 非光学 blur
    blur_ok = {(b["file"], b["arg"]) for b in allow.get("blur_exceptions", [])}
    for b in facts["blurs"]:
        if is_optical(b["arg"]):
            continue
        if (b["file"], b["arg"]) in blur_ok:
            continue
        add("G03", "BLOCK", f'非光学 .blur(radius: {b["arg"]}) —— 散焦必须来自光学模型',
            f'{b["file"]}:{b["line"]}')

    # G04 阴影方向
    #
    # The rule is about where shadows point, and `ContactShadow` cannot be
    # checked that way: its offsets are computed at runtime from an object's
    # height (`x: reach, y: reach`), so the literal reader sees zero and would
    # report a violation on the one file that gets the direction right by
    # construction. The direction lives in `LightRig` instead, so that is what
    # gets checked — a positive offset constant means every shadow this project
    # casts falls down and to the right, whatever the modifier passes it.
    rig = PKG / "Utilities" / "ContactShadow.swift"
    if rig.exists():
        rig_src = rig.read_text(encoding="utf-8")
        m = re.search(r"static let offsetPerHeight:\s*CGFloat\s*=\s*(-?[0-9.]+)", rig_src)
        if not m:
            add("G04", "BLOCK", "ContactShadow.swift 里找不到 offsetPerHeight 常量，无法判定光源方向",
                "Utilities/ContactShadow.swift")
        elif float(m.group(1)) <= 0:
            add("G04", "BLOCK",
                f"LightRig.offsetPerHeight = {m.group(1)} —— 光源在左上，影子必须落向右下",
                "Utilities/ContactShadow.swift")

    for s in facts["shadows"]:
        if s["file"].endswith("ContactShadow.swift"):
            continue
        if s["x"] < 0 or s["y"] <= 0:
            add("G04", "BLOCK", f'阴影方向违规 x={s["x"]} y={s["y"]}（光源在左上，影子必须落向右下）',
                f'{s["file"]}:{s["line"]}')

    # G05 非线性渐变
    grad_ok = {(g["file"], g["type"]) for g in allow.get("gradient_exceptions", [])}
    for g in ("RadialGradient", "AngularGradient", "MeshGradient"):
        n = facts["gradients"].get(g, 0)
        if n and not any(t == g for _, t in grad_ok):
            add("G05", "BLOCK", f"{g} × {n} 不允许（本作只有墙/地两道线性渐变）", "ThirdRow.swiftpm")

    # G06 装饰性动效
    for x in facts["forbidden"]:
        add("G06", "BLOCK", f'{x["token"]} —— {x["why"]}，违反动效语言', f'{x["file"]}:{x["line"]}')

    # G07 字号
    ok_sizes = {float(s) for s in allow.get("font_sizes", [])}
    for loc in facts["font_size_locs"]:
        if float(loc["size"]) not in ok_sizes:
            add("G07", "BLOCK", f'新数字字号 {loc["size"]} 不在基线内（要加先 --update 并写理由）',
                f'{loc["file"]}:{loc["line"]}')

    # G08 联网 / 登录
    for x in facts["network"]:
        add("G08", "BLOCK", f'{x["token"]} —— 规则要求离线、无登录、无埋点', f'{x["file"]}:{x["line"]}')

    # G09 包格式
    p = facts["package"]
    if not p["exists"]:
        add("G09", "BLOCK", "Package.swift 不存在", "ThirdRow.swiftpm")
    else:
        if not p["apple_product_types"]:
            add("G09", "BLOCK", 'Package.swift 缺少 import AppleProductTypes（.swiftpm 格式）', "Package.swift")
        if not p["path_dot"]:
            add("G09", "BLOCK", 'Package.swift 缺少 path: "."', "Package.swift")
        if not p["ios16"]:
            add("G09", "BLOCK", '平台下限必须是 .iOS("16.0")（作者设备为 iOS 16.7）', "Package.swift")

    # G10 占位图标
    if p["placeholder_icon"]:
        add("G10", "BLOCK" if strict else "DEBT", "图标仍是 .placeholder(...)（T0）", "Package.swift")

    # G11 Timer 位置
    for t in facts["timers"]:
        if t["file"] != EYESTATE:
            add("G11", "BLOCK", "视图层不许自建 Timer", f'{t["file"]}:{t["line"]}')

    # G12 动画时长
    ok_dur = {float(d) for d in allow.get("durations", [])}
    for loc in facts["duration_locs"]:
        if float(loc["duration"]) not in ok_dur:
            add("G12", "BLOCK", f'新动画时长 {loc["duration"]}s 不在基线内（档位见 ART_CONTRACT §5）',
                f'{loc["file"]}:{loc["line"]}')

    # G13 delay 上限
    for d in facts["delays"]:
        if d["value"] > 1.0:
            add("G13", "BLOCK", f'delay {d["value"]}s > 1.0（3 分钟体验预算）', f'{d["file"]}:{d["line"]}')

    # G14 iOS 17/18 API
    for x in facts["ios17"]:
        add("G14", "BLOCK", f'{x["token"]} —— {x["why"]} 专有，平台下限是 iOS 16', f'{x["file"]}:{x["line"]}')

    # G26/G27 构建工具链
    #
    # 规则要求「built with and run on Xcode 27 or later」。Xcode 27 只跑
    # Apple Silicon：macos-26 / macos-26-intel 最高 26.6。这条检查存在的唯一
    # 原因，是它太容易被「顺手修好」——有人看到 CI 挂了，把 runs-on 改回
    # macos-15-intel，构建立刻变绿，而作品在规则上已经废了，且编译不报错。
    workflow = CI_ROOT / ".github" / "workflows" / "build.yml"
    if workflow.is_file():
        text = workflow.read_text(encoding="utf-8", errors="replace")
        runner = re.search(r"runs-on:\s*(\S+)", text)
        label = (runner.group(1) if runner else "").strip("\"'")
        if not re.match(r"xcode-27(-xlarge)?$", label):
            add("G26", "BLOCK",
                f'产线 runner 是 "{label or "未声明"}"，必须是 xcode-27（Xcode 27 只跑 Apple Silicon）',
                ".github/workflows/build.yml")
        if not re.search(r"MAJOR[\s\S]{0,400}?-lt\s+27|-ge\s+27", text):
            add("G26", "BLOCK",
                "产线没有断言 Xcode 主版本 ≥ 27；低于 27 的产物不能提交，必须构建失败",
                ".github/workflows/build.yml")

    codemagic = CI_ROOT / "codemagic.yaml"
    if codemagic.is_file():
        cm = codemagic.read_text(encoding="utf-8", errors="replace")
        m = re.search(r"^\s*xcode:\s*(\S+)", cm, re.M)
        ver = (m.group(1) if m else "").strip("\"'")
        if ver == "latest":
            add("G27", "BLOCK",
                "codemagic xcode 写成 latest：会随镜像漂移，提交版本必须是写死的 27.x",
                "codemagic.yaml")
        elif ver and ver.split(".")[0].isdigit() and int(ver.split(".")[0]) < 27:
            add("G27", "BLOCK", f'codemagic xcode {ver} < 27，不满足提交要求', "codemagic.yaml")

    # G15 大角度旋转
    rot_ok = {(r["file"], r["deg"]) for r in allow.get("rotation_exceptions", [])}
    for r in facts["rotations"]:
        if abs(r["deg"]) > 8 and (r["file"], r["deg"]) not in rot_ok:
            add("G15", "BLOCK", f'rotationEffect {r["deg"]}° 超出粉笔抖动范围且不在白名单',
                f'{r["file"]}:{r["line"]}')

    # ---- DEBT ----
    theme_literals = len(facts["theme_bases"])
    if theme_literals > budgets.get("theme_color_literals_max", 8):
        add("G20", "DEBT", f'AppTheme 基色 {theme_literals} 个 > {budgets.get("theme_color_literals_max", 8)}（T2）', THEME)
    n_sizes = len(facts["font_sizes"])
    if n_sizes > budgets.get("font_sizes_max", 6):
        add("G21", "DEBT", f'数字字号 {n_sizes} 档 > {budgets.get("font_sizes_max", 6)}（T5）', "ThirdRow.swiftpm")
    if facts["accessibility"] == 0:
        add("G16", "DEBT", "无障碍标签 0 个（T13）", "ThirdRow.swiftpm")
    if any(t["file"] == EYESTATE for t in facts["timers"]):
        add("G22", "DEBT", "EyeState 仍用 30 Hz Timer，应换 CADisplayLink（T8）", EYESTATE)
    lg = facts["gradients"].get("LinearGradient", 0)
    if lg > budgets.get("linear_gradient_max", 4):
        add("G23", "DEBT", f'LinearGradient {lg} 处 > {budgets.get("linear_gradient_max", 4)}', "ThirdRow.swiftpm")
    if not (PKG / CONTACT_SHADOW).exists():
        n = len(facts["shadows"])
        if n:
            add("G24", "DEBT", f"{n} 处 .shadow 尚未收进 ContactShadow.swift（T3）", "ThirdRow.swiftpm")

    if strict:
        for x in F:
            if x["level"] == "DEBT":
                x["level"] = "BLOCK"
    return F


# ---------------------------------------------------------------- 基线

DEFAULT_BUDGETS = {
    "theme_color_literals_max": 8,
    "font_sizes_max": 6,
    "linear_gradient_max": 4,
}


def build_baseline(facts, reason, old=None):
    base = old or {"version": 1, "changelog": []}
    base["allow"] = {
        "font_sizes": sorted((float(k) for k in facts["font_sizes"]), key=float),
        "durations": sorted((float(k) for k in facts["durations"]), key=float),
        "blur_exceptions": [
            {"file": b["file"], "arg": b["arg"], "line": b["line"],
             "reason": "现状白名单，T7 迁移到光学模型时移除"}
            for b in facts["blurs"] if not is_optical(b["arg"])
        ],
        "rotation_exceptions": [
            {"file": r["file"], "deg": r["deg"], "line": r["line"],
             "reason": "指针/笔杆角度，非装饰性旋转"}
            for r in facts["rotations"] if abs(r["deg"]) > 8
        ],
        "gradient_exceptions": [],
    }
    base["budgets"] = base.get("budgets", DEFAULT_BUDGETS)
    base["facts"] = {
        "color_literals": len(facts["color_literals"]),
        "theme_color_literals": sum(1 for c in facts["color_literals"] if c["file"] == THEME),
        "font_sizes": facts["font_sizes"],
        "font_dynamic": facts["font_dynamic"],
        "durations": facts["durations"],
        "shadows": facts["shadows"],
        "blurs": facts["blurs"],
        "gradients": facts["gradients"],
        "rotations": facts["rotations"],
        "timers": facts["timers"],
        "accessibility": facts["accessibility"],
        "package": facts["package"],
    }
    base["updated"] = datetime.datetime.now().isoformat(timespec="seconds")
    base["changelog"].append({"at": base["updated"], "reason": reason})
    return base


def main():
    ap = argparse.ArgumentParser(description="ThirdRow 代码护栏")
    ap.add_argument("--json", action="store_true", help="机器可读输出")
    ap.add_argument("--strict", action="store_true", help="提交前模式：DEBT 升级为 BLOCK")
    ap.add_argument("--update", action="store_true", help="按当前代码重写基线")
    ap.add_argument("--reason", default="", help="--update 必填，写进 changelog")
    a = ap.parse_args()

    if not PKG.exists():
        print(f"[guard] 找不到 {PKG}", file=sys.stderr)
        return 2
    if a.update and not a.reason.strip():
        print("[guard] --update 必须带 --reason，理由会写进 changelog（评审可见）", file=sys.stderr)
        return 2

    facts = collect()
    old = json.loads(BASELINE_PATH.read_text(encoding="utf-8")) if BASELINE_PATH.exists() else None

    if a.update:
        base = build_baseline(facts, a.reason.strip(), old)
        BASELINE_PATH.parent.mkdir(parents=True, exist_ok=True)
        BASELINE_PATH.write_text(json.dumps(base, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[guard] 基线已更新 → {BASELINE_PATH}")
        print(f"[guard] 理由：{a.reason.strip()}")
        print("[guard] 注意：绝对规则（G01/G02/G04/G08/G09/G11/G13/G14）无法被 --update 豁免。")
        return 0

    if old is None:
        print("[guard] 没有基线文件。先跑：python tools/guard.py --update --reason \"初始基线\"", file=sys.stderr)
        return 2

    findings = judge(facts, old, strict=a.strict)
    blocks = [f for f in findings if f["level"] == "BLOCK"]
    debts = [f for f in findings if f["level"] == "DEBT"]

    if a.json:
        print(json.dumps({"block": blocks, "debt": debts,
                          "summary": {"block": len(blocks), "debt": len(debts)}},
                         ensure_ascii=False, indent=2))
    else:
        print(f"[guard] 扫描 {len(list(PKG.rglob('*.swift')))} 个 swift 文件")
        print(f"[guard] 基线：{BASELINE_PATH}（更新于 {old.get('updated', '?')}）")
        if blocks:
            print(f"\n=== BLOCK {len(blocks)} ===")
            for f in blocks:
                print(f'  {f["rule"]}  {f["msg"]}' + (f'  [{f["where"]}]' if f["where"] else ""))
        if debts:
            print(f"\n=== DEBT {len(debts)}（已知债务，不阻塞） ===")
            for f in debts:
                print(f'  {f["rule"]}  {f["msg"]}' + (f'  [{f["where"]}]' if f["where"] else ""))
        if not blocks and not debts:
            print("\n=== 干净：0 BLOCK / 0 DEBT ===")
        elif not blocks:
            print("\n=== 通过：0 BLOCK ===")

    return 1 if blocks else 0


if __name__ == "__main__":
    sys.exit(main())
