#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
护栏自测：证明 guard.py 真的能拦住违规，而不是永远返回 0。

做法：把 ThirdRow.swiftpm 复制到临时目录，逐条注入违规代码，
用环境变量把 guard 指向副本，断言它以 BLOCK 失败并报出对应规则号。

    python tools/guard_selftest.py

全部通过才说明护栏有效。CI 里应当和 guard.py 一起跑。
"""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
PKG = ROOT / "ThirdRow.swiftpm"
BASELINE = ROOT / "docs" / "plan" / "guard_baseline.json"
GUARD = ROOT / "tools" / "guard.py"

# (规则号, 注入的文件, 注入的代码片段, 说明)
CASES = [
    ("G01", "Views/IntroView.swift",
     "\nprivate let _bad = Color(red: 0.9, green: 0.1, blue: 0.1)\n",
     "在 AppTheme 之外写颜色字面量"),
    ("G02", "Views/IntroView.swift",
     '\nprivate let _badText = "看不清黑板"\n',
     "在 L10n 之外写中文"),
    ("G03", "Views/IntroView.swift",
     "\nprivate let _badBlur = Text(\"x\").blur(radius: 4)\n",
     "非光学的 blur"),
    ("G04", "Views/IntroView.swift",
     "\nprivate let _badShadow = Text(\"x\").shadow(color: .black, radius: 4, x: -3, y: 2)\n",
     "阴影朝左（光源在左上）"),
    ("G06", "Views/IntroView.swift",
     "\nprivate let _badAnim = Animation.spring(response: 0.4)\n",
     "弹性动画"),
    ("G07", "Views/IntroView.swift",
     "\nprivate let _badFont = Text(\"x\").font(.system(size: 33))\n",
     "基线之外的新字号"),
    ("G08", "Views/IntroView.swift",
     "\nprivate let _badNet = URLSession.shared\n",
     "联网（规则要求离线）"),
    ("G11", "Views/IntroView.swift",
     "\nprivate let _badTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in }\n",
     "视图层自建 Timer"),
    ("G12", "Views/IntroView.swift",
     "\nprivate let _badDur = Animation.easeIn(duration: 1.37)\n",
     "基线之外的新动画时长"),
    ("G13", "Views/IntroView.swift",
     "\nprivate let _badDelay = Animation.easeIn(duration: 0.5).delay(2.5)\n",
     "delay 超过 1 秒"),
    ("G14", "Views/IntroView.swift",
     "\nprivate let _badMix = Color.mix(with: .red, by: 0.5)\n",
     "iOS 18 专有 API"),
    ("G15", "Views/IntroView.swift",
     "\nprivate let _badRot = Text(\"x\").rotationEffect(.degrees(37))\n",
     "装饰性大角度旋转"),
    ("G05", "Views/IntroView.swift",
     "\nprivate let _badGrad = RadialGradient(colors: [.red], center: .center, startRadius: 1, endRadius: 2)\n",
     "径向渐变"),
    ("G09", "Package.swift", 'path: "."', "破坏 .swiftpm 的 path: \".\"", "remove"),
]

# (规则号, 文件, 片段, 说明, 模式)；模式缺省为 append，remove 表示删掉该片段
CASES = [(c[0], c[1], c[2], c[3], c[4] if len(c) > 4 else "append") for c in CASES]


def run_guard(pkg: pathlib.Path) -> dict:
    env = dict(os.environ)
    env["THIRDROW_PKG"] = str(pkg)
    env["THIRDROW_BASELINE"] = str(BASELINE)
    p = subprocess.run([sys.executable, str(GUARD), "--json"],
                       capture_output=True, text=True, env=env, cwd=str(ROOT))
    try:
        data = json.loads(p.stdout)
    except json.JSONDecodeError:
        data = {"block": [], "debt": [], "raw": p.stdout + p.stderr}
    data["exit"] = p.returncode
    return data


def run_guard_ci(root: pathlib.Path) -> dict:
    """G26/G27 读的是 workflow 文本，不是 Swift 源码，所以要另起一个入口。"""
    env = dict(os.environ)
    env["THIRDROW_PKG"] = str(PKG)
    env["THIRDROW_BASELINE"] = str(BASELINE)
    env["THIRDROW_ROOT"] = str(root)
    p = subprocess.run([sys.executable, str(GUARD), "--json"],
                       capture_output=True, text=True, env=env, cwd=str(ROOT))
    try:
        data = json.loads(p.stdout)
    except json.JSONDecodeError:
        data = {"block": [], "debt": [], "raw": p.stdout + p.stderr}
    data["exit"] = p.returncode
    return data


# (规则号, 相对路径, 原文, 换成, 说明)
CI_CASES = [
    ("G26", ".github/workflows/build.yml",
     "runs-on: xcode-27", "runs-on: macos-15-intel",
     "把产线退回 Intel（构建立刻变绿，作品按规则作废）"),
    ("G26", ".github/workflows/build.yml",
     "-lt 27", "-lt 25",
     "把版本断言放宽（低于 27 的产物也能过）"),
    ("G27", "codemagic.yaml",
     "xcode: 27.2", "xcode: latest",
     "把 Codemagic 的版本改回 latest（会随镜像漂移）"),
]


def main() -> int:
    if not PKG.exists() or not BASELINE.exists():
        print("[selftest] 缺少 ThirdRow.swiftpm 或基线文件", file=sys.stderr)
        return 2

    base = run_guard(PKG)
    if base["exit"] != 0:
        print("[selftest] 真实代码本身就未通过护栏，先修好再自测：")
        for f in base["block"]:
            print(f'  {f["rule"]}  {f["msg"]}')
        return 1
    print(f'[selftest] 基线干净：0 BLOCK / {len(base["debt"])} DEBT')

    failed = []
    for rule, rel, snippet, why, mode in CASES:
        with tempfile.TemporaryDirectory() as td:
            pkg = pathlib.Path(td) / "ThirdRow.swiftpm"
            shutil.copytree(PKG, pkg)
            target = pkg / rel
            text = target.read_text(encoding="utf-8")
            if mode == "remove":
                if snippet not in text:
                    print(f"  SKIP {rule}  片段不在 {rel} 里，自测用例失效")
                    failed.append((rule, why, ["用例失效"]))
                    continue
                text = text.replace(snippet, 'path: "Sources"')
            else:
                text = text + snippet
            target.write_text(text, encoding="utf-8")
            res = run_guard(pkg)
            rules = {f["rule"] for f in res["block"]}
            ok = rule in rules and res["exit"] == 1
            print(f'  {"OK  " if ok else "FAIL"} {rule}  {why}')
            if not ok:
                failed.append((rule, why, sorted(rules)))

    if failed:
        print(f"\n[selftest] {len(failed)} 条护栏没有拦住违规：")
        for rule, why, got in failed:
            print(f"  {rule} ({why}) —— 实际报出：{got}")
        return 1

    # CI 规则单独一轮：改的是 workflow 文本，拷 Swift 包测不到。
    ci_failed = []
    for rule, rel, original, replacement, why in CI_CASES:
        with tempfile.TemporaryDirectory() as td:
            root = pathlib.Path(td)
            src = ROOT / rel
            if not src.is_file() or original not in src.read_text(encoding="utf-8"):
                print(f"  SKIP {rule}  {rel} 里找不到 {original!r}，用例失效")
                ci_failed.append((rule, why, ["用例失效"]))
                continue
            dst = root / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_text(src.read_text(encoding="utf-8").replace(original, replacement),
                           encoding="utf-8")
            res = run_guard_ci(root)
            rules = {f["rule"] for f in res["block"]}
            ok = rule in rules and res["exit"] == 1
            print(f'  {"OK  " if ok else "FAIL"} {rule}  {why}')
            if not ok:
                ci_failed.append((rule, why, sorted(rules)))

    if ci_failed:
        print(f"\n[selftest] {len(ci_failed)} 条 CI 规则没有拦住违规：")
        for rule, why, got in ci_failed:
            print(f"  {rule} ({why}) —— 实际报出：{got}")
        return 1

    print(f"\n[selftest] 全部 {len(CASES) + len(CI_CASES)} 条护栏有效。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
