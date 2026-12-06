# ThirdRow 操作手册（T-0 → T14 逐步执行）

> 配套文档：`docs/plan/ART_TECH_REPORT.md`（为什么做、做成什么样）
> 规则与数值：`AGENTS.md`（硬规则）＋ `docs/plan/ART_CONTRACT.md`（视觉数值唯一来源）
> 机器检查：`python tools/guard.py`、`python tools/guard_selftest.py`、`python tools/visual_check.py`
> **动手前先读 `AGENTS.md`。本手册只讲"怎么敲"，不讲"什么不许做"。**
> 本手册只回答"**具体怎么敲**"：文件、代码、命令、验收、回退、坑。
> 版本 v1 · 2026-12-06 · 面向执行者（AI 助手 / 未来会话 / 作者本人）

---

## 0. 怎么用这份手册

| 章节 | 什么时候看 |
|---|---|
| §1 作战地图 | 接手时先看一遍，知道自己在第几轮 |
| §2 构建闭环 SOP | **每轮开工前必读**，这是唯一能把代码变成图的流程 |
| §3 T-0 基础设施 | 第一次执行前做完，之后不用再看 |
| §4–§6 T0–T14 | 干活时逐步照做 |
| §7 验收 checklist | 每轮结束逐条打勾 |
| §8 故障速查 | 出错时查 |
| 附录 A/B/C | 随时查命令、文件、数值 |

**三条铁律**

1. **没有本地 Xcode**。任何改动都要靠 Codemagic 出图，一轮 ≤ 4 次构建。改之前先写清"这次要看什么"。
2. **一次构建验一组**。不允许为了一个阴影跑一次 CI。
3. **每个改动都要能追到 `Optics` 或 `Room` 的某个量**。禁止"看着调"。

---

## 1. 作战地图

```
现状 25/50 ──轮1 观感换血──▶ 33/50 ──轮2 技术层──▶ 40/50 ──轮3 打磨──▶ 42+/50
   图标/英文/触感/光照/材质/排版      投影/散焦/帧率/生理层/声音      巡演/dolly/书面回答/打包
   12-08 → 12-20（4 次构建）          12-21 → 01-10（7 次构建）        01-11 → 01-31（3 次构建）
                                                                      02-01 冻结 → 02-08 提交
```

| 轮 | 任务 | 一句话目标 | 构建 |
|---|---|---|---|
| 0 | T-0 | 让"改完自动出图"成立（CI 触发器 + 巡演截图） | 1 |
| 1 | T0–T5 | 从"说明图"变成"有光的房间" | 4 |
| 2 | T6–T10 | 把物理变成看得见的证据（真透视 + 真散焦 + 身体感 + 声音） | 7 |
| 3 | T11–T14 | 节奏、终局、书面回答、打包 | 3 |

---

## 2. 构建闭环 SOP（每轮固定六步）

### 2.1 改码

在 `ThirdRow.swift/` 下改。**不要**改 `docs/`、`refs/`、`dist/`。

### 2.2 提交前自检（本地，全部可跑）

```bash
cd /c/Users/kang/WorkBuddy/2026-10-20-22-15-51

# ① 中文残留：必须为 0（L10n.swift 除外）
grep -rn "[一-龥]" ThirdRow.swiftpm --include=*.swift | grep -v "L10n.swift" | head

# ② 占位/调试残留
grep -rn "TODO\|FIXME\|print(" ThirdRow.swiftpm --include=*.swift | head

# ③ 联网与登录（取消资格项）
grep -rn "URLSession\|URLRequest\|ASAuthorization\|AuthenticationServices" ThirdRow.swiftpm --include=*.swift

# ④ 包结构
ls ThirdRow.swiftpm/Package.swift ThirdRow.swiftpm/ThirdRowApp.swift

# ⑤ 图标资源（轮 1 之后）
ls ThirdRow.swiftpm/Assets.xcassets/AppIcon.appiconset/ 2>/dev/null

# ⑥ 体积
du -sh ThirdRow.swiftpm
```

任何一条不干净就**不要提交**。

### 2.3 提交（只 add 相关文件）

```bash
git status --short            # 先看，确认没有 _*.png / *.crdownload / screen.png
git add ThirdRow.swiftpm/Views/ClassroomScene.swift ThirdRow.swiftpm/Utilities/AppTheme.swift
git commit -m "feat: one light source, contact shadows, and a window that lights the wall"
git push origin main
```

提交信息沿用现有风格（小写、说清"改了什么 + 为什么"），因为 `AI_USAGE.md` 会引用它。
**禁止 `git add -A`**（历史上误提交过 69 张临时截图）。

### 2.4 触发构建

- 若仓库已配置 push 触发：推送即构建，直接跳到 2.5。
- 否则用 T-0 做好的 `tools/cm_run.py`：

```bash
python tools/cm_run.py build      # 触发 + 轮询 + 下载，一条龙
```

### 2.5 取件与看图

产物：`shot-*.png`（各 beat 截图）+ `ThirdRow-unsigned.ipa`。
下载后解压到 `docs/screens/round<N>/`，**立刻看图**，不要只看日志。

```bash
mkdir -p docs/screens/round1 && cd docs/screens/round1 && unzip -o ~/Downloads/artifacts.zip
```

看图顺序：先看 hero 帧（stage1 / stage3），再看过渡帧（squint / fog），最后看文字屏（ask / recap）。

### 2.6 记录（不可省）

```bash
# ① 工作日志
cat >> .workbuddy/memory/$(date +%F).md << 'EOF'
## 轮1 第2次构建
- 改动：...
- 结果：...
- 下一步：...
EOF

# ② AI 披露（评审材料，必须同步）
#    在 ThirdRow.swiftpm/AI_USAGE.md 的 Log 表追加一行：
#    | 2026-12-09 | Lighting | ... | ... |
```

---

## 3. T-0 基础设施：让 CI 一条命令跑完

**为什么先做这个**：现在每次构建都要人工开浏览器点 Codemagic（而且本机 Chrome 每 4 秒抢一次前台，
之前的点击方案已经废掉）。T-0 做完，后面 14 个任务全部省掉这部分成本。

### 3.1 拿 Codemagic API token（需要用户做一次）

Codemagic → Settings → Integrations → **API token** → 生成。
拿到后**不要写进文件**，用账号库存：

```bash
printf 'TOKEN_HERE' | /c/Users/kang/.workbuddy/scripts/account.cmd add \
  --platform codemagic --account moonlitkang@gmail.com --password-stdin \
  --url https://codemagic.io/apps --note "SSC2027 CI 触发用 API token"
```

### 3.2 写 `tools/cm_run.py`

