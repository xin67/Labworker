# Precompiled Asset Catalog (`Assets.car`)

本目录用于存放由完整版 Xcode `actool` 编译生成的 macOS 原生动态图标资产包 `Assets.car`（包含 `AppIcon` 的 Any/Light 与 Dark 两套完整分辨率图标）。

## 为什么需要预编译 `Assets.car`

本地仅安装 Xcode Command Line Tools 时不包含 `actool`，因此无法在本机直接编译 `.xcassets`。使用 GitHub Actions 托管的 `macos-15` Runner（预装完整版 Xcode）云端编译一次并提交到本目录后，本地 `Scripts/build_app.sh` 即可直接将其打入 `Labworker.app/Contents/Resources/Assets.car`，并在 `Info.plist` 中声明 `CFBundleIconName = AppIcon`。

## 生成 / 更新步骤

当替换了 `Sources/CloneStudioCore/Resources/AppIcon_Light_1024.png` 或 `AppIcon_Dark_1024.png` 后：

1. 打开 GitHub 仓库的 **Actions** → **Compile Precompiled Assets.car** → 点击 **Run workflow**。
2. 两种获取方式任选其一：
   - **手动下载**：保持 `commit_to_repo = false`，运行完成后下载名为 `labworker-assets-car` 的 Artifact，解压出 `Assets.car` 放到本目录（`labworker/Resources/Precompiled/Assets.car`）。
   - **自动提交**：勾选 `commit_to_repo = true`，工作流会自动把新编译的 `Assets.car` 提交回当前分支，本地 `git pull` 即可。
3. 本地重新执行 `bash Scripts/build_app.sh` 打包 `Labworker.app`。

> 若本目录尚未放置 `Assets.car`，`Scripts/build_app.sh` 会自动平滑回退到 `AppIcon.icns` + 运行时图标切换方案，不影响本地构建与运行。
