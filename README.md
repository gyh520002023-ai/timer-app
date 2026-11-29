# 计时器 TimerApp

一个完整可跑的 iOS 倒计时 App，用 SwiftUI 写的，零第三方依赖；同时附带一键产出**未签名 ipa** 的构建链路。

## 功能

| 功能 | 说明 |
|---|---|
| 圆环进度 | 18pt 圆环 + 角度渐变，随剩余时间实时收敛 |
| 预设时长 | 1 / 3 / 5 / 10 / 15 / 25 / 30 / 60 分钟，横滑选择 |
| 开始 / 暂停 / 继续 / 重置 | 单个主按钮按状态切换文案，左侧圆形按钮一键归零 |
| 后台不跑偏 | 记结束时刻而非逐帧递减，切后台再回来时间依然准确 |
| 结束提醒 | 系统提示音 + 震动 + 触感反馈；同时预挂本地通知，锁屏也能收到 |
| 屏幕常亮 | 计时中自动禁用自动锁屏，暂停/结束即恢复 |
| 夜间模式 | 全用语义色与 `systemBackground`，深色模式自动适配 |

## 目录结构

```
ipa-kit/
├── TimerApp.xcodeproj/project.pbxproj   手写工程文件，Xcode 14+ 兼容
├── TimerApp/
│   ├── App.swift                        入口
│   ├── TimerEngine.swift                计时状态机（含通知、震动、常亮）
│   ├── ContentView.swift                界面
│   └── Assets.xcassets/                 AppIcon（1024 PNG）+ AccentColor
├── .github/workflows/build-ipa.yml      云端 macOS 自动构建
├── codemagic.yaml                       Codemagic 备选配置
├── build_ipa.sh                         编译 + 打包 + 校验
├── repack.sh                            已有 .app 时的打壳脚本
└── README.md
```

## 出一份 ipa

### 有 Mac

```bash
cd ipa-kit
chmod +x build_ipa.sh
./build_ipa.sh          # 默认 Release，调试构建用 ./build_ipa.sh Debug
```

产物 `build/ipa/TimerApp-unsigned.ipa`。脚本会编译（显式关签名）、装进 `Payload/`、压缩，并打印包内清单、二进制架构（应为 `arm64`）、Bundle ID。

### 没有 Mac

编译必须发生在 macOS 上，但不需要是你的机器。

| 方案 | 成本 | 可用度 |
|---|---|---|
| **GitHub Actions macOS runner** | 公开仓库免费；私有仓库 macOS 分钟按 10 倍扣（月度额度 ≈200 分钟） | 高，已带 workflow |
| **Codemagic** | 500 分钟/月，免信用卡 | 高，已带 `codemagic.yaml` |
| **按时租 Mac**（MacinCloud / EC2 mac） | 约 ¥3–6/小时 | 最高，可跑模拟器调试 |

GitHub 路线三步：

```bash
git init -b main && git add . && git commit -m "feat: timer app"
gh repo create timer-app --public --source=. --push
```

然后 **Actions → Build unsigned ipa → Run workflow**，3–5 分钟后在运行页底部 **Artifacts** 下载 `TimerApp-unsigned-ipa`，解压即得 ipa。全程浏览器操作。

Codemagic 路线：把 `codemagic.yaml` 放仓库根目录，在 [codemagic.io](https://codemagic.io) 登录绑仓库，选 `ios-unsigned` 工作流。

## 未签名包能装到哪

| 环境 | 能否直接安装 |
|---|---|
| TrollStore（支持的系统版本） | 可以，直接导入 ipa |
| 越狱设备 | 可以 |
| 普通 iPhone | 不行，需重签名（Sideloadly / AltStore / Xcode 直连） |

普通设备上报 `invalid signature` / `Unable to Install` 是预期行为，不是包坏了。

## 代码里值得看的两处

**1. 为什么用 endDate 而不是每秒减一**

```swift
endDate = Date().addingTimeInterval(duration)
...
private func secondsLeft() -> TimeInterval {
    guard let endDate = endDate else { return remaining }
    return endDate.timeIntervalSinceNow
}
```

App 进入后台后 `Timer` 会被系统降频甚至挂起，靠"每次 tick 减 0.1 秒"必然积累误差。改成记录结束时刻、每次刷新重算差值，回前台时只需 `engine.refresh()` 就能对齐真实时间。

**2. 锁屏也能收到提醒**

`TimerEngine.scheduleNotification(after:)` 在开始时向 `UNUserNotificationCenter` 注册一个 `UNTimeIntervalNotificationTrigger`，暂停/重置时取消。这样即使 App 被系统杀掉，通知仍会按时弹出——这是纯靠前台计时做不到的。

## 想改成别的

| 项目 | 位置 |
|---|---|
| 预设时长 | `ContentView.swift` 里的 `presets` 数组（单位秒） |
| 配色 | `Assets.xcassets/AccentColor.colorset`，改 RGB 即可全局生效 |
| 显示名称 | `project.pbxproj` 的 `INFOPLIST_KEY_CFBundleDisplayName`，当前"计时器" |
| Bundle ID | `PRODUCT_BUNDLE_IDENTIFIER`，当前 `com.example.timerapp`，装真机前必须改 |
| 版本号 | `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` |
| 最低系统 | `IPHONEOS_DEPLOYMENT_TARGET`，当前 16.0 |
| 图标 | 替换 `AppIcon.appiconset/icon-1024.png`，保持 1024×1024 且不透明 |
| 新增 Swift 文件 | 建文件后必须在 `project.pbxproj` 的 `PBXSourcesBuildPhase` 里加 `PBXBuildFile` + `PBXFileReference`，否则不参与编译 |

> 工程用 `GENERATE_INFOPLIST_FILE = YES`，没有独立 Info.plist，所有 Info 键通过 `INFOPLIST_KEY_*` 注入。这是 Xcode 13+ 的推荐做法，少一个易错文件。

## 常见问题

**`does not contain a target named 'TimerApp'`**
工程文件被改坏了。删掉 `TimerApp.xcodeproj/xcuserdata` 后重试，或把报错原文发我。

**编译通过但 `file` 显示 `x86_64`**
走了模拟器 SDK，检查脚本里 `-sdk iphoneos` 是否被改动。

**第一次计时结束后没弹通知**
首次开始计时时会申请通知权限，需在弹窗里点"允许"。拒绝过的话去 设置 → 通知 → 计时器 里打开。

**响铃声音太小**
用的是系统提示音（`AudioServicesPlaySystemSound(1005)`），音量取决于铃声档位而非媒体音量，这与系统时钟 App 的行为一致。

**Xcode 14 报 `#Preview` 不可用**
`#Preview` 宏需要 Xcode 15+。改用旧写法即可：

```swift
struct ContentView_Previews: PreviewProvider {
    static var previews: some View { ContentView() }
}
```

## 已知限制

- 计时在 App 被系统杀掉后无法"恢复进行中"的界面状态，只有通知会到点。需要恢复状态得把 `endDate` 持久化到 `UserDefaults`，可以加。
- 无暂停历史、无多计时器并行、无自定义时长输入（当前只给预设）。这些都能加，告诉我要哪个。