```python
"""Trigger a Codemagic build, wait, download artifacts. Token comes from the vault."""
import json, os, sys, time, zipfile, io, subprocess, urllib.request

API = "https://api.codemagic.io"
APP_NAME = "ssc-2027"          # 首次运行会列出全部 app，确认后改这里
WORKFLOW = "build"

def token():
    out = subprocess.run(
        [r"C:\Users\kang\.workbuddy\scripts\account.cmd", "get",
         "--platform", "codemagic", "--account", "moonlitkang@gmail.com", "--json"],
        capture_output=True, text=True, timeout=30)
    return json.loads(out.stdout)["password"]

def call(method, path, body=None):
    req = urllib.request.Request(
        API + path, method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"x-auth-token": token(), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)

def app_id():
    apps = call("GET", "/apps")["applications"]
    for a in apps:
        print("app:", a["_id"], a["appName"])
    return next(a["_id"] for a in apps if APP_NAME.lower() in a["appName"].lower())

def build():
    aid = app_id()
    r = call("POST", "/builds", {"appId": aid, "workflowId": WORKFLOW, "branch": "main"})
    bid = r["buildId"]
    print("build", bid)
    while True:
        b = call("GET", f"/builds/{bid}")["build"]
        print(b["status"], end="\r")
        if b["status"] in ("finished", "failed", "canceled", "timed_out"):
            break
        time.sleep(20)
    return b

def download(b, outdir):
    os.makedirs(outdir, exist_ok=True)
    for a in b.get("artifacts", []):
        print("artifact:", a["name"], a.get("size"))
        data = urllib.request.urlopen(a["url"], timeout=300).read()
        if a["name"].endswith(".zip"):
            zipfile.ZipFile(io.BytesIO(data)).extractall(outdir)
        else:
            open(os.path.join(outdir, a["name"]), "wb").write(data)
    print("saved to", outdir)

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "build"
    if cmd == "apps":
        app_id()
    elif cmd == "build":
        b = build()
        download(b, sys.argv[2] if len(sys.argv) > 2 else "docs/screens/latest")
```

### 3.3 验收

```bash
python tools/cm_run.py apps          # 能列出 app id
python tools/cm_run.py build docs/screens/round0   # 触发→等待→下载
ls docs/screens/round0               # 有 shot-*.png
```

**坑**：Codemagic v3 API 的 `artifacts` 字段名可能与文档不同（`url` / `path`）。
首次跑不通就 `python -c "import json;print(json.dumps(b,indent=1)[:2000])"` 把 build 对象打出来看真实字段，再改 `download()`。

### 3.4 顺手修掉截图里的系统横幅

巡演截图要在干净模拟器里拍：CI 里加一步

```bash
xcrun simctl spawn booted defaults write com.apple.Accessibility ReduceMotionEnabled -int 1 || true
xcrun simctl spawn booted notifyutil -p com.apple.springboard.notificationcenter 2>/dev/null || true
```

更稳的做法是**在截图前先 `simctl shutdown` 再 `boot` 一次**，并把等待时间从 5 s 拉到 7 s。

---

## 4. 轮 1：观感换血（T0–T5）

> 本轮**不改任何机制**，只改"看起来"。四次构建：① T-0 验证 ② T0+T1 ③ T2+T5 ④ T3+T4。

### T0 · 真 App 图标

**目标**：把 `.placeholder(icon: .butterfly)` 换成"模糊黑板 + 一行清晰粉笔字"的同框图。

**步骤 1**：生成图标（本机 Python + PIL）

```bash
mkdir -p ThirdRow.swiftpm/Assets.xcassets/AppIcon.appiconset
cat > tools/make_icon.py << 'PY'
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = 1024
img = Image.new("RGB", (S, S), (0xF7, 0xF5, 0xF1))

# 上半：被散焦吃掉的黑板
bw, bh = 832, 400
board = Image.new("RGB", (bw, bh), (0x1E, 0x2B, 0x28))
d = ImageDraw.Draw(board)
f1 = ImageFont.truetype("C:/Windows/Fonts/georgia.ttf", 92)
d.text((64, 130), "SOLVE FOR X", fill=(0xED, 0xED, 0xE6), font=f1)
board = board.filter(ImageFilter.GaussianBlur(13))
img.paste(board, (96, 150))

# 下半：同一句话，清晰，被裁掉一半
d2 = ImageDraw.Draw(img)
f2 = ImageFont.truetype("C:/Windows/Fonts/georgia.ttf", 132)
d2.text((250, 700), "SOLVE FOR", fill=(0x1F, 0x1F, 0x21), font=f2)

img.save("ThirdRow.swiftpm/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
print("icon written")
PY
python tools/make_icon.py
```

**步骤 2**：写 `Contents.json`

```json
{
  "images": [
    { "filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024" }
  ],
  "info": { "author": "xcode", "version": 1 }
}
```

**步骤 3**：改 `Package.swift`

```swift
appIcon: .asset(name: "AppIcon"),     // 原：.placeholder(icon: .butterfly)
```

并在 target 上加资源：

```swift
.executableTarget(
    name: "AppModule",
    path: ".",
    resources: [.process("Assets.xcassets")]
)
```

**验收**：模拟器主屏图标是"上糊下清"的图；`plutil -p` 出的 `CFBundleIcons` 指向 `AppIcon`。
**回退**：若 `.asset(name:)` 在 app playground 不被接受，改成 `.image(Image("AppIcon"))`；
若资源不进包，把 `Assets.xcassets` 改名成 `Assets` 并 `resources: [.process("Assets")]`。
**坑**：iOS 图标**不能有 alpha 通道**，必须存成 RGB（上面脚本已是 RGB）。

---

### T1 · 英文单语构建（隐藏语言开关）

**目标**：评委全程看不到任何中文字符，但中文代码保留（开发/自用仍可切）。

**步骤 1**：`L10n.swift` 的 `init` 加"默认英文"：

```swift
private static let devFlag = "-devLanguages"

init() {
    let stored = UserDefaults.standard.string(forKey: L10n.key)
    if ProcessInfo.processInfo.arguments.contains(L10n.devFlag) {
        language = Language(rawValue: stored ?? "") ?? .en
    } else {
        language = .en          // 提交版：永远是英文，不读历史偏好
    }
}
```

**步骤 2**：`RootView.swift` 约 198–206 行，语言开关加条件：

```swift
private var showsLanguageSwitch: Bool {
    ProcessInfo.processInfo.arguments.contains("-devLanguages")
}
```

```swift
if showsLanguageSwitch {
    Button { l10n.toggle() } label: { Text(l10n.toggleLabel) }
}
```

**步骤 3**：`toggle()` 里同样只在 dev 时写 `UserDefaults`。

**验收**

