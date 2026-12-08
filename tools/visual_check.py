#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ThirdRow 视觉度量。

把"这一版好不好看"变成可测数字，让接手方无法用形容词蒙混过关。
阈值来自 docs/plan/visual_baseline.json 的 thresholds，规则编号对应
docs/plan/ART_CONTRACT.md §9。

    python tools/visual_check.py                  # 检查 docs/screens/
    python tools/visual_check.py --shots <目录>    # 检查另一批截图
    python tools/visual_check.py --warn           # 只报告，不阻塞（CI 早期用）
    python tools/visual_check.py --update --reason "为什么构图变了"
    python tools/visual_check.py --captured-at 2026-12-07   # 覆盖截图拍摄日期

度量项：
  board_area   黑板外接框占画面比例（黑板在不在、有多大）
  board_luma   黑板区平均亮度（黑板必须是全场最暗的大色块）
  sharp_ratio  黑板区清晰度 ÷ 前景清晰度（<1 = 黑板比前景糊）
  occlusion    黑板底边 12% 带内被暖色人头遮挡的比例
  palette      量化后面积 ≥1% 的主色簇数量（防止调色板膨胀）
  top_edge     顶部 6% 带的边缘密度（系统通知横幅会把它顶高）
  V10          截图是否晚于最近一次代码改动（防止拿旧图当基线）
