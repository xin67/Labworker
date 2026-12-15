# Precompiled Asset Catalog (`Assets.car`)

本目录用于存放由 **Xcode 26+ `actool`** 编译 Apple **Icon Composer (`.icon`)** 生成的 macOS 原生动态图标资产包 `Assets.car`（包含 `AppIcon` 的 `NSAppearanceNameAqua` 浅色、`NSAppearanceNameDarkAqua` 深色与 `ISAppearanceTintable` 色调/透明 Liquid Glass `IconImageStack`，以及 macOS 14/15 静态回退位图）。

## 为什么需要 `macos-26` + `.icon` 预编译 `Assets.car`

1. 传统的 macOS `.appiconset`（`idiom: mac`）不支持 `luminosity: dark`，Xcode 16 `actool` 会静默丢弃深色变体。
2. macOS 26/27 原生深浅色 + Liquid Glass 动态图标要求使用 Xcode 26+ `actool` 编译 Icon Composer `.icon` 包。
3. 本地仅安装 Xcode Command Line Tools 时不包含 `actool`。通过 GitHub Actions 托管的 `macos-26` Runner（预装 Xcode 26+）云端编译一次并提交到本目录后，本地 `Scripts/build_app.sh` 即可直接将其打入 `Labworker.app/Contents/Resources/Assets.car`，并在 `Info.plist` 中声明 `CFBundleIconName = AppIcon`。

## 生成 / 更新步骤

当修改了图标配色或图层设计（`Scripts/compile_assets_car.sh`）后：

1. 打开 GitHub 仓库的 **Actions** → **Compile Precompiled Assets.car** → 点击 **Run workflow**。
2. 两种获取方式任选其一：
   - **自动提交**：勾选 `commit_to_repo = true`，工作流会自动把新编译并经 `assetutil` 校验包含 Light + Dark `IconImageStack` 的 `Assets.car` 提交回当前分支，本地 `git pull` 即可。
   - **手动下载**：保持 `commit_to_repo = false`，运行完成后下载名为 `labworker-assets-car` 的 Artifact，解压出 `Assets.car` 放到本目录（`labworker/Resources/Precompiled/Assets.car`）。
3. 本地重新执行 `bash Scripts/build_app.sh` 打包 `Labworker.app`。

> - 在 **macOS 26/27** 跟随系统模式下，应用自动清空 `NSApp.applicationIconImage = nil` 交由系统原生渲染动态深浅色与 Liquid Glass 图标。
> - 在 **macOS 14/15** 或用户手动锁定浅色/深色主题，以及尚未放入 `Assets.car` 时，自动平滑回退到 `AppIcon.icns` + 运行时图标切换方案。