```bash
grep -rn "[一-龥]" ThirdRow.swiftpm --include=*.swift | grep -v L10n.swift   # 0 行
python tools/cm_run.py build docs/screens/round1 && 看 intro/stage1 截图右上角   # 无「中文」按钮
```

**注意**：CI 截图脚本**不要**传 `-devLanguages`，否则截到开关。

---

### T2 · 触感 + 无障碍（现在无障碍是 0 分）

**目标**：VoiceOver 能通关；长按有身体反馈。

**步骤 1**：`StageView.swift` 顶部加 `import UIKit`，加发生器：

```swift
private let softImpact = UIImpactFeedbackGenerator(style: .soft)
private let lightImpact = UIImpactFeedbackGenerator(style: .light)
@State private var lastPulse = Date()
```

**步骤 2**：手势里触发

```swift
.onChanged { _ in
    if !eye.isHolding {
        softImpact.impactOccurred(intensity: 0.7)
        lastPulse = Date()
        SoundPlayer.shared.breathe(inhaling: true)
    }
    eye.beginSquint()
    // 每 1.2 s 一次轻震，模拟眼周肌肉的持续用力
    if Date().timeIntervalSince(lastPulse) > 1.2 {
        lightImpact.impactOccurred(intensity: 0.4)
        lastPulse = Date()
    }
}
```

**步骤 3**：无障碍标签（英文，全量）

| 元素 | label | hint |
|---|---|---|
| `ClassroomScene` 整体 | `"A classroom seen from row \(act.row). The board is too blurred to read."` | `"Press and hold to squint."` |
| `StrainBar` | `"Eye strain"`, value `"\(Int(eye.strain * 100)) percent"` | — |
| 排号 | `"Row \(act.row) of 7"` | — |
| 静音按钮 | `"Sound off"` / `"Sound on"` | — |
| 前进按钮 | `act.advance` | `"Moves to the next part."` |
| `PencilCanvas` | `"A page to copy the answer onto"` | `"Draw with one finger."` |

```swift
ClassroomScene(act: act, defocus: eye.defocus)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("A classroom seen from row \(act.row). The board is too blurred to read.")
    .accessibilityHint("Press and hold to squint.")
```

**步骤 4**：长按的替代操作（VoiceOver 用户不能"按住"）

```swift
.accessibilityAction(named: Text("Squint")) { eye.beginSquint() }
.accessibilityAction(named: Text("Stop squinting")) { eye.endSquint() }
```

**步骤 5**：加"切换式眯眼"开关（设置区，先做最小版）：`@AppStorage("squint.toggleMode")`，开启后单击切换而不是按住。

**验收**：开着 VoiceOver 能从 intro 走到 recap；关闭声音也能感知在用力。
**坑**：`accessibilityElement(children: .ignore)` 会把场景里所有子元素合并，**必须**自己给全 label，否则 VoiceOver 读空。

---

### T5 · 排版系统（新建 `Utilities/TypeScale.swift`）

**目标**：全屏文案收敛到 5 级字阶；sans / serif 两轨不混。

```swift
import SwiftUI

/// Two tracks, five sizes. Screens are set in the sans track; anything chalked
/// on the board is set in the serif track. They never mix, because that split
/// is the whole visual argument: paper is sharp and printed, the room is soft.
enum TypeScale {
    static func display(_ size: CGFloat = 34) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }
    static func title(_ size: CGFloat = 22) -> Font {
        .system(size: size, weight: .medium, design: .serif)
    }
    static func body(_ size: CGFloat = 17) -> Font { .system(size: size) }
    static func ui(_ size: CGFloat = 15) -> Font { .system(size: size) }
    static func meta(_ size: CGFloat = 12) -> Font {
        .system(size: size, design: .monospaced)
    }

    enum Tracking {
        static let display: CGFloat = -0.4
        static let body: CGFloat = 0
        static let ui: CGFloat = -0.1
        static let meta: CGFloat = 0.3
        static let chalk: CGFloat = 0.06   // em
    }
}
```

**替换清单**（逐个文件改）

| 文件 | 现状 | 改成 |
|---|---|---|
| `StageView.swift:35` caption | `.system(size: 17, weight: .medium)` | `TypeScale.body()` |
| `StageView.swift:67` "Eye strain" | `.system(size: 12)` | `TypeScale.meta()` |
| `StageView.swift:91` hint | `.system(size: 13)` | `TypeScale.ui(13)` |
| `StageView.swift:108` 按钮 | `.system(size: 16, weight: .semibold)` | `TypeScale.ui(16)` + `.fontWeight(.semibold)` |
| `IntroView` / `AskView` / `InterludeView` / `RecapView` 主句 | 各自写死 | `TypeScale.display()` / `title()` |
| `RecapView` 大数字 | `.system(size: 68, weight: .semibold, design: .monospaced)` | 保留（数字是特例），但加 `TypeScale.meta` 的 tracking |
| `ChalkText` | `.system(size:weight:design:.serif)` | 加 `.tracking(size * TypeScale.Tracking.chalk)` |

**验收**：全工程 `grep -n "system(size:"` 只剩 3 处以内（ChalkText、Recap 数字、StrainBar）。
**坑**：`Text.tracking` 在 iOS 16 可用，但**不要**对黑板字用 `.kerning` + `.tracking` 叠加。

---

### T3 · 光照层（单光源，三层）

**目标**：画面从"平涂"变成"有方向的光"。

**步骤 1**：`AppTheme.swift` 加阴影色与光参

```swift
static let shadow = Color(red: 0.227, green: 0.208, blue: 0.180)   // #3A352E
enum Light {
    static let sideFromLeading: Double = 0.06      // 窗侧提亮
    static let sideToTrailing: Double = 0.05       // 背光侧压暗
    static let contactOpacity: Double = 0.16       // 落地物接触阴影
    static let wallShadowOpacity: Double = 0.10    // 贴墙物投影
    static let windowPatchOpacity: Double = 0.08   // 窗光斑
}
```

**步骤 2**：新建 `Views/ContactShadow.swift`

```swift
import SwiftUI

/// The dark patch where a thing meets the floor. Without it every object in
/// the room reads as a sticker: the eye decides "floating" long before it
/// decides "no shadow".
struct ContactShadow: View {
    var width: CGFloat
    var height: CGFloat = 8
    var opacity: Double = AppTheme.Light.contactOpacity

    var body: some View {
        Ellipse()
            .fill(AppTheme.shadow.opacity(opacity))
            .frame(width: width, height: height)
            .blur(radius: height * 0.6)
    }
}
```

**步骤 3**：三处叠加

