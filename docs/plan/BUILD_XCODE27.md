# 用 Xcode 27 构建

> 2026-12-07 核实 · 所有版本号都来自 Apple 规则原文与 runner 镜像的官方清单

## 为什么这件事躲不掉

规则原文（Apple 资格页，多家媒体转述一致）：

> Apps must be **built with and run on Xcode 27 or Swift Playground 4.7 or later**.

配套的硬条件：必须是 Xcode app 或 Swift Playground 做的 app playground；ZIP ≤ 500 MB；**评审在离线环境运行**；内容全英文。

**提交物不是 ipa。** 提交的是工程的 ZIP，评委在自己的 Xcode 27 / Swift Playgrounds 里打开运行。所以：

| 产物 | 用途 |
|---|---|
| `ThirdRow-unsigned.ipa` | 你自己和我在手机上验证画面用，**不提交** |
| `ThirdRow.swiftpm` 的 ZIP | 真正提交的东西 |

也就是说「用 Xcode 27 构建」的意义是：**源码必须在 Xcode 27 的工具链下编译通过并能跑**。ipa 只是这个事实的证据。

## 一个必须知道的事实：Xcode 27 只跑 Apple Silicon

`actions/runner-images` 的镜像清单里：

| 镜像 | 架构 | 最高 Xcode |
|---|---|---|
| `macos-26` | arm64 | **26.6** |
| `macos-26-intel` | x86_64 | **26.6** |
| `xcode-27` | arm64 | **27.x** |

也就是说，**Intel 机器无论换哪个镜像都到不了 27**。之前产线跑在 `macos-15-intel` 上、报的是 Xcode 16.4——能编译、能出 ipa、能装能跑，但按规则不合格。

## 三条路

### A. GitHub Actions（当前产线，推荐）

```yaml
runs-on: xcode-27      # arm64，公开仓库免费
```

- 已实测：2026-12-07 探针任务 **15 秒内被分配到机器**（此前「本账号拿不到 arm64」的结论作废）
- `.github/workflows/build.yml` 已切过去，并加了一步**硬断言**：`xcodebuild -version` 主版本 < 27 直接 `exit 1`
- 它显式 `xcode-select -s /Applications/Xcode_27*.app`，不信镜像默认值——默认值会随镜像更新漂移
- 触发方式：`git push`（不需要任何 token、不需要点按钮）
- 产物：Release `latest` 上的 `ThirdRow-unsigned.ipa` + 7 张截图

**怎么用**：改完代码 `git push` 就行。看版本号：仓库里的 `docs/probe-xcode.md`（由探针任务自己写回仓库）。

### B. Codemagic（备用，或需要 27.2 特定版本时）

```yaml
environment:
  xcode: 27.2
```

- Codemagic 现在的默认镜像就是 **Xcode 27.2 (27B52) / macOS 27.2 / iOS 27.2 runtime**，Mac mini M2 或 M4
- 免费额度 500 分钟/月，`mac_mini_m2` 大约 10 分钟一轮
- `codemagic.yaml` 已把 `latest` 钉成 `27.2`——`latest` 现在是 27.2，但会飘
- 触发：需要你在 Edge 里点 Start new build，或给我 API token（Settings → Integrations）做成一条命令

### C. 本机（不可行）

这台是 Windows，没有 Xcode。装 Xcode 27 需要 Apple Silicon Mac（Intel Mac 装不上 27）。不要在这条路上花时间。

## 切过去之后要盯的三件事

1. **`Package.swift` 的 `platforms: [.iOS("16.0")]`** —— Xcode 27 的 SDK 是 iOS 27，最低部署版本 16.0 仍然合法，但要确认没有用到「27 里被移除」的 API。
2. **模拟器 runtime 变了** —— `xcode-27` 镜像是 iOS 27 模拟器，截图尺寸和人头遮挡的像素阈值会跟着变。`visual_check` 的阈值要按新图重标定一次（`--update --reason`）。
3. **Swift 版本** —— Xcode 27 带的是更新的 Swift 编译器，`Task.sleep(nanoseconds:)` 这类 API 可能出新的 deprecation 警告。警告不影响构建，但规则里的「技术完成度」会被评委看代码时感知到。

