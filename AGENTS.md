# AGENTS.md — ThirdRow 交接契约

> 你是第 N 个接手这个项目的 AI。
> **不要用自己的审美判断做决定。** 本文件每一条都是可机械检查的；
> 违反任何一条，`python tools/guard.py` 会以 BLOCK 失败并退出码 1。
> 你的工作是执行 `docs/plan/PLAYBOOK_T0-T14.md`，不是重新设计这个作品。

## 0. 项目是什么

ThirdRow — Swift Student Challenge 2027 参赛作品。第一人称"近视看不清黑板"的三幕体验。

| 硬约束 | 值 |
|---|---|
| 提交窗口 | 2027-02-08 → 2027-02-28 |
| 可提交数量 | **1 个 app**（多投即取消资格） |
| 语言 | **全英文**（中文开关不得出现在提交版界面） |
| 运行环境 | 离线、**无登录**、无埋点、无第三方依赖 |
| 平台下限 | **iOS 16.0**（作者自己的 iPhone 是 16.7；不得引入 iOS 17/18 API） |
| 评审维度 | 技术完成度 / 创意 / **书面回答**（各约 1/3） |
| 包格式 | `.swiftpm`（`AppleProductTypes` + `path: "."`） |

## 1. 必读顺序（不要跳）

1. 本文件（规则）
2. `docs/plan/ART_CONTRACT.md`（**所有视觉数值的唯一来源**）
3. `docs/plan/ART_TECH_REPORT.md`（为什么这样设计）
4. `docs/plan/PLAYBOOK_T0-T14.md`（你要执行的任务，含代码片段与验收）

## 2. 三条设计公理（不可协商）

- **A1** 距离是反派，而且必须**可测量**（模糊量由光学公式算出，不是手调）。
- **A2** 近处是纸，远处是空间（前景清晰、远景失焦，是近视不是白内障）。
- **A3** 所有细节归到"**不是眼睛坏了，是房间建错了**"。

任何视觉决定都要能回答：它服务哪一条？答不上来就不要做。

## 3. 单一事实源（改这里，别处不许出现）

| 东西 | 唯一允许出现的位置 |
|---|---|
| 颜色（含 `UIColor`） | `Utilities/AppTheme.swift` |
| 模糊半径 / 光学 | `Core/Models/Optics.swift` + `Defocus` |
| 三幕参数（距离、字号、座位） | `Core/Models/Act.swift` |
| 文案 | `Core/Models/L10n.swift`（英文为提交语言） |
| 字号 | `Utilities/TypeScale.swift`（T5 之后；此前为数字字号，见基线） |
| 光源方向 | `Utilities/LightRig.swift`（T3 之后） |
| 阴影 | `Utilities/ContactShadow.swift`（T3 之后） |

## 4. 禁止清单

每条后面的编号是 `guard.py` 的规则号，BLOCK = 阻塞构建。