```swift
// ① 侧光：叠在 room() 的墙面上
LinearGradient(
    colors: [.white.opacity(AppTheme.Light.sideFromLeading),
             .clear,
             .black.opacity(AppTheme.Light.sideToTrailing)],
    startPoint: .leading, endPoint: .trailing
)
.frame(width: w, height: h * 0.585)
.blendMode(.multiply)   // 压暗侧用普通叠加即可，multiply 仅用于暗部

// ② 窗光斑：窗户右下方一块被照亮的墙
Ellipse()
    .fill(.white.opacity(AppTheme.Light.windowPatchOpacity))
    .frame(width: ww * 1.8, height: wh * 1.2)
    .blur(radius: 40)
    .position(x: w * 0.16, y: h * 0.34)

// ③ 接触阴影：每个落地物底部
ContactShadow(width: deskW * 0.9)
    .position(x: receded(w * 0.34, of: w), y: floorY + 2)
```

**落地物清单（6 个，每个都要有阴影）**：讲桌、前三排课桌（各一）、自己的桌、视力表（贴墙，改为 2–4 pt 偏移投影）、挂钟（贴墙）、黑板（贴墙，投影 3 pt）。

**步骤 4**：人头与桌面"接起来"——肩线下方一条 12 pt 宽软阴影：

```swift
ContactShadow(width: studentW * 0.9, height: 6, opacity: 0.14)
    .offset(y: -deskH * 0.1)
```

**验收**：把截图转灰度看，任何落地物都有一条**贴地**的暗带；窗户在墙上有可见亮斑；左右两侧亮度差可辨。
**坑**：贴墙物的阴影必须小（≤4 pt），大偏移会变成"浮在墙前"。

---

### T4 · 材质层

| 材质 | 做法 | 位置 |
|---|---|---|
| 黑板粉灰 | 3 个不规则椭圆，`chalk.opacity(0.03~0.05)`，`blur(12)` | `board()` 内 `ZStack` 底层 |
| 板面反光 | `LinearGradient([.white.opacity(0), .white.opacity(0.06), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)` | 同上，`clipShape` 内 |
| 木纹 | `ForEach(0..<n)` 每 22 pt 一条 1 px 线，`wood.opacity(0.06)` | 讲桌正面、自己的桌面 |
| 纸颗粒 | 一次性 `Canvas` 撒 300 个 1 pt 点，`ink.opacity(0.02)`，`allowsHitTesting(false)`，固定种子 | `RootView` 最外层 |
| 人头 | 三款发型 + 5% 色相扰动 | `StudentSilhouette` |

**纸颗粒的确定性实现**（不能用 `SystemRandomNumberGenerator`，否则每次重绘抖）：

```swift
struct PaperGrain: View {
    var body: some View {
        Canvas { ctx, size in
            var h: UInt64 = 0x9E37_79B9_7F4A_7C15
            func next() -> Double {
                h ^= h << 13; h ^= h >> 7; h ^= h << 17
                return Double(h % 10_000) / 10_000.0
            }
            for _ in 0..<300 {
                let p = CGPoint(x: next() * size.width, y: next() * size.height)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: 1, height: 1)),
                         with: .color(AppTheme.ink.opacity(0.02)))
            }
        }
        .allowsHitTesting(false)
    }
}
```

**三款发型**（在 `StudentSilhouette` 里按 index 选）：

| 款 | 做法 |
|---|---|
| 短发 | 现状椭圆 |
| 扎马尾 | 头后加一个 `width * 0.16` 的小圆，位置偏右上 |
| 圆寸 | 头椭圆缩到 `0.40 × 0.46`，肩略宽 |

外加：`hue` 扰动 ±3%，用 `.foregroundColor(AppTheme.head.opacity(0.9 + 0.1 * hash))` 实现，**不要**引入新颜色。

**验收**：6 个头里有 3 种形状；黑板上有 3 处粉灰；纸面放大 200% 可见颗粒。
**坑**：颗粒层别用 `Canvas` + `.drawingGroup()`，会吃掉整帧预算。

---

## 5. 轮 2：技术层（T6–T10）

> 本轮是"技术完成度"的主战场，风险最高。**每项都保留回退开关**，用启动参数切换。

### T6 · 米制投影系统（最高优先级）

**步骤 1**：新建 `Core/Models/Room.swift`

```swift
import CoreGraphics
import simd

/// The room in metres, and one pinhole camera that looks at it.
///
/// Everything the scene draws used to be a fraction of the canvas, which meant
/// nothing could occlude anything and the seat could only shrink the board.
/// A real projection gives occlusion for free, gives every object a true
/// distance for `Optics` to blur by, and makes the one thing this piece is
/// about — moving away from the board — a movement of the camera rather than a
/// scale factor.
struct Camera {
    /// Seat height of a seated teenager, metres. The horizon is this line.
    var eye = SIMD3<Double>(0, 1.15, 0)
    /// 40° across, the same framing the old layout was drawn for.
    var hFOV = 0.70
    var width: Double
    var height: Double

    var f: Double { width / (2 * tan(hFOV / 2)) }

    func project(_ p: SIMD3<Double>) -> CGPoint {
        let v = p - eye
        let z = max(v.z, 0.05)
        return CGPoint(x: width / 2 + f * v.x / z,
                       y: height / 2 - f * v.y / z)
    }

    /// Points per metre at a given depth — used for every font size and line width.
    func scale(at z: Double) -> Double { f / max(z, 0.05) }

    /// Depth of a world point, i.e. what `Optics` needs.
    func depth(of p: SIMD3<Double>) -> Double { max((p - eye).z, 0.15) }
}

enum Room {
    /// The board never moves; the camera does.
    static let boardCentre = SIMD3<Double>(0, 1.55, 6.5)
    static let boardSize = SIMD2<Double>(4.2, 1.2)
    static let clockCentre = SIMD3<Double>(0, 2.35, 6.5)
    static let chartCentre = SIMD3<Double>(2.25, 1.65, 6.2)
    static let teacherDesk = SIMD3<Double>(0.9, 0.72, 4.5)
    static let window = SIMD3<Double>(-2.4, 1.75, 4.0)
    static let deskHeight = 0.72
    static let headHeight = 1.28

    /// Rows of heads in front of you, measured from the seat.
    static let rowOffsets: [Double] = [1.2, 1.8, 2.4]
    static let ownDeskOffset = 0.45

    static func camera(for act: Act, width: Double, height: Double) -> Camera {
        var c = Camera(width: width, height: height)
        c.eye.z = boardCentre.z - act.boardDistance
        return c
    }
}
```

**步骤 2**：分五步改 `ClassroomScene`（每步都能编译）