"""
import argparse
import datetime
import json
import pathlib
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASELINE_PATH = ROOT / "docs" / "plan" / "visual_baseline.json"
DEFAULT_SHOTS = ROOT / "docs" / "screens"
PKG_REL = "ThirdRow.swiftpm"

BOARD_RGB = np.array([0.13, 0.19, 0.17], dtype=np.float32)  # AppTheme.board
BOARD_TOL = 0.045
# 外接框的行/列密度阈值：低于此的散点（通知横幅文字、噪点）不算黑板
BBOX_DENSITY = 0.05

BOARD_SHOTS = {"02-row3.png", "03-row7.png", "04-glasses.png"}
TEXT_SHOTS = {"01-intro.png", "05-recap.png"}

DEFAULT_THRESHOLDS = {
    "size": [2064, 2752],
    "board_area_min": 0.02,
    "board_area_max": 0.60,
    # 与 board_area_min 同值：比最小黑板面积还小的检出不可能是一块黑板。
    "board_absent_max": 0.02,
    "board_luma_max": 0.30,
    "sharp_ratio_row3_min": 0.25,
    "sharp_ratio_row7_max": 0.15,
    "sharp_ratio_glasses_gain": 2.0,
    "area_shrink_factor": 1.15,
    "occlusion_row3_max": 0.05,
    "occlusion_row7_min": 0.08,
    "palette_scene_max": 16,
    "palette_text_max": 6,
    "top_edge_delta_max": 0.004,
    "top_light_delta_max": 0.05,
    "board_area_drift_max": 0.15,
    "phone_vs_wall_min": 6.0,
    "sign_resolve_gain": 2.0,
    "region_wall_mean_max": 0.30,
    "region_sign_mean_min": 0.60,
}

# 第二、三章的量区。分数坐标 (x0, x1, y0, y1)，按 2026-12-08 Xcode 27 的截图实测标定。
#
# 写死是有意的。这两个场景没有黑板那种"能被颜色掩膜找出来"的锚点（一块手机、
# 一块灯箱），所以量区只能按构图坐标给；构图一变它们就会失败，而失败正是
# 它们该做的事：先看新图，再改量区，不要反过来。
#
#   phone  06 里手机的文字区 —— 全画面唯一 0 模糊的东西
#   wall   06 里窗与门之间的远墙 —— 4 m，全场最糊的东西
#   sign   07/08 里灯箱的纸面区 —— 同一块区域，一糊一清，这是 V12 的全部依据
REGIONS = {
    "06-bedtime.png": {
        "phone": (0.38, 0.62, 0.52, 0.62),
        "wall": (0.50, 0.66, 0.18, 0.42),
    },
}

# 07/08 的牌子不写死坐标，按亮度自己找。
#
# 写死过一次，结果是每改一次构图就要重标一次，而标错的那一版把量区放在了窗框上 ——
# 两帧数值完全相同，规则永远通过。牌子的定义就是一个又大又亮的矩形，这件事可以量：
# 在卡片内部找 luma > 0.92 的像素，取外接框，再往里收 18% 避开纸边。找不到就报错，
# 而不是默默量到别的东西上。
AUTO_PANEL = {"07-irreversible.png", "08-irreversible-sharp.png"}


# ---------------------------------------------------------------- 度量

def load(path):
    im = Image.open(path).convert("RGB")
    return im, np.asarray(im).astype(np.float32) / 255.0


def luma(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def edge_peak(l):
    """99.5 分位的 |拉普拉斯| —— 最强边缘的强度。

    比方差更适合当清晰度：方差会被区域面积稀释（大黑板上只有一行粉笔字时方差极小，
    但字本身可以非常锐利），而峰值只跟"最锐的那条边有多锐"有关。
    """
    lap = (-4.0 * l + np.roll(l, 1, 0) + np.roll(l, -1, 0)
           + np.roll(l, 1, 1) + np.roll(l, -1, 1))
    return float(np.percentile(np.abs(lap), 99.5))


def region_stats(l, box):
    """一个小矩形里的边缘峰值和平均亮度。box 是分数坐标 (x0, x1, y0, y1)。

     用标准差（区域对比度）而不是边缘峰值：实测下来，牌子上的字即使"读得出来"，
    15 pt 在 3 倍屏上是 45 px 高的字形、残余 3.8 px 模糊，拉普拉斯峰值只有 0.035，
    而平台上的色带噪声就有 0.023 —— 峰值分不开。标准差量的是"这块地方有没有
    高对比的细节"，同一块纸面 0.096（对准）对 0.035（糊），是 2.7 倍，分得开。

    均值不只是诊断：它是量区自己的哨兵。量区写死在截图坐标里，构图一变就会
    落到别的物体上（实测过一次：牌子区落在窗框上，两帧峰值完全相同，V12 因此
    永远通过）。记录均值之后，规则可以要求"这块区域确实是亮的纸面"，量区漂移
    就会以另一种方式失败，而不是安静地量错东西。
    """
    H, W = l.shape
    x0, x1 = int(box[0] * W), int(box[1] * W)
    y0, y1 = int(box[2] * H), int(box[3] * H)
    r = l[y0:y1, x0:x1]
    if r.size <= 16:
        return {"peak": 0.0, "contrast": 0.0, "mean": 0.0}
    return {"peak": edge_peak(r), "contrast": float(r.std()), "mean": float(r.mean())}


def auto_panel_box(l, thr=0.92):
    """在卡片内部按亮度找出那块牌子，返回分数坐标的量区（收进纸面 18%）。"""
    H, W = l.shape
    y0, y1 = int(0.15 * H), int(0.60 * H)
    x0, x1 = int(0.06 * W), int(0.94 * W)
    sub = l[y0:y1, x0:x1]
    m = sub > thr
    if m.mean() < 1e-4:
        return None
    ys, xs = np.where(m)
    bx0, bx1 = xs.min(), xs.max()
    by0, by1 = ys.min(), ys.max()
    if bx1 - bx0 < 20 or by1 - by0 < 6:
        return None
    dx, dy = (bx1 - bx0) * 0.18, (by1 - by0) * 0.18
    return ((x0 + bx0 + dx) / W, (x0 + bx1 - dx) / W,
            (y0 + by0 + dy) / H, (y0 + by1 - dy) / H)


def board_mask(a):
    near = np.abs(a - BOARD_RGB).max(axis=2) <= BOARD_TOL
    green = (a[..., 1] >= a[..., 0]) & (a[..., 1] >= a[..., 2])
    return near & green


def measure(path):
    im, a = load(path)
    H, W = a.shape[:2]
    L = luma(a)
    m = board_mask(a)

    out = {"size": [W, H], "mask_area": float(m.mean())}

    rows = np.where(m.sum(axis=1) > BBOX_DENSITY * W)[0]
    cols = np.where(m.sum(axis=0) > BBOX_DENSITY * H)[0]
    if len(rows) and len(cols):
        y0, y1, x0, x1 = int(rows[0]), int(rows[-1]), int(cols[0]), int(cols[-1])
        bh, bw = max(1, y1 - y0), max(1, x1 - x0)
        out["board_bbox"] = [x0, y0, x1, y1]
        out["board_area"] = float(bw * bh) / float(W * H)
        out["board_luma"] = float(L[y0:y1, x0:x1].mean())
        iy, ix = int(bh * 0.08), int(bw * 0.08)
        core = L[y0 + iy:y1 - iy, x0 + ix:x1 - ix]
        out["board_peak"] = edge_peak(core) if core.size else 0.0
        band_y0 = int(y1 - bh * 0.12)
        band = a[band_y0:y1, x0:x1]
        bl = L[band_y0:y1, x0:x1]
        warm = (band[..., 0] > band[..., 1] + 0.02) & (band[..., 0] > band[..., 2] + 0.03) & (bl < 0.5)
        out["occlusion"] = float(warm.mean()) if warm.size else 0.0
    else:
        out["board_bbox"] = None
        out["board_area"] = 0.0
        out["board_luma"] = None
        out["board_peak"] = 0.0
        out["occlusion"] = 0.0

    fg = L[int(H * 0.85):, :]
    out["fg_peak"] = edge_peak(fg)
    out["sharp_ratio"] = (out["board_peak"] / out["fg_peak"]) if out["fg_peak"] > 0 else 0.0

    small = im.resize((258, 344))
    q = np.asarray(small.quantize(colors=32)).reshape(-1)
    counts = np.bincount(q, minlength=32) / q.size
    out["palette"] = int((counts >= 0.01).sum())
    out["palette_fine"] = int((counts >= 0.0015).sum())

    out["regions"] = {name: region_stats(L, box)
                      for name, box in REGIONS.get(pathlib.Path(path).name, {}).items()}
    if pathlib.Path(path).name in AUTO_PANEL:
        box = auto_panel_box(L)
        out["regions"]["sign"] = region_stats(L, box) if box else {"peak": 0.0, "contrast": 0.0, "mean": 0.0}
        out["sign_found"] = 1.0 if box else 0.0

    top = L[:int(H * 0.06), :]
    out["top_edge"] = float(np.abs(-4.0 * top + np.roll(top, 1, 0) + np.roll(top, -1, 0)
                                 + np.roll(top, 1, 1) + np.roll(top, -1, 1)).mean())
    out["top_light"] = float((top > 0.92).mean())
    return out


# ---------------------------------------------------------------- git

def git(args):
    try:
        p = subprocess.run(["git"] + args, cwd=str(ROOT), capture_output=True, text=True)
        return p.stdout.strip() if p.returncode == 0 else ""
    except Exception:
        return ""


def last_code_commit_date():
    return git(["log", "-1", "--format=%ad", "--date=short", "--", PKG_REL])


def commits_since(date_str):
    out = git(["log", "--since", date_str, "--format=%h %ad %s", "--date=short", "--", PKG_REL])
    return [l for l in out.splitlines() if l.strip()]


# ---------------------------------------------------------------- 判定

def judge(metrics, base, captured_at):
    th = base.get("thresholds", DEFAULT_THRESHOLDS)
    prev = base.get("shots", {})
    F = []

    def add(rule, shot, msg):
        F.append({"rule": rule, "shot": shot, "msg": msg})

    for shot, m in metrics.items():
        # Aspect and a floor on resolution, not an exact pixel count.
        #
        # The threshold used to be 2064×2752, which is one specific iPhone. The
        # CI now shoots on whatever simulator is listed first, and an iPad shot
        # is not a worse screenshot — it was failing a rule that was really
        # asserting "shot on the device I happened to use". What matters is that
        # it came off an iOS screen at a resolution worth measuring.
        w_px, h_px = m["size"]
        ratio = w_px / h_px if h_px else 0
        if min(w_px, h_px) < 1100 or not (0.60 <= ratio <= 0.80):
            add("V01", shot, f'尺寸 {m["size"]} 不像 iOS 屏幕（宽高比 {ratio:.2f}）')

        if shot in BOARD_SHOTS:
            if not (th["board_area_min"] <= m["board_area"] <= th["board_area_max"]):
                add("V02", shot, f'黑板占画面 {m["board_area"]:.3f} 不在 '
                                f'[{th["board_area_min"]}, {th["board_area_max"]}]')
            if m["board_luma"] is not None and m["board_luma"] > th["board_luma_max"]:
                add("V07", shot, f'黑板平均亮度 {m["board_luma"]:.3f} > {th["board_luma_max"]}'
                                f'（黑板必须是最暗的大色块）')
        else:
            if m["mask_area"] > th["board_absent_max"]:
                add("V02", shot, f'这一屏不该有黑板，却检出 {m["mask_area"]:.3f}')

        limit = th["palette_text_max"] if shot in TEXT_SHOTS else th["palette_scene_max"]
        if m["palette"] > limit:
            add("V06", shot, f'主色簇 {m["palette"]} > {limit}（调色板在膨胀）')

        if shot in prev:
            p = prev[shot]
            if abs(m["top_edge"] - p.get("top_edge", m["top_edge"])) > th["top_edge_delta_max"] or \
               abs(m["top_light"] - p.get("top_light", m["top_light"])) > th["top_light_delta_max"]:
                add("V05", shot, f'顶部带变化（edge {p.get("top_edge", 0):.4f}→{m["top_edge"]:.4f}，'
                                f'light {p.get("top_light", 0):.3f}→{m["top_light"]:.3f}）'
                                f'—— 检查是否出现系统通知横幅')
            pa = p.get("board_area", 0.0)
            if pa > 0 and shot in BOARD_SHOTS:
                drift = abs(m["board_area"] - pa) / pa
                if drift > th["board_area_drift_max"]:
                    add("V09", shot, f'黑板占画面相对基线漂移 {drift:.1%} > '
                                    f'{th["board_area_drift_max"]:.0%}（构图变了就 --update 并写理由）')

    def g(shot, key, default=0.0):
        return metrics.get(shot, {}).get(key, default)

    if "02-row3.png" in metrics and "03-row7.png" in metrics:
        a2, a3 = g("02-row3.png", "board_area"), g("03-row7.png", "board_area")
        if not a2 > a3 * th["area_shrink_factor"]:
            add("V03", "02/03", f'黑板没有随座位后退而缩小：{a2:.3f} vs {a3:.3f}'
                                f'（需要 T6/透视生效后的新截图）')

    if "02-row3.png" in metrics and g("02-row3.png", "sharp_ratio") < th["sharp_ratio_row3_min"]:
        add("V04", "02-row3.png", f'第 3 排黑板/前景清晰度比 {g("02-row3.png", "sharp_ratio"):.2f} '
                                  f'< {th["sharp_ratio_row3_min"]}（九月应该基本看得清）')
    if "03-row7.png" in metrics and g("03-row7.png", "sharp_ratio") > th["sharp_ratio_row7_max"]:
        add("V04", "03-row7.png", f'第 7 排黑板/前景清晰度比 {g("03-row7.png", "sharp_ratio"):.2f} '
                                  f'> {th["sharp_ratio_row7_max"]}（十二月必须明显糊）')
    if "03-row7.png" in metrics and "04-glasses.png" in metrics:
        r3, r4 = g("03-row7.png", "sharp_ratio"), g("04-glasses.png", "sharp_ratio")
        if not r4 >= r3 * th["sharp_ratio_glasses_gain"]:
            add("V04", "04-glasses.png", f'揭示后清晰度 {r4:.2f} 未达到第 7 排的 '
                                         f'{th["sharp_ratio_glasses_gain"]} 倍（{r3:.2f}）')

    if "02-row3.png" in metrics and g("02-row3.png", "occlusion") > th["occlusion_row3_max"]:
        add("V08", "02-row3.png", f'第 3 排遮挡 {g("02-row3.png", "occlusion"):.1%} '
                                  f'> {th["occlusion_row3_max"]:.0%}（前排不该挡黑板）')
    if "03-row7.png" in metrics and g("03-row7.png", "occlusion") < th["occlusion_row7_min"]:
        add("V08", "03-row7.png", f'第 7 排遮挡 {g("03-row7.png", "occlusion"):.1%} '
                                  f'< {th["occlusion_row7_min"]:.0%}（人头必须真实遮挡黑板下缘）')

    # V11 第二章：近处必须比远处清。这是那一章的全部主张，之前没有数字。
    r6 = g("06-bedtime.png", "regions")
    if r6:
        phone, wall = r6.get("phone", {}), r6.get("wall", {})
        if wall.get("mean", 1.0) > th.get("region_wall_mean_max", 0.30):
            add("V11", "06-bedtime.png",
                f'远墙量区平均亮度 {wall.get("mean", 0):.2f} 不像是那面暗墙'
                f'（> {th.get("region_wall_mean_max", 0.30)}）—— 量区漂移了，先把坐标改回来')
        else:
            ratio = phone.get("contrast", 0.0) / max(wall.get("contrast", 0.0), 1e-6)
            if ratio < th.get("phone_vs_wall_min", 6.0):
                add("V11", "06-bedtime.png",
                    f'手机区/远墙区对比度 {ratio:.1f} < {th.get("phone_vs_wall_min", 6.0)}'
                    f'（{phone.get("contrast", 0):.4f} / {wall.get("contrast", 0):.4f}）'
                    f' —— 手机必须锐、墙必须糊，否则"问题在墙不在屏幕"就没了')

    # V12 第三章：对准要让牌子清楚。同一块纸面，一糊一清。
    r7 = g("07-irreversible.png", "regions")
    r8 = g("08-irreversible-sharp.png", "regions")
    if r7 and r8:
        s7, s8 = r7.get("sign", {}), r8.get("sign", {})
        if not g("08-irreversible-sharp.png", "sign_found") or not g("07-irreversible.png", "sign_found"):
            add("V12", "07/08", "有一帧找不到那块牌子（画面里没有 luma > 0.92 的大矩形）"
                                "—— 灯箱被删了、被挡住了，或者亮度掉下来了")
        elif s8.get("mean", 0.0) < th.get("region_sign_mean_min", 0.60):
            add("V12", "07/08",
                f'牌子量区平均亮度 {s8.get("mean", 0):.2f} 不像是那块白纸'
                f'（< {th.get("region_sign_mean_min", 0.60)}）—— 量区漂移了，先把坐标改回来')
        else:
            gain = s8.get("contrast", 0.0) / max(s7.get("contrast", 0.0), 1e-6)
            if gain < th.get("sign_resolve_gain", 2.0):
                add("V12", "07/08",
                    f'对准后牌子区对比度只涨 {gain:.1f} 倍 < {th.get("sign_resolve_gain", 2.0)}'
                    f'（{s7.get("contrast", 0):.3f} → {s8.get("contrast", 0):.3f}）'
                    f' —— 转手机必须真的把句子转出来')

    # V10 截图必须晚于最近一次代码改动
    last = last_code_commit_date()
    if last and captured_at:
        if captured_at < last:
            newer = commits_since(captured_at)
            head = newer[:3]
            more = f"（共 {len(newer)} 个提交）" if len(newer) > 3 else ""
            add("V10", "全部", f'截图拍摄于 {captured_at}，但代码最后一次改动是 {last} —— '
                               f'这批图不能当基线。之后的提交：{head}{more}')
    return F


# ---------------------------------------------------------------- 主流程

def main():
    ap = argparse.ArgumentParser(description="ThirdRow 视觉度量")
    ap.add_argument("--shots", default=str(DEFAULT_SHOTS))
    ap.add_argument("--warn", action="store_true", help="只报告，退出码恒为 0")
    ap.add_argument("--update", action="store_true", help="重写基线")
    ap.add_argument("--reason", default="")
    ap.add_argument("--captured-at", default="", help="截图拍摄日期 YYYY-MM-DD，缺省取文件 mtime")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()

    shots_dir = pathlib.Path(a.shots)
    files = sorted(shots_dir.glob("*.png"))
    if not files:
        print(f"[visual] {shots_dir} 里没有 png", file=sys.stderr)
        return 2

    metrics = {p.name: measure(p) for p in files}
    if a.captured_at:
        captured_at = a.captured_at
    else:
        newest = max(p.stat().st_mtime for p in files)
        captured_at = datetime.date.fromtimestamp(newest).isoformat()

    old = json.loads(BASELINE_PATH.read_text(encoding="utf-8")) if BASELINE_PATH.exists() else None

    if a.update:
        if not a.reason.strip():
            print("[visual] --update 必须带 --reason", file=sys.stderr)
            return 2
        base = old or {"version": 1, "changelog": []}
        base["thresholds"] = base.get("thresholds", DEFAULT_THRESHOLDS)
        base["shots"] = metrics
        base["shots_captured_at"] = captured_at
        base["source_commit"] = git(["rev-parse", "--short", "HEAD"])
        base["updated"] = datetime.datetime.now().isoformat(timespec="seconds")
        base["changelog"].append({"at": base["updated"], "captured_at": captured_at,
                                  "reason": a.reason.strip()})
        BASELINE_PATH.parent.mkdir(parents=True, exist_ok=True)
        BASELINE_PATH.write_text(json.dumps(base, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[visual] 基线已更新 → {BASELINE_PATH}（截图拍摄于 {captured_at}）")
        print("[visual] 阈值未改动；要改阈值请手改 JSON 的 thresholds 并在 changelog 写明理由。")
        return 0

    if old is None:
        print("[visual] 没有基线。先跑：python tools/visual_check.py --update --reason \"初始基线\"",
              file=sys.stderr)
        return 2

    findings = judge(metrics, old, captured_at)

    if a.json:
        print(json.dumps({"captured_at": captured_at, "metrics": metrics, "findings": findings},
                         ensure_ascii=False, indent=2))
    else:
        print(f"[visual] 检查 {len(files)} 张截图（{shots_dir}），拍摄于 {captured_at}")
        print(f'{"截图":<24}{"黑板占比":>9}{"亮度":>7}{"清晰比":>8}{"遮挡":>8}{"主色":>6}'
              f'{"顶边":>9}  区域峰值')
        for name, m in metrics.items():
            bl = f'{m["board_luma"]:.3f}' if m["board_luma"] is not None else "  -  "
            regions = " ".join(f'{k}: c={v.get("contrast", 0):.3f} m={v.get("mean", 0):.2f}'
                               for k, v in m.get("regions", {}).items())
            print(f'{name:<24}{m["board_area"]:>9.3f}{bl:>7}{m["sharp_ratio"]:>8.2f}'
                  f'{m["occlusion"]:>8.1%}{m["palette"]:>6}{m["top_edge"]:>9.4f}  {regions}')
        if findings:
            print(f"\n=== FAIL {len(findings)} ===")
            for f in findings:
                print(f'  {f["rule"]}  [{f["shot"]}] {f["msg"]}')
        else:
            print("\n=== 全部通过 ===")

    if a.warn:
        return 0
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