| 编号 | 禁止 | 原因 |
|---|---|---|
| G01 | `Color(red:` / `UIColor(` 出现在 `AppTheme.swift` 之外 | 颜色一旦散落，调色板必然膨胀 |
| G02 | `L10n.swift` 之外出现中文字符（注释除外） | 提交版必须全英文 |
| G03 | 非光学的 `.blur(radius:`（字面量或裸变量） | 散焦必须来自光学模型；见 ART_CONTRACT §6 |
| G04 | `.shadow(` 的 `x < 0` 或 `y <= 0` | 光源在左上，影子只能落向右下 |
| G05 | `RadialGradient` / `AngularGradient` / `MeshGradient` | 本作只有"墙/地"两道线性渐变 |
| G06 | `spring(` / `repeatForever` / `phaseAnimator` / `keyframeAnimator` / `symbolEffect` | 装饰性动效，违反动效语言 |
| G07 | 基线之外的**新数字字号** | 字号膨胀 = 排版失控 |
| G08 | `URLSession` / `AuthenticationServices` / `ASAuthorization` / `http(s)://` / `Firebase` / `Analytics` | 规则要求离线无登录，违反即取消资格 |
| G09 | 改动 `Package.swift` 的 `AppleProductTypes`、`path: "."`、`platforms: .iOS("16.0")` | 破坏 `.swiftpm` 格式或平台下限 = 无法提交/无法侧载 |
| G10 | `.placeholder(` 图标进入提交版 | 占位图标 = 完成度硬伤（`--strict` 下 BLOCK） |
| G11 | 在 `EyeState.swift` 之外新增 `Timer` | 视图层不许自建时钟 |
| G12 | 基线之外的**新动画时长** | 时长档位必须收敛 |
| G13 | `.delay(` > 1.0 | 3 分钟体验预算 |
| G14 | iOS 17/18 专有 API（`Color.mix(`、`MeshGradient`、`phaseAnimator`、`scrollPosition`、双参 `onChange`） | 平台下限是 iOS 16 |
| G15 | `rotationEffect` 绝对值 > 8° 且不在基线白名单 | 只允许粉笔抖动与指针/笔杆角度 |
| G26 | 产线 `runs-on` 不是 `xcode-27`，或构建里没有「主版本 ≥ 27」的断言 | 有人把 runner 改回 Intel，构建立刻变绿，作品按规则作废，且编译不报错 |
| G27 | `codemagic.yaml` 的 `xcode` 是 `latest` 或 < 27 | `latest` 会随镜像漂移；提交版本必须写死 |

## 4.5 构建工具链（硬规则）

**提交物必须由 Xcode 27 或更高编译**（规则原文：*built with and run on Xcode 27 or Swift Playground 4.7 or later*）。

| 事实 | 值 |
|---|---|
| Xcode 27 只跑 Apple Silicon | Intel 镜像最高 26.6，永远达不到 |
| 产线 runner | `xcode-27`（arm64，公开仓库免费） |
| 构建里必须断言 | `xcodebuild -version` 主版本 ≥ 27，否则 `exit 1` |
| 验证方式 | 拆 ipa 读 `DTXcode`（2720 = 27.2） |

细节与三条路线见 `docs/plan/BUILD_XCODE27.md`，机器自述见 `docs/probe-xcode.md`。

## 5. 固定流程（每次改动都走一遍）

```bash
python tools/guard.py                 # 必须 0 BLOCK，退出码 0（G01-G27）
python tools/guard_selftest.py        # 护栏自测，17 条必须全 OK
# 只有当你【有意】扩大基线时：
python tools/guard.py --update --reason "为什么必须新增"
git commit                           # 一个任务一次提交
git push origin main                 # 触发产线（runs-on: xcode-27，无需 token）
# 从 Release latest 取 shot-*.png → docs/screens/
python tools/visual_check.py         # 数值验收，见 ART_CONTRACT §9
python tools/visual_check.py --update --reason "为什么构图变了"   # 重拍后重建基线
```

出包、排障、验收：`docs/plan/BUILD_XCODE27.md`（**随仓库走，以此为准**）。
WorkBuddy 会话内另有同名 skill（`.workbuddy/skills/thirdrow-release/`），只是薄壳指针，
因为 `.workbuddy` 不进版本库——clone 仓库的人看不到它，不该依赖它。

`--update` 会把理由写进 `docs/plan/guard_baseline.json` 的 `changelog`。
**没有理由的 `--update` 等于删除护栏**，评审时会看到。

CI 里 `guard.py` 是**阻塞**的，`visual_check.py` 也是阻塞的。

**截图拍摄点**（`-startAt`）的完整清单在 `Views/RootView.swift` 的 `init` 注释里。
第二、三章必须用 `bedtime` / `irreversibleBlur` / `irreversibleAim` 三个点，
不能用 `irreversible`：