| 步 | 改什么 | 验收 |
|---|---|---|
| 1 | 加 `let cam = Room.camera(for: act, width: w, height: h)`，**先不改任何绘制** | 编译通过 |
| 2 | 黑板：中心与尺寸改由 `cam.project(Room.boardCentre)` + `cam.scale(at: z) * size` 得出 | 黑板位置/尺寸与旧版相差 ≤ 2 pt |
| 3 | 挂钟、视力表、课表、讲桌同法 | 同上 |
| 4 | 三排头与课桌：`z = cam.eye.z + Room.rowOffsets[slot]`，**按 z 从远到近排序后绘制** | 远处的头被近处的头挡住 |
| 5 | 删掉 `perspective` / `receded()`，全工程不再有"画面百分比"定位 | `grep -n "receded\|perspective"` 为 0 |

**步骤 3**：模糊距离改为真实深度

```swift
private func radius(for p: SIMD3<Double>) -> CGFloat {
    defocus.radius(at: cam.depth(of: p), width: CGFloat(w))
}
```

**步骤 4**：加回退开关

```swift
private var usesClassicLayout: Bool {
    ProcessInfo.processInfo.arguments.contains("-classicScene")
}
```

**验收数值（必须逐个核对）**

| 量 | 期望 |
|---|---|
| 黑板缩放 九月 / 十月 / 十二月 | 1.000 / 0.700 / 0.538 |
| 十二月黑板模糊半径（静止，5.0 mm 瞳孔） | 7.10 pt |
| 十二月黑板模糊半径（眯眼，2.4 mm 瞳孔） | 3.41 pt |
| 十月黑板模糊半径（静止） | 3.56 pt |
| 九月黑板模糊半径（静止） | 0.59 pt |
| 上限 | `width × 0.019` = 14.55 pt @766 |

计算式：`radius = (pupilMM/1000 × max(0, S − 1/d)) × (width / 0.70) / 2`

**迁移副作用**：视力表/讲桌/头部的模糊会随座位变化（更诚实）。**必须重新确认第三幕里黑板仍是最糊的东西**；
若视力表糊过黑板，把它的 `z` 从 6.2 调到 6.4（更靠近黑板），**不要**改模糊公式。

---

### T7 · 真圆盘散焦（`CIDiscBlur`）

**步骤 1**：新建 `Views/DiscBlur.swift`

```swift
import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

final class DiscBlurRenderer {
    static let shared = DiscBlurRenderer()
    private let context = CIContext(options: [.useSoftwareRenderer: false])

    /// True defocus is a uniform disc, not a bell curve: a point becomes a
    /// circle of confusion, so a bright edge keeps a hard rim and bleeds into
    /// the dark around it. `CIDiscBlur` is exactly that kernel.
    func blurred(_ image: CGImage, radiusPX: Double) -> CGImage? {
        let src = CIImage(cgImage: image)
        let filter = CIFilter.discBlur()
        filter.inputImage = src
        filter.radius = Float(radiusPX)
        guard let out = filter.outputImage?.cropped(to: src.extent) else { return nil }
        return context.createCGImage(out, from: src.extent)
    }
}

/// One depth group, flattened once per act and blurred per frame.
struct DiscBlurLayer: View {
    let source: CGImage
    let radius: CGFloat            // points, from Optics
    let downscale: CGFloat = 0.5   // blur is low frequency; half res is lossless
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let img = DiscBlurRenderer.shared.blurred(
            source, radiusPX: Double(radius * displayScale * downscale)) {
            Image(decorative: img, scale: displayScale * downscale)
                .resizable()
                .interpolation(.high)
        } else {
            Image(decorative: source, scale: displayScale).resizable()
        }
    }
}
```

**步骤 2**：把场景拆成四个深度组，每组在 `act` 变化时用 `ImageRenderer` 展平一次

```swift
@State private var groups: [CGImage?] = [.none, .none, .none]

private func flatten(geo: GeometryProxy) {
    let scale = geo.scale   // 用 UIScreen.main.scale 兜底
    func snap<V: View>(_ v: V) -> CGImage? {
        let r = ImageRenderer(content: v)
        r.scale = scale
        return r.cgImage
    }
    groups[0] = snap(farGroup(w: w, h: h))   // 墙 + 黑板 + 钟 + 视力表 + 课表
    groups[1] = snap(midGroup(w: w, h: h))   // 讲桌
    groups[2] = snap(nearGroup(w: w, h: h))  // 三排头 + 课桌
}
.task(id: act.id) { flatten(geo: geo) }      // 只在换幕时重建
```

**步骤 3**：每帧只改半径

```swift
DiscBlurLayer(source: groups[0]!, radius: radius(for: Room.boardCentre))
DiscBlurLayer(source: groups[1]!, radius: radius(for: Room.teacherDesk))
DiscBlurLayer(source: groups[2]!, radius: radius(for: headPoint(slot)))
// 自己的桌：几乎不糊，直接画
```

**步骤 4**：性能兜底（若帧时长 > 16.6 ms）

```swift
// 12 级模糊阶梯：act 载入时预生成，运行时取相邻两级交叉淡入
let steps = 12
let ladder = (0...steps).map { i in
    DiscBlurRenderer.shared.blurred(source, radiusPX: Double(maxRadius) * Double(i) / Double(steps))
}
// 运行时
let t = radius / maxRadius * Double(steps)
let lo = Int(t.rounded(.down)), hi = min(lo + 1, steps), frac = t - Double(lo)
ZStack { Image(decorative: ladder[lo]...); Image(decorative: ladder[hi]...).opacity(frac) }
```

内存估算：12 张 × 1× 逻辑分辨率（766×430×4 B ≈ 1.3 MB）≈ 16 MB，可接受。

**验收**：放大黑板截图，粉笔字边缘应出现**均匀圆盘**的光斑轮廓（不是中心亮、边缘淡的钟形）；
黑板与墙的交界处，黑色应向墙面"渗"出约一个弥散圆的距离。
**坑**：`CIDiscBlur` 会把图像边缘向内收缩（默认 clamp），必须 `cropped(to: src.extent)`，否则每帧尺寸漂移。

---

### T8 · 帧调度：30 Hz Timer → `CADisplayLink`

**步骤 1**：`EyeState.swift` 换掉 `Timer`

```swift
private final class Ticker {
    private var link: CADisplayLink?
    private var last = CACurrentMediaTime()
    var onTick: ((Double) -> Void)?

    func start() {
        let t = Target(self)
        link = CADisplayLink(target: t, selector: #selector(Target.step))
        link?.add(to: .main, forMode: .common)
    }
    func stop() { link?.invalidate(); link = nil }

    private final class Target {
        weak var owner: Ticker?
        init(_ o: Ticker) { owner = o }
        @objc func step() {
            guard let o = owner else { return }
            let now = CACurrentMediaTime()
            o.onTick?(min(now - o.last, 0.05))   // 真实 dt，且夹住长帧
            o.last = now
        }
    }
}
```