## 验收命令（在 CI 里，不用本机）

```yaml
- run: |
    xcodebuild -version                 # 必须是 Xcode 27.x
    xcodebuild -showsdks | grep iphone  # SDK 版本
```

`build.yml` 的 `Select Xcode 27` 步骤做的就是这件事，且失败会阻断整个构建。

---

## 实测记录（2026-12-07，`docs/probe-xcode.md` 由 CI 自己写回）

`xcode-27` 镜像的实际配置：

| 项 | 值 |
|---|---|
| 系统 | macOS **27.0.1**（26A434），**arm64** |
| 已装 Xcode | 27.0 / 27.1 / 27.2（默认 **27.1**，Build 27A9275） |
| Swift | 6.4（swiftlang-6.4.0.34.1） |
| 模拟器运行时 | iOS 27.0 / 27.1 / 27.2 |

构建产物里可以读到工具链版本（`Info.plist`）：

```
DTXcode           2720        ← 27.2.0
DTXcodeBuild      27B52
DTSDKName         iphoneos27.2
DTPlatformVersion 27.2
MinimumOSVersion  16.0
```

**验收方式**：不是看 CI 的日志打印，而是拆 ipa 读 `DTXcode`。`2720` = Xcode 27.2，符合规则；之前 Intel 那版是 `1640`。

## 两个已知代价

1. **排队**：arm64 macOS runner 不是随时有。实测同一标签，一次 15 秒分配到，另一次排了 7 分钟。构建本身约 14 分钟，整条链路按 20-30 分钟估。
2. **模拟器变了**：截图来自 iOS 27，`visual_check` 的调色板/边缘阈值必须按新图重标定，否则会报一堆假的「调色板膨胀」。

---

## 验收三步（每次改动都跑）

```bash
python tools/guard.py             # 0 BLOCK；G01-G27
python tools/guard_selftest.py    # 17/17，证明护栏本身有效
python tools/visual_check.py      # 7 张截图全绿
```

拆 ipa 验工具链（**唯一的硬证据**，日志打印不算）：

```bash
unzip -p dist/ThirdRow-xcode27.ipa Payload/ThirdRow.app/Info.plist > /tmp/i.plist
# DTXcode 应为 2720 或更高；DTXcodeBuild 27B52；DTSDKName iphoneos27.2
```

`DTXcode 1640` = Xcode 16.4 = 不合格。

## 已知故障与处置

| 现象 | 真因 | 处置 |
|---|---|---|
| job 显示 cancelled、**一个 step 都没跑** | arm64 池满，GitHub 排队约 15 分钟后取消 | 不是代码问题。等 `schedule` 触发（cron 每 20 分钟）或重新 push |
| `Multiple commands produce GeneratedAssetSymbols.o` | 两次构建都合成 `AppPlaygroundDefaultAssetCatalog`，actool 拿到两份 | Archive 先跑，然后 `rm -rf build-device` 再跑模拟器 build。**不要**加 `resources: [.process("Assets.xcassets")]` |
| 打包说找不到 `.app` | `find -maxdepth 5` 太浅，真实路径在第 8 层 | 用 `build-device/ThirdRow.xcarchive/Products/Applications/` |
| 图标空白 / `CFBundleIconName` 缺失 | `Assets.xcassets` 缺根 `Contents.json`；appiconset 必须是单 1024 + `"platform": "ios"` | `python tools/make_icon.py` 重新生成 |
| CoreMotion 编译错 | `startDeviceMotionUpdates(to:withHandler:)` 要 `(CMDeviceMotion?, Error?)` 两参 | 闭包写两个参数 |
| `enum Step: CGFloat` 报错 | CGFloat 是 struct，不能作 raw type | 改 `Double` |
| 护栏报 G26 | `runs-on` 不是 `xcode-27`，或断言被删 | **不要**改回 Intel：构建会变绿，作品按规则作废 |