| 拍摄点 | 为什么不能换成别的 |
|---|---|
| `bedtime` | 直接跳到这里不会经过 `StageView`，所以要靠 `carriesPrescription` 把处方补成十二月 |
| `irreversibleBlur` | 模拟器没有陀螺仪，不强制 `sensor.available` 就会在 6 秒后落到 fallback，拍到的是"放弃"那一屏 |
| `irreversibleAim` | 同上，并且要 `override(roll:pitch:)` 才能拍到唯一一帧"对准后读得出来"的画面 |

CI 给状态栏下了固定覆盖（9:41 / 满电 / 满格），截图顶部因此稳定，`V05` 才有意义。

## 6. 视觉验收不许用形容词

禁止在提交信息、报告或对话里写"看起来更好"、"更有质感"、"更精致"。
只能引用 `visual_check.py` 输出的数字，或 `ART_CONTRACT.md` 的条目编号。

## 7. 当前债务（DEBT：guard 会报，但不阻塞）

| 债务 | 规则 | 归属任务 |
|---|---|---|
| ~~`AppTheme` 18 个基色 → 8 个~~ **已完成 2026-12-07：7 基色 + 11 派生** | G20 | T2 ✅ |
| 12 个数字字号 → 6 档字阶 | G21 | T5 |
| 无障碍标签 0 个 | G16 | T13 |
| `EyeState` 30 Hz `Timer` | G22 | T8 |
| ~~图标仍是 `.placeholder(.butterfly)`~~ **已完成 2026-12-07：`tools/make_icon.py`** | G10 | T0 ✅ |
| 2 处 `.shadow` 未收进 `ContactShadow.swift` | G24 | T3 |
| ~~第二、三章没有构图验收~~ **已完成 2026-12-08：V11/V12 + 量区哨兵** | V11/V12 | ✅ |

### 7.1 `visual_check.py` 的覆盖（2026-12-08，8 张全绿）

| 屏 | 量什么 |
|---|---|
| `01` / `05` | 无黑板、主色簇 ≤ 6、顶部带 |
| `02` / `03` / `04` | 黑板占比、清晰比、人头遮挡、主色簇 |
| `06` | 手机区 ÷ 暗墙区对比度（V11，实测 19 倍，阈值 6） |
| `07` / `08` | 同一块灯箱纸面 07→08 的对比度增益（V12，实测 3.4 倍，阈值 2.5） |

第二、三幕的验收必须成对看：`06` 比的是**同一屏内**近/远，`07/08` 比的是**两屏之间**
同一块纸面。整屏清晰度不能用来验收这两幕 —— 会被 UI 文字和按钮拉平。

## 8. 什么时候必须停下来问人

- 需要修改三条公理中的任何一条
- 需要新增颜色 / 字号 / 动效类型（先写理由，再 `--update`）
- 需要联网、登录、引入第三方依赖或素材
- 需要改 `Package.swift` 的结构或平台下限
- `guard.py` 或 `visual_check.py` 出现你无法解释的 FAIL

## 9. 已知陷阱（别重复踩）

- **本机没有 Xcode**，只有 Codemagic 能编译：每次构建约 10 分钟，免费额度 500 分钟/月（已用 18）。
  所以改动要**攒批**：一轮 ≤ 4 次构建。
- **桌面自动化不可靠**（本机 Chrome 每约 4 秒抢一次前台）。用 `tools/cdp.py` 或直接触发 Codemagic API，不要靠模拟点击。
- 换座位只改变**绝对**模糊半径约 5%，但**可读性**（半径 ÷ 字高）改善约一半。
  不要写"座位没用"；正确说法是"好了一半，仍然看不清"。
- `L10n.swift` 的中文分支是给作者自己看的，**提交版必须藏掉入口**（T1），但不要删代码。
- `docs/screens/` 里的历史截图（`screens-v5` … `screens-final`）是**旧版本**，不是当前基线。
  当前基线只有 `docs/screens/01–05`。