**步骤 2**：`tick(_ dt:)` 的内部逻辑**一行都不用改**（`dt` 变成参数而不是常量 1/30）。
`tickCount % 6 == 0` 的音频节流改成按时间：`if now - lastAudio > 0.2 { onStrainChange?(strain) }`。

**步骤 3**：窄通道——把模糊半径从"整棵树重算"里拆出来

```swift
final class BlurChannel: ObservableObject {
    @Published var radii: [CGFloat] = [0, 0, 0]   // far / mid / near
}
// EyeState 每 tick 写 radii；ClassroomScene 只 @ObservedObject var blur: BlurChannel
```

**验收**：`-startAt stage3 -hold` 跑 30 s，帧率 ≥ 55 fps（真机测；模拟器不作为依据）；
`strain` 变化时界面除模糊外无重排。
**坑**：`CADisplayLink` 在后台/锁屏会停，`tick` 里 `dt` 必须夹上限（上面已夹 0.05），否则回到前台会一次跳几秒。

---

### T9 · 生理信号层（新建 `Views/EyelidOverlay.swift`）

```swift
import SwiftUI

/// What squinting does to the picture beyond the blur: the lids close in, the
/// edges darken, colour splits at the rim, the focus starts to hunt, and the
/// tear film gives you one clear second every so often. Blur alone reads as
/// "the screen is out of focus"; these five read as "your face is working".
struct EyelidOverlay: View {
    let squint: Double       // 0...1, from EyeState
    let sustain: Double      // 1 = relief intact, <0.7 = focus hunting
    let strain: Double       // 0...1
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let lid = h * 0.06 * squint
            let soft: CGFloat = reduceTransparency ? 0 : 30

            ZStack {
                // ① 眼睑：上下两条软边黑带
                VStack(spacing: 0) {
                    Rectangle().fill(.black).frame(height: lid)
                        .blur(radius: soft)
                    Spacer()
                    Rectangle().fill(.black).frame(height: lid)
                        .blur(radius: soft)
                }

                // ② 暗角
                RadialGradient(
                    colors: [.clear, .black.opacity(0.10 + 0.12 * squint)],
                    center: .center, startRadius: min(w, h) * 0.35,
                    endRadius: max(w, h) * 0.75
                )

                // ③ 色散：眯到一定程度，边缘出现色边
                if squint > 0.6 {
                    Color.red.opacity(0.03 * (squint - 0.6) / 0.4)
                        .blendMode(.screen)
                        .offset(x: 0.5)
                    Color.cyan.opacity(0.03 * (squint - 0.6) / 0.4)
                        .blendMode(.screen)
                        .offset(x: -0.5)
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}
```

**聚焦漂移与泪膜**放在 `EyeState`（因为它们改的是屈光度，不是画面）：

```swift
// EyeState.tick 内，holding 分支：
if sustain < 0.7 {
    // 焦点在两个位置之间来回找，周期 1.7 s，幅度 ±0.15 D
    let phase = actSquintedSeconds * 2 * .pi / 1.7
    hunt = 0.15 * sin(phase) * (1 - sustain)
}
// 泪膜：每 6–9 s 一次 0.35 s 的清晰瞬间（radius ×0.88）
if tearTimer <= 0 { tearBoost = 1; tearTimer = .random(in: 6...9) }
tearBoost = max(0, tearBoost - dt / 0.35)
```

`Defocus` 组合处：`sphericalError + strain * 0.35 + hunt - 0.12 * tearBoost`。

**接线**：在 `StageView` 里把 overlay 叠在 `ClassroomScene` 之上（`ZStack`），传 `eye.squint / eye.sustain / eye.strain`。
`CopyView` **不要**加眼睑（那时已经放弃眯眼了）。

**验收**：眯眼时四层同时出现；松手后 0.3 s 内眼睑回位；截 `-squintFor 4` 与 `-squintFor 13` 两帧对比，后者的聚焦漂移肉眼可见。

---

### T10 · 声音三层 + 空间化

**步骤 1**：`SoundPlayer` 换成 `AVAudioEngine`

```swift
final class SoundEngine {
    static let shared = SoundEngine()
    private let engine = AVAudioEngine()
    private let env = AVAudioEnvironmentNode()
    private let ambient = AVAudioPlayerNode()
    private let voice = AVAudioPlayerNode()

    func start() {
        engine.attach(env); engine.attach(ambient); engine.attach(voice)
        engine.connect(ambient, to: env, format: nil)
        engine.connect(voice, to: env, format: nil)
        engine.connect(env, to: engine.mainMixerNode, format: nil)
        // 粉笔声源放在黑板的位置（相机前方 6.5 m）
        env.listenerPosition = AVAudio3DPoint(x: 0, y: 1.15, z: 0)
        env.renderingAlgorithm = .HRTF
        try? engine.start()
    }

    func place(_ player: AVAudioPlayerNode, at p: AVAudio3DPoint) {
        player.position = p
    }
}
```

**步骤 2**：三层 buffer

| 层 | 生成 | 音量 | 位置 |
|---|---|---|---|
| 环境 | 40 Hz 正弦 + 极低粉噪（1 s loop，`SoundSynth` 已有生成器） | -32 dB | 全向 |
| 动作 | 呼吸（已有）、椅子吱声（换幕一次）、粉笔（`CopyView` 内每笔） | -18 dB | 粉笔在 `(0, 1.55, 6.5)` |
| 生理 | 眼压 tone，随 `strain` 升调（复用 `stopStrain` 机制） | -22 dB | 头内（不定位） |

**验收**：戴耳机能听出粉笔声"在前面"；环境底噪可闻但不抢戏；静音按钮关掉全部三层。
**坑**：`AVAudioEnvironmentNode` 必须先 `attach` 再 `connect`，顺序反了会静默失败。

---

## 6. 轮 3：打磨与交付（T11–T14）

### T11 · 自动巡演（一次构建看全流程）

**步骤 1**：`RootView.init` 加 `-tour`

```swift
if args.contains("-tour") { tourMode = true }
```

`body` 里用一个 `TimelineView` 或定时器按序切换 `phase`：

```
stage1(2.0s) → stage2(2.0s) → stage3(2.0s) → stage3squint(2.0s) → stage3fog(2.0s)
→ ask(1.5s) → copy(2.0s) → interlude(1.5s) → reveal(2.0s) → recap(2.0s)
```

每切一次把当前 beat 名写进 `UserDefaults("tour.beat")`，并把整个视图截图存到 `Documents/tour/`。

**步骤 2**：`codemagic.yaml` 的截图段替换成

```bash
xcrun simctl terminate booted "$BID" || true
xcrun simctl launch booted "$BID" -tour || true
sleep 26
xcrun simctl io booted screenshot shot-tour-end.png || true
CONTAINER=$(xcrun simctl get_app_container booted "$BID" data)
cp -R "$CONTAINER/Documents/tour" ./tour || true
ls -la tour || true
```

并在 `artifacts:` 里加 `tour/*.png`。

**步骤 3**：拼 contact sheet（本地 Python）

```bash
python - << 'PY'
from PIL import Image
import glob
fs = sorted(glob.glob("docs/screens/round3/tour/*.png"))
ims = [Image.open(f).resize((300, 650)) for f in fs]
cols = 5
rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cols * 300, rows * 650), (247, 245, 241))
for i, im in enumerate(ims):
    sheet.paste(im, ((i % cols) * 300, (i // cols) * 650))
sheet.save("docs/screens/round3/contact.png")
print("contact sheet:", len(ims), "frames")
PY
```

**验收**：一次构建产出 10 帧 + contact sheet；用它判断节奏（哪一屏停留过短/过长）。

---

### T12 · （可选但强烈建议）"走到前排"一拍

**为什么值得做**：这是全片最有杀伤力的一拍，而且**物理上是诚实的**。

真实数值（2.75 D，瞳孔 5.0 mm，画面宽 766）：

| 位置 | 物距 | 离焦 | 模糊半径 | 字高 | 半径/字高 |
|---|---|---|---|---|---|
| 第 7 排（现状） | 6.5 m | 2.596 D | 7.10 pt | 21.5 pt | 0.330 |
| 第 3 排 | 3.5 m | 2.464 D | 6.74 pt | 40.0 pt | 0.169 |
| 站到讲台前 | 1.0 m | 1.750 D | 4.79 pt | 140 pt | 0.034（能看清） |

结论：**座位往前挪，模糊只小 5%，但字大一倍，所以"好了一半"——仍然看不清**。
这比现在代码注释里的"座位不是问题"更准确，也更有力：座位能救一半，救不了全部。
（注意：现有代码注释说"移动座位只改变 5%"，指的是绝对模糊半径；可读性看的是半径/字高比。这一点要在 `Act.swift` 注释里改掉，否则后人会被误导。）

**实现**：在第三幕 `requiredSquint` 到达后（例如第 10 s 那条 late line 之后），给一个按钮 "Try the front row"：

```swift
withAnimation(.easeInOut(duration: 2.2)) {
    camOffset = -3.0        // 相机前移 3 m：从 6.5 m 到 3.5 m
}
```

镜头前移时三排头会从画面里"穿过"（近处物体快速出画），这正是真实走路的体验——**只有在 T6 投影系统下才能做**。
前移后弹出一行：

> "The letters are twice as big. They are not sharper."
> （字大了一倍，可它们没有更清楚。）

再点一次回到座位。

**时长校验**：加这一拍会多约 6 秒。掐表后若总时长 > 3 min，砍掉第三幕的第三条 late line（"You stop trying."），保这一拍。

---

### T13 · 书面回答定稿

评审三项之一，**权重 1/3**，却最容易被拖到最后一刻。

| 题（以 apply 页实际为准） | 写什么 | 字数 |
|---|---|---|
| 技术难点 | 离焦模型 `S − 1/d` + 瞳孔孔径；为什么弃用"清晰度"魔法数；`CIDiscBlur` 换高斯 | ≤ 500 词 |
| 创意来源 | 七排教室、真实事件、15/50 戴镜、没人问过 | ≤ 500 词 |
| 想让人感受到什么 | "不是眼睛坏了，是房间建错了" | ≤ 300 词 |

**一致性检查（必须过）**：书面回答里提到的每个数字、每个机制，画面上必须真的存在。
例如若写了"圆盘散焦"，T7 必须已完成；若写了"走到前排"，T12 必须已完成。
`AI_USAGE.md` 的 Log 表也要与最终画面一致。

---

### T14 · 打包与提交

```bash
cd /c/Users/kang/WorkBuddy/2026-10-20-22-15-51

# ① 干净环境重拍 5 张（走 T-0 的巡演，别用 docs/screens 里的旧图）
python tools/cm_run.py build docs/screens/final

# ② 自检（§2.2 六条全过）

# ③ 打 zip（.swiftpm 整个目录）
cd ThirdRow.swiftpm && zip -qry ../dist/ThirdRow.swiftpm.zip . -x "*.DS_Store" "*/.git/*" "*/build/*" && cd ..
du -sh dist/ThirdRow.swiftpm.zip        # 必须 ≤ 500 MB（实际应 < 25 MB）

# ④ 确认是 Xcode 27 / Swift Playgrounds 4.7 构建
grep -n "xcode:" codemagic.yaml          # 确认 latest 解析为 27；必要时写死 27.0
```

**提交清单**

- [ ] zip ≤ 500 MB，`.swiftpm` 顶层结构正确
- [ ] 全英文（grep 中文 0 行）
- [ ] 离线、无登录、无分析/追踪代码
- [ ] `AI_USAGE.md` 与表单披露一致
- [ ] 在校证明（PDF/PNG/JPEG，含姓名、学校全名、有效日期）+ 校方联系人
- [ ] 5 张干净截图（无系统通知横幅）
- [ ] 3 分钟全程录屏，自看两遍

**建议 2027-02-10 前提交**，留 18 天应对意外（上传失败、格式被拒、账号问题）。

---

## 7. 每轮验收 checklist

### 轮 1 结束必须全绿

- [ ] 图标是"上糊下清"的图，不是蝴蝶
- [ ] 截图右上角没有「中文」按钮；grep 中文 0 行
- [ ] 6 个落地物都有贴地阴影；窗户在墙上有亮斑
- [ ] 黑板有 3 处粉灰 + 一道反光；6 个头有 3 种形状
- [ ] 字阶只有 5 级；屏幕 sans、黑板 serif 不混
- [ ] 眯眼时有触感；VoiceOver 能从 intro 走到 recap

### 轮 2 结束必须全绿

- [ ] 黑板比例 1.000 / 0.700 / 0.538
- [ ] 十二月静止模糊 7.10 pt，眯眼 3.41 pt
- [ ] 三排头**真的互相遮挡**，且挡住黑板下缘
- [ ] 粉笔字边缘是圆盘光斑，不是高斯钟形
- [ ] 真机 30 s ≥ 55 fps
- [ ] 眯眼时眼睑 / 暗角 / 色散 / 聚焦漂移同时出现
- [ ] 粉笔声在正前方

### 轮 3 结束必须全绿

- [ ] 一次构建产出 10 帧巡演 + contact sheet
- [ ] 全流程掐表 ≤ 3 分钟
- [ ] 书面回答三题定稿，且与画面一致
- [ ] 5 张干净截图；zip 打包完成；Xcode 27 验证

---

## 8. 故障速查

| 症状 | 最可能原因 | 处置 |
|---|---|---|
| CI 编译报 `cannot find 'X' in scope` | 新文件没进 target | `.swiftpm` 的 `path: "."` 会自动纳入根目录下的 swift 文件；确认文件确实在包根内而不是在包外 |
| 编译报 `CIFilter.discBlur` 不可用 | iOS 16 上应可用；若失败说明 `CIFilterBuiltins` 没 import | `import CoreImage.CIFilterBuiltins`；仍失败则退到 `CIFilter(name: "CIDiscBlur")` |
| 图标不显示 | `appIcon: .asset` 未被接受 / 资源未进包 | 换 `.image(Image("AppIcon"))`；`resources: [.process("Assets")]` |
| 模糊没变化 | `groups` 数组为 nil（`ImageRenderer` 没跑） | 检查 `.task(id: act.id)` 是否触发；`ImageRenderer` 必须主线程 |
| 模糊后画面边缘被吃掉 | `CIDiscBlur` 边缘 clamp | `cropped(to: src.extent)`（T7 已含） |
| 帧率掉到 30 以下 | 每帧重建 `CGImage` | 确认 `flatten` 只在换幕时跑；必要时上半分辨率或用 12 级阶梯 |
| 截图顶部有系统横幅 | 模拟器通知 | 重启模拟器 + 等 7 s；或截图前 `simctl spawn booted defaults` 关通知 |
| 截图是黑的 | 模拟器没 boot 完 | `simctl bootstatus -b` 加等待 |
| 巡演只截到最后一帧 | sleep 总时长不够 | 按 beat 数 × 2 s + 4 s 余量 |
| `git push` 卡住 | 443 间歇性阻断 | 本仓已走 SSH（`git@github.com:moonlitkang/ssc-2027.git`），确认 `~/.ssh/config` 生效 |
| 本机点窗口点错位置 | Chrome 每 ~4 s 抢前台 | 用 `tools/cdp.py`（CDP 驱动）或 `tools/act.py`（同进程聚焦+点击）；不要用裸 `click.py` |

---

## 附录 A · 命令速查

```bash
# 自检
grep -rn "[一-龥]" ThirdRow.swiftpm --include=*.swift | grep -v L10n.swift
grep -rn "URLSession\|ASAuthorization" ThirdRow.swiftpm --include=*.swift
du -sh ThirdRow.swiftpm

# 构建
python tools/cm_run.py apps                    # 列出 Codemagic app id
python tools/cm_run.py build docs/screens/r1   # 触发 + 等待 + 下载

# 提交
git status --short
git add <具体文件>
git commit -m "feat: ..."
git push origin main

# 打包
cd ThirdRow.swiftpm && zip -qry ../dist/ThirdRow.swiftpm.zip . && cd ..

# 浏览器（需要人工登录时）
python tools/cdp.py launch edge 9224
python tools/cdp.py nav https://developer.apple.com/account
python tools/cdp.py shot _cdp.png
python tools/cdp.py close
```

---

## 附录 B · 文件地图

```
ThirdRow.swiftpm/
  Package.swift                     ← T0 图标、T1 无关、T14 校验
  ThirdRowApp.swift                 （10 行，勿动）
  Core/Models/
    Act.swift                       三幕参数（0.50/1.50/2.75 D，3.5/5.0/6.5 m）
    Optics.swift                    离焦模型（勿改公式，只调 pupil 常量）
    EyeState.swift                  ← T8 帧调度、T9 聚焦漂移
    InkMetrics.swift                抄写页的字迹统计
    AnswerSource.swift              三个"问人"来源
    L10n.swift                      ← T1 英文单语
  Utilities/
    AppTheme.swift                  ← T3 光参、T4 颜色
    ChalkText.swift                 ← T5 tracking
    TypeScale.swift                 ← T5 新建
    SoundSynth.swift / SoundPlayer.swift  ← T10
  Views/
    RootView.swift                  ← T1、T11 巡演
    ClassroomScene.swift            ← T3/T4/T6/T7 主战场
    StageView.swift                 ← T2、T5、T9 接线
    RevealView / CopyView / AskView / InterludeView / RecapView / IntroView
    StrainBar.swift                 ← T2 无障碍
    ContactShadow.swift             ← T3 新建
    EyelidOverlay.swift             ← T9 新建
    DiscBlur.swift                  ← T7 新建
  Core/Models/Room.swift            ← T6 新建
  AI_USAGE.md                       每轮必须追加一行
```

---

## 附录 C · 关键数值对照表（改完必须核对）

| 量 | 值 | 来源 |
|---|---|---|
| 九月 / 十月 / 十二月 屈光度 | 0.50 / 1.50 / 2.75 D | `Act.swift` |
| 黑板物距 | 3.5 / 5.0 / 6.5 m | `Act.boardDistance` |
| 黑板缩放（perspective） | 1.000 / 0.700 / 0.538 | `3.5 / boardDistance` |
| 瞳孔（睁眼 / 眯眼） | 5.0 / 2.4 mm | `Optics.swift` |
| 视场半角 | 0.35 rad（40°） | `Optics.halfFieldRadians` |
| 每弧度点数 @766 | 1094.3 pt | `766 / (2 × 0.35)` |
| 模糊半径上限 | `width × 0.019` = 14.55 pt | `Optics.blurRadius` |
| 九月黑板静止半径 | 0.59 pt | (5.0e-3 × 0.2143) × 1094.3 / 2 |
| 十月黑板静止半径 | 3.56 pt | (5.0e-3 × 1.300) × 1094.3 / 2 |
| 十二月黑板静止半径 | 7.10 pt | (5.0e-3 × 2.596) × 1094.3 / 2 |
| 十二月眯眼半径 | 3.41 pt | (2.4e-3 × 2.596) × 1094.3 / 2 |
| 用眼疲劳附加屈光度 | +0.35 D × strain | `EyeState.defocus` |
| 每幕必须眯眼时长 | 1.5 / 7.0 / 13.0 s | `Act.requiredSquint` |
| 缓解持续 / 底线 | ∞/1.0 · 6.0/0.72 · 1.5/0.42 | `Act.reliefSeconds` / `reliefFloor` |
| 第三幕 late line 时间点 | 3.5 / 6.5 / 10.0 s | `Act.lineTimes` |
| 提交窗口 | 2027-02-08 → 02-28 | 官方 |
| 允许提交数 | **1 个 app** | 官方条款 |
| ZIP 上限 | 500 MB | 官方 |

---

## 9. 冻结规则

- **2027-02-01 起冻结美术**：只允许修编译错误、崩溃、无障碍回归。
- 冻结后新增的想法写进 `docs/plan/ART_TECH_REPORT.md` 的"未采纳"一节，不进代码。
- 提交后如需再改，走"下一届"而不是"重投"——**同一作品微改再投会被取消资格**。
