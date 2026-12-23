# Labworker 原生生物实验工作台架构与核心文件清单 (labworker/ARCHITECTURE.md)

> **工程治理与 Vibe Coding 五大铁律**：
> 1. **一次只做一件事**：每次修改只聚焦单个原子功能，严禁自由发挥或生成调试垃圾。
> 2. **文件准入清单化（本文件为唯一权威清单）**：全量重构工程统一收口于 `labworker/` 目录下；任何新增源码、脚本或资源文件必须先登记在本清单中；若某个文件不在清单内且无法说明存在理由，一律视为可疑冗余文件并删除。
> 3. **单一职责与反重复**：跨模块复用的 UI 控件、Finder 交互与预设常量统一收口至 `DesignSystem.swift`，几何解算与确定性 ID 收口至 `Geometry/`，严禁在各业务 View 内复制粘贴同类辅助函数。
> 4. **立刻 Git Commit + 更新打包（说人话）**：每完成一个原子步骤并通过编译校验后，立即在 `labworker/` 下更新打包 `labworker/Labworker.app` 并使用清晰人话执行 `git commit`。
> 5. **定期执行删除测试**：每完成一个阶段，对照本清单清理冗余代码与无用文件，运行 `swift build --disable-sandbox` 与 `swift run --disable-sandbox CloneStudioVerify` 确认回归通过。

## 一、 顶层配置、构建脚本与真实测试样本 (`labworker/`)

| 文件路径 | 核心用途说明 |
| :--- | :--- |
| `../AGENTS.md` | Labworker 仓库级工程开发规范：强制全应用 macOS 默认系统字体、分栏防重叠与响应式排版、简体中文/学术英文双语本地化与验证门禁铁律 |
| `../LICENSE` | 项目根目录许可协议文件（PolyForm Noncommercial License 1.0.0，SPDX: `PolyForm-Noncommercial-1.0.0`，禁止商业用途） |
| `../NOTICE` | PolyForm Noncommercial License 1.0.0 要求的 `Required Notice:` 版权声明及禁止商用与商业授权联系说明 |
| `../README.md` | GitHub 项目主页英文版展示文档（默认主页）：含语言切换、应用图标、7 张内置公开示例实机界面截图、Mermaid 架构工作流、18 模块速览、MCP 配置、参考项目致谢、`v20261216` DMG 下载、源码构建及禁止商用声明 |
| `../README_ZH.md` | GitHub 项目主页简体中文镜像文档（与根目录 `README.md` 双向互链，覆盖 `v20261216` 最新进展、18 模块、23 项 MCP 工具、安装方式、致谢与 PolyForm 非商用许可声明） |
| `../docs/images/*.png` | GitHub 根目录 `README.md` 引用的实机高分界面截图集（`01-single-clone-map.png` 至 `07-sgrna-consensus.png`，仅使用公开示例数据，零隐私脱敏留档） |
| `../.github/workflows/ci.yml` | GitHub Actions `macos-15` 自动化 CI 门禁：在每次 `push`/`pull_request` 执行 `swift build --disable-sandbox`、Python 跨语言测试向量、防篡改校验及 `check_doc_counts.sh` 全量回归 |
| `../.github/workflows/compile-assets-car.yml` | GitHub Actions `macos-26` 手动云端编译工作流（`workflow_dispatch`）：使用预装 Xcode 26+ 的 `actool` 编译 Icon Composer `.icon` 生成 `labworker/Resources/Precompiled/Assets.car`（含 Light/Dark/Tinted `IconImageStack`），上传 Artifact 并支持可选自动提交回当前分支 |
| `../Casks/labworker.rb` | 自托管 Homebrew Cask 安装配方：支持 `depends_on macos: ">= :sonoma"` 及 `postflight` 自动清除 `com.apple.quarantine` 属性（无需 Apple Developer ID 公证） |
| `labworker/LICENSE` | `labworker/` 子目录同步许可协议文件（PolyForm Noncommercial License 1.0.0） |
| `labworker/NOTICE` | `labworker/` 子目录同步版权与禁止商用 `Required Notice:` 声明 |
| `labworker/README.md` | 面向其他 AI 智能体（Claude / Cursor / Windsurf / Gemini / Codex）与开发者的项目全景功能说明书、18 模块算法速查、UI 响应式规范、MCP 20261216 协议指南及非商用限制说明 |
| `labworker/HANDOVER.md` | AI 项目架构交接与维护规范手册：包含目录拓扑、Single Source of Truth 门禁契约、双端 (Swift + Python MCP) 同步机制、跨语言测试向量与编码红线 |
| `labworker/Package.swift` | SwiftPM 工程定义（Swift 6.0+ / 最低支持 `macOS 14.0+` Sonoma，macOS 26/27 渐进增强原生 Liquid Glass），包含 `CloneStudio`（macOS 桌面端）、`CloneStudioCore`（核心算法与业务服务库）、`CloneStudioVerify`（命令行回归自检靶点）三个 Target |
| `labworker/ARCHITECTURE.md` | 项目全量核心文件职责权威清单与工程维护规范 |
| `labworker/Labworker.app` | 每次原子步骤完成后由 `labworker/Scripts/build_app.sh` 自动构建并签名的最新可执行 macOS 应用包 |
| `labworker/Scripts/build_app.sh` | Release 编译、组装 `labworker/Labworker.app` 应用包、写入 `Info.plist`（版本 `20261216`、`LSMinimumSystemVersion = 14.0`）并执行 Apple Ad-hoc 签名校验 |
| `labworker/Scripts/package_dmg.sh` | 基于 `Labworker.app` 读取版本号生成 `Labworker-<version>.dmg`（含 `/Applications` 快捷方式、中英双语 `首次打开说明.txt`、`一键修复首次无法打开.command` Gatekeeper 绕行工具、`ditto` 无损拷贝、UDZO 压缩、`hdiutil verify` + `.sha256` 输出及 `--update-cask` 自动同步 Cask） |
| `labworker/Scripts/install.sh` | 免 Apple 开发者账号一键命令行安装脚本：从 GitHub Releases（或 `--local-dmg`）下载 DMG、验证 SHA-256 与 Ad-hoc 签名、拷贝至 `/Applications` 并自动移除 `com.apple.quarantine` 隔离属性 |
| `labworker/Scripts/check_doc_counts.sh` | 自动提取 `CloneStudioVerify` 测试数、`MCP_TOOLS` 工具数与 `NavItem` 模块数真值，校验证书/文档数字一致性，并自动核验 `Sources/`、`Scripts/`、`python/`、`Tests/` 下全量文件均已在 `ARCHITECTURE.md` 登记 |
| `labworker/Scripts/generate_icon.py` | 遵循 Apple HIG 生成浅色/深色应用图标（`.icns`/`.png`）与 macOS 状态栏模板图标 |
| `labworker/Scripts/compile_assets_car.sh` | 通用 macOS 26+ 原生动态图标资产包编译脚本：基于 CoreGraphics 渲染浅/深色透明前景质粒图层并组装 Icon Composer `AppIcon.icon`，调用 Xcode 26+ `xcrun actool` 输出 `labworker/Resources/Precompiled/Assets.car`，并用 `assetutil` 强制校验 `NSAppearanceNameAqua` + `NSAppearanceNameDarkAqua` `IconImageStack` 存在 |
| `labworker/Resources/Precompiled/README.md` | 预编译原生动态图标目录说明与 GitHub Actions `Assets.car` 更新指南（该目录同步存放预编译的 `Assets.car`，独立于 SwiftPM `.process("Resources")`） |
| `labworker/Scripts/build_libraries_db.py` | 将原始全基因组靶点数据离线编译为 `Libraries.sqlite` 数据库的构建脚本 |
| `labworker/Scripts/harvest_ncbi_plasmid_features.py` | 从 NCBI GenBank 与 FPbase 在线采集真实质粒功能元件并执行 5 组黄金向量防冲突核验、生成 `plasmid_features_catalog.json` 的语料构建脚本 |
| `labworker/Scripts/plasmid_features_catalog.json` | 经防冲突门禁检验的 **1,400** 个真实公共质粒标准元件离线词典（涵盖启动子、复制起点、抗性基因、荧光蛋白/标签、重组酶、终止子与病毒元件） |
| `labworker/Scripts/seed_plasmid_features.py` | 在 `Libraries.sqlite` 中幂等创建 `plasmid_features` 表并写入 15 个经典核心种子 + `plasmid_features_catalog.json`（共 1,415 条标准元件，无损保留既有 `sgrna`/`shrna` 表） |
| `labworker/Scripts/seed_neb_ligase_fidelity.py` | 校验 SHA-256 并从 `Scripts/data/pryor2020/` 幂等导入 Pryor et al. (*PLoS ONE* 2020) 4 套真实 PacBio SMRT 实测连接保真度矩阵（`BsaI-HFv2`、`BsmBI-v2`、`BbsI-HF` 256×256 与 `SapI` 3-bp 64×64）至 `Libraries.sqlite` |
| `labworker/Scripts/data/pryor2020/S1_BsaI-HFv2.xlsx` | Pryor et al. (*PLoS ONE* 2020, DOI `10.1371/journal.pone.0238592.s001`, CC-BY 4.0) BsaI-HFv2 + T4 DNA Ligase 实测 4-bp 连接频次矩阵 |
| `labworker/Scripts/data/pryor2020/S2_BsmBI-v2.xlsx` | Pryor et al. (*PLoS ONE* 2020, DOI `10.1371/journal.pone.0238592.s002`, CC-BY 4.0) BsmBI-v2 + T4 DNA Ligase 实测 4-bp 连接频次矩阵 |
| `labworker/Scripts/data/pryor2020/S4_BbsI-HF.xlsx` | Pryor et al. (*PLoS ONE* 2020, DOI `10.1371/journal.pone.0238592.s004`, CC-BY 4.0) BbsI-HF + T4 DNA Ligase 实测 4-bp 连接频次矩阵 |
| `labworker/Scripts/data/pryor2020/S5_SapI.xlsx` | Pryor et al. (*PLoS ONE* 2020, DOI `10.1371/journal.pone.0238592.s005`, CC-BY 4.0) SapI + T4 DNA Ligase 实测 3-bp 连接频次矩阵 |
| `labworker/Samples/WB/gapdh_*.tif` | 迁移自 `WBStudio` 的真实 16-bit 原始化学发光图、常规发光图、明场 Marker 图与合成叠加图样本 |
| `labworker/python/wbquant/` | 迁移自 `WBStudio` 的 Python 科学计算与 `PySide6 + pyqtgraph` 协同分析包（`__init__.py`、`models.py`、`io.py`、`preprocess.py`、`detect.py`、`quantify.py`、`pipeline.py`、`qt_viewer.py`、`cli.py`） |

## 二、 视图表现层 (`labworker/Sources/CloneStudio/`)

| 文件路径 | 核心用途说明 |
| :--- | :--- |
| `CloneStudioApp.swift` | 应用入口、菜单栏命令快捷键、macOS 系统深浅色 / 强调色 / 辅助透明 / Liquid Glass 强度广播与激活刷新监听、状态栏 `NSStatusItem` 快捷工作台及退出进度保存提示 |
| `Views/Main/ContentView.swift` | 主窗口容器：透明窗口底色 + 原生 `NSVisualEffectView(.sidebar, .behindWindow)` 磨砂侧边栏、单一像素级 `.separatorColor` 可拖拽调宽（双击重置）分栏线、顶部搜索框（macOS 26+ 原生 Liquid Glass 折射 / macOS 14–15 `.regularMaterial` 降级）+ SDK 圆形导入按钮、全局拖拽导入遮罩与兼容 Toast 通知 |
| `Views/Components/DesignSystem.swift` | 全局 macOS 14.0+ 跨版本兼容 & macOS 26/27 Liquid Glass 渐进增强设计系统与复用组件库：`StudioPalette`（系统语义 `NSColor` 黑白/浅灰背景与分割线）、全局 100% macOS 默认系统字体与 `.monospacedDigit()` 等宽数字规范（全应用禁止 `design: .monospaced`，配对图/比对矩阵统一走固定步距 `StudioAlignedCharGridView` 网格）、`StudioGlassSupport`（`#if compiler(>=6.2)` + `@available(macOS 26.0, *)` 隔离 `.constrainedHigh` / `buttonGlass` / `glassEffect`，macOS 14–15 自动回退 `StudioLegacyMaterialButtonStyle` 与 `.regularMaterial` 胶囊）、`StudioGlassContainerCompat` / `studioGlassSurfaceCompat` / `studioSafeAreaTopBarCompat` / `studioOnGeometryChangeCompat`（兼容 macOS 14 GeometryReader 回退与 macOS 15+ `onGeometryChange`）、`StudioNativeOrManualGlassButtonModifier`、`StudioNativeOrManualGlassMenuModifier`、`StudioJoinedGlassCapsuleModifier`、`StudioNoAutoFocusSearchField`、`StudioPageLayout`、`StudioOverflowToolbar`、`StudioGlassSegmentedBar`、`StudioCard`、`StudioSegmentedPicker`、`StudioSegmentedPillGroup`、`StudioActionPillButton`、`StudioCompactPillButton`、`StudioMenuPillButton`、`StudioPrimaryActionButton`、`StudioActionBar`、`StudioSectionClearButton`、`FinderRevealButton`、`SpeciesSwitchBar`、`StudioMetricBadge`、`SequenceEditorBox`、`StudioAlignedCharGridView`、`StudioFlowLayout`、`StudioResponsiveSplitLayout`、`AdaptiveTwoColumnWorkspace`、`PlasmidPreviewToggle`、`PlasmidFileToolbarGroup`、`StudioRadius`、`StandardLinkerPreset`、`FinderFileDropHelper` |
| `Views/Components/PlasmidPreviewCanvas.swift` | 质粒全景图谱引擎：对齐系统语义深浅色底与 `StudioGlassSegmentedBar` 分段切换的 `PlasmidPreviewPanel` 同屏双视工作台（无冗余折叠/关闭按钮）、OVE 同心多轨环形质粒图（工具按钮适配 `.colorScheme` 与高亮白显对比度）、`PlasmidMapBuilder` 图谱构建器与沉浸式透明标题栏（`.fullSizeContentView`）独立预览窗口控制器 `PlasmidWindowPresenter` |
| `Views/Components/SequenceRowCanvasView.swift` | 微观单碱基双链序列画布：对齐系统语义浅白/深灰炭底（同步 `.colorScheme`）与 `StatusGlassContainerCompat` / `StudioGlassContainerCompat` 视口/功能按钮的 `LazyVStack` 视口虚拟化画布、静态序列层与选区浮层分离、互补链、氨基酸密码子带、内切酶裂解切口与 120Hz 拖拽选区 |
| `Views/Components/SequenceMinimapView.swift` | 全长序列缩略图导航条与视口快速定位滑块 |
| `Views/Components/RestrictionEnzymeInspectorView.swift` | 限制性内切酶切点汇总与点击跳转浮层面板（系统语义深色浮层 + SDK `.studioGlassButton` / `.studioGlassMenu` 预设与搜索操作栏） |
| `Views/Components/DiagnosticDigestSheet.swift` | 诊断性限制性内切酶切鉴定推荐弹窗（支持目标构建与对照质粒区分单酶/双酶组合推荐、区分度评分、条带预估及一键联动 `凝胶分子量` 虚拟预测道） |
| `Views/Components/SequenceHighlightText.swift` | 引物 5' 同源臂 / 3' 特异结合区分色高亮文本、`PrimerCardView` 引物卡片（含二级结构风险等级徽章、$\text{Mg}^{2+}$/dNTP 即时调节滑块与可展开碱基配对示意图）、`PrimerPairDimerSummaryBar` 对间异二聚体摘要条与 `PrimerPairQuickRenameBar` 成对重命名栏 |
| `Views/Components/HistoryTreeView.swift` | 质粒构建谱系树与上下游特征坐标偏移对比视图 |
| `Views/Components/HomologousPCRGelView.swift` | 质粒片段同源重组 PCR 扩增琼脂糖凝胶电泳经验 Logistic 示意预览视图与独立放大窗（`0.8%–2.0%` 胶浓度调控、Marker 自动选档、条带共迁移诊断与防碰撞 `bp` 标签排版） |
| `Views/Components/TargetScoreBadge.swift` | CRISPR sgRNA / RNAi shRNA 本地序列启发式预筛评分胶囊徽章 |
| `Views/Cloning/EntryCloneView.swift` | pCE2 入门克隆引物设计视图 |
| `Views/Cloning/SingleFragmentCloneView.swift` | 单片段同源重组引物设计视图（支持按载体特征、按已有引物对、按真实酶切位点、按自定义坐标四维定位） |
| `Views/Cloning/MultiFragmentCloneView.swift` | 多片段无缝拼接组装引物设计视图（内置模式切换：Gibson / In-Fusion 同源重组与 Type IIS Golden Gate 模式，支持各片段独立载入供体 `.dna` 截取特征与 3n 阅读框联动核验） |
| `Views/Cloning/GoldenGatePanelView.swift` | Type IIS Golden Gate (`BsaI` / `BsmBI` / `BbsI` / `SapI`；`Esp3I` 近似借用 `BsmBI-v2`) 2–6 片段贪心 + 1-Swap + 确定性模拟退火接头启发式规划、Pryor 2020 NEB T4 保真度矩阵评分、内切位点同义 Domestication 及组装引物导出子工作台 |
| `Views/Cloning/FragmentDeletionView.swift` | 质粒大片段删除与敲除引物设计视图 |
| `Views/Cloning/SangerVerificationView.swift` | Sanger 测序 (`.ab1` / `.abi` / `.seq`) 四色荧光峰图可视化、变异胶囊定位跳转、环状质粒双向比对验证、内置 **CRISPR 编辑效率（受 TIDE/ICE 启发的 NNLS + 稀疏重拟合反卷积）** 及 **全质粒 Nanopore / 多 Sanger 拼接** 统一入口视图 |
| `Views/Cloning/WholePlasmidVerifyPanelView.swift` | 全质粒 Nanopore (`.fasta` / `.fastq`) 环状 Origin 自动旋转对齐、SV/SNP/Indel 检测与多 Sanger 双向拼接 Contig (FASTA/FASTQ 导出) 面板 |
| `Views/Cloning/CRISPRDeconvolutionPanelView.swift` | 基于 `Accelerate vDSP` 受 TIDE/ICE 启发的 Lawson-Hanson NNLS + 稀疏重拟合 CRISPR 编辑池 Sanger `.ab1` 峰图反卷积面板（移码分布条形图、原始与 $R^2$ 校正版 Indel%/KO Score、HDR%、拟合优度 $R^2$ 与内置示例验证） |
| `Views/Mutagenesis/MutationView.swift` | 定点突变引物设计与交互式密码子/氨基酸点选突变视图 |
| `Views/Pool/PlasmidPoolView.swift` | 本地质粒池纯粹管理视图（支持 `.dna`/`.gb`/`.json`/`.jsonld` 批量建库、离线 FASTA 自动注释、`鉴定酶切` 诊断弹窗、多格式导出、特征/酶切位点检视与构建谱系树） |
| `Views/Pool/OnlineDatabaseFetchSheet.swift` | NCBI GenBank/RefSeq、Addgene ID、RCSB PDB/mmCIF、UniProt/AlphaFold 在线数据库直连拉取面板（含质粒库在线入库弹窗） |
| `Views/Pool/PlasmidAutoAnnotationSheet.swift` | 纯离线未知质粒 FASTA 自动注释工作台弹窗（基于 `Libraries.sqlite` 1,415 个元件，支持正反双链扫描、环形跨原点拼接、30%–90% 残留片段标记与一键写回质粒池） |
| `Views/CRISPR/SgRNADesignView.swift` | CRISPR sgRNA 离线文库检索、内嵌三源在线靶点对比、退火引物设计及内置 **HDR Knock-in 供体设计** 工作台视图 |
| `Views/CRISPR/HDRDonorPanelView.swift` | CRISPR Knock-in HDR 同源供体（ssODN / dsDNAPlasmid）设计、PAM/Seed 同义阻断突变、可选同义 RFLP 位点与 Out-Out PCR 分型引物子工作台 |
| `Views/RNAi/ShRNADesignView.swift` | shRNA 发夹结构离线 TRC 文库、内嵌 Broad GPP 在线克隆对比与引物设计视图 |
| `Views/Compare/TargetOnlineComparePanels.swift` | 嵌入式多源在线靶点对比辅助面板（`SgRNAOnlineComparePanel` 三源并发比对与 `ShRNABroadGPPComparePanel` Broad GPP Public Portal 比对） |
| `Views/Calculator/RestructureCalculatorView.swift` | 生物计算器工作台（含克隆与经典 0.03 pmol 摩尔比配液、DNA 换算、蛋白质换算与生理生化公式四大分页外壳） |
| `Views/Calculator/LabBioCalculatorsView.swift` | DNA 换算（dsDNA / ssDNA / Linear / OD260）、蛋白质换算（摩尔互算 / DNA 编码容量）与生理生化公式（摩尔配制 / C1V1=C2V2 稀释 / 温度转换）视图及原生矢量公式卡 |
| `Views/Tools/SequenceToolsView.swift` | 序列反向互补、GC 含量与 SantaLucia 2004 / Owczarzy 2008 近邻热力学 Tm 计算（透明切换 `asymmetricExcess` 与 `equimolar` 浓度口径），及五宿主 Kazusa 密码子优化统一切换视图 |
| `Views/Tools/CodonOptimizationPanelView.swift` | 五宿主 Kazusa + 精选 HEG 密码子优化（Human/Mouse/E. coli/Yeast/Insect）与合成商多约束避让面板（CAI、50 bp 滑窗 GC `Swift Charts`、酶切/同聚物/串联重复/Turner 2004 5' 发夹 DP 检测与送入单片段克隆） |
| `Views/BenchTools/PlateDesignerView.swift` | 微孔板（6～384 孔）可视化点选涂刷、随机种子排布、CSV/qPCR 导出及酶标仪定量拟合切换视图 |
| `Views/BenchTools/PlateReaderAssayView.swift` | 酶标仪定量与非线性曲线拟合工作台（8×12 矩阵解析配对、BCA 定量 + WB 上样配方、ELISA 4PL/5PL、IC50 Hill 与 CCK-8/MTT 活力 ANOVA 检验） |
| `Views/BenchTools/QPCRAnalysisView.swift` | qPCR $\Delta\Delta C_t$ 相对定量、标准曲线拟合、反应孔 QC 质控、RDML 导入/导出、8 项自动化 MIQE 合规子集检查表与 `Swift Charts` 显著性柱状图/热图视图 |
| `Views/BenchTools/WesternBlotView.swift` | Western Blot 16-bit 自动圈定、明场 Marker 混叠、Rolling-ball 背景扣除、可拖拽条带框、1D 峰剖面与内参归一化统计视图 |
| `Views/BenchTools/GelFigureEditorView.swift` | 凝胶电泳分子量回归拟合、Marker 标准品标尺与多模块（质粒酶切/单多片段克隆/入门克隆/片段删除/定点突变/自定义条带）虚拟电泳对照叠加视图；采用左栏三卡（标曲/预测/明细）与右栏画布单一职责分区、L/S 两档控件对齐、非写死宽度的响应式画布及 `.allowedDynamicRange(.standard)` 胶图 SDR 隔离 |
| `Views/BenchTools/ProteinWorkbenchView.swift` | 极简声明式窗口响应式蛋白质工作台：Canvas 极速与离线 **Mol* 3D 全原子视窗 (`MolstarWebView`)**、本地 `vina`/`smina`/`gnina`/`boltz` 对接与共折叠桥接、SPICE 五维指标、对齐 `DockFlowLab` 的 LIGSITE 共识融合盒与经验启发式 (`empirical_heuristic`) 突变 ΔΔG 扫描视图 |
| `Views/BenchTools/MolstarWebView.swift` | 基于内置离线 `molstar.js` + `molstar.css` + `molstar_host.html` 的 `WKWebView` 三维结构/复合物与非共价相互作用渲染桥接视图（零外网请求） |
| `Views/Order/OrderExportView.swift` | 商业引物/基因合成与测序订单（擎科 / 生工 / IDT / Twist / GenScript / Eurofins / BGI 及自定义 JSON 列映射）导出中心与引物批量写入 `.dna` 工具 |
| `Views/Settings/SettingsView.swift` | 四段式系统设置中心：① 参数与外观（macOS 14.0+ 跨版本兼容与 macOS 26/27 Liquid Glass 实时预览/强度滑块、多色/系统主题色阵与跟随系统设置按钮、HDR 动态高光及双引擎协同调度模式）② 侧边栏定制 ③ MCP 智能体服务 (23 工具) ④ 18 模块全局功能说明书 |

## 三、 核心算法与业务服务层 (`labworker/Sources/CloneStudioCore/`)

### 3.1 状态与视图模型 (`ViewModels/`)
- `ViewModels/AppState.swift`：全局响应式状态、侧边栏分组折叠/宽度持久化/搜索路由、macOS 全局 `NSGlassTintAmount` / `controlAccentColor` 跟随系统同步与 `UserDefaults` 偏好设置持久化中心。
- `ViewModels/CloningViewModels.swift`：入门克隆 (`EntryCloneViewModel`)、质粒特征分类器 (`PlasmidFeatureFilter`) 与单片段同源重组 (`SingleFragmentViewModel`) 核心状态机。
- `ViewModels/MultiFragmentViewModel.swift`：多片段无缝组装 (`MultiFragmentViewModel`，2–10 片段动态增减、供体特征截取与总阅读框核验) 状态机。
- `ViewModels/MutagenesisViewModel.swift`：定点突变 (`MutagenesisViewModel` 与 `MutagenesisResidueItem`，密码子/氨基酸交互点选与突变质粒导出) 状态机。
- `ViewModels/FragmentDeletionViewModel.swift`：质粒大片段删除/敲除 (`FragmentDeletionViewModel`，四模式删除边界定位与谱系记录) 状态机。
- `ViewModels/BenchCalculatorViewModels.swift`：克隆体系用量 (`CalculatorViewModel`)、生物科研换算工作台 (`BioCalculatorSuiteViewModel`) 与序列/SantaLucia $T_m$ 工具 (`SequenceToolViewModel`) 状态机。
- `ViewModels/SgRNADesignViewModel.swift` & `ShRNADesignViewModel.swift`：CRISPR sgRNA 与 RNAi shRNA 检索及引物生成 ViewModel。
- `ViewModels/CHOPCHOPCompareViewModel.swift` & `BroadGPPCompareViewModel.swift`：sgRNA 三源靶点对比（VBC-Score / UCSC CRISPOR / CHOPCHOP）与 shRNA Broad GPP Public Portal 在线对比 ViewModel。
- `ViewModels/OrderExportViewModel.swift`：商业合成与测序订购单导出 ViewModel。

### 3.2 纯数学几何与排版引擎 (`Geometry/`)
- `Geometry/SequenceRowLayout.swift`：标准遗传密码翻译器 `CodonTranslator`、确定性视图标识 `DeterministicUUID`、微观序列焦点窗口 `MicroscopicSequenceWindow` 与行内防碰撞排版解算器 `SequenceRowLayout`。
- `Geometry/CircularOVELayout.swift`：环形极角映射与 OVE 同心圆多轨防重叠解算器。
- `Geometry/CircularGeometry.swift`：极坐标/笛卡尔坐标转换与 SnapGene/OVE 双栏外圈标签垂直松弛防碰撞算法。

### 3.3 算法引擎 (`Engine/`)
- `Engine/HomologyArmDesigner.swift`：同源重组、多片段拼接、定点突变与大片段敲除引物设计核心引擎。
- `Engine/TmCalculator.swift`：SantaLucia & Hicks (2004) / Owczarzy (2004/2008) 最近邻热力学模型解链温度（Tm）与 GC 含量计算器（支持 `asymmetricExcess` SnapGene 默认与 `equimolar` $C_T/4$ 口径）。
- `Engine/PrimerQualityEngine.swift`：自包含 SantaLucia & Hicks (2004) Zuker–Stiegler DP 寡核苷酸二级结构（发夹 `calcHairpin`、自二聚体 `calcHomodimer`、异二聚体 `calcDimer`）热力学 $\Delta G$ / $T_m$ 解算（相对排序与 `primer3-py` 一致）、$\text{Mg}^{2+}$/dNTP 二价盐校正、风险分级与 ASCII 碱基配对示意图渲染引擎。
- `Engine/SangerAlignmentEngine.swift`：原生 Applied Biosystems ABIF (`.ab1` / `.abi`) 四色荧光毛细管电泳峰图解析、Phred 质量窗口修剪、杂合双峰检测与环状质粒双向带状 DP 比对验证引擎。
- `Engine/SangerBatchEngine.swift`：Sanger 批量测序验证与克隆分组合并看板引擎（三级参考质粒自动匹配、正则引物后缀剥离、正反向双端环状覆盖并集计算、并发限流 `withTaskGroup` 与 `batch_summary.csv` + `.run.json` 溯源导出）。
- `Engine/CRISPRDeconvolutionEngine.swift`：受 TIDE/ICE 启发的 Sanger 编辑池四色荧光峰值矩阵反卷积引擎（基于 Apple 原生 Accelerate `vDSP` 实现 Lawson-Hanson Active-Set NNLS + `<1%` 稀疏重拟合，非精确 ICE LASSO；双报原始与 $R^2$ 校正版 Indel%/KO Score、HDR% 与拟合优度 $R^2$）。
- `Engine/PlasmidAnnotationEngine.swift`：纯本地离线未知质粒 FASTA 自动注释引擎（读取 `Libraries.sqlite` 中 `plasmid_features` 元件库，支持正反双链扫描、环形质粒跨零点 Origin 拼接匹配、30%–90% 残留片段 Fragment 标记、6 框无空位蛋白种子预筛及 `SnapGeneFeature` 转换）。
- `Engine/GoldenGateEngine.swift`：Type IIS Golden Gate 组装引擎（`BsaI` / `BsmBI` / `BbsI` / `SapI`；`Esp3I` 近似借用 `BsmBI-v2` S2 矩阵），基于 `Libraries.sqlite` Pryor 2020 NEB T4 实测保真度矩阵与受 NEB DAD 启发的贪心 + 1-Swap + 确定性模拟退火启发式实现 2–6 片段接头规划与编码区同义密码子内源位点抹除 (Domestication)。
- `Engine/DiagnosticDigestEngine.swift`：正/阴性克隆最佳鉴定酶推荐引擎，遍历可用单/双内切酶组合并筛选 0.8%–2.0% 琼脂糖凝胶上条带数为 2–4 条且迁移位移与分辨率差异最显著的 Top 3 方案。
- `Engine/HDRDonorEngine.swift`：CRISPR Knock-in HDR Donor 自动设计引擎（生成 Richardson 36/91 切点锚定 ssODN 或 dsDNA 质粒同源臂模板，自动识别 CDS 编码区并利用密码子简并性引入同义 PAM/Seed 阻断突变防 Cas9 二次切割且保证氨基酸 100% 守恒，支持可选同义 RFLP 位点构建/消除及同源臂外侧 Out-Out PCR 分型引物自动生成）。
- `Engine/DualEngineCoordinator.swift`：本地离线引擎与在线 API 双引擎智能协同调度器。
- `Engine/CRISPRDesigner.swift` & `SgRNAScoringEngine.swift`：sgRNA 引物构建与本地序列启发式预筛引擎（GC、二级结构、Poly-T 与位置特征，不含全基因组脱靶与机器学习模型）。
- `Engine/ShRNADesigner.swift` & `ShRNAScoringEngine.swift`：shRNA 发夹引物构建与本地序列启发式预筛引擎。
- `Engine/DNAMolarCalculator.swift`：重组体系 DNA 最适投入量（ng / pmol）与经典 0.03 pmol 载体-片段摩尔比连接计算引擎。
- `Engine/LabBioCalculatorsEngine.swift`：生物科研全能换算内核（dsDNA/ssDNA/Linear DNA/OD260 核酸定量、蛋白质摩尔互算与 DNA 编码容量、摩尔溶液配制、$C_1V_1=C_2V_2$ 稀释度与 °F/°C/K 温标转换及自适应精度格式化）。
- `Engine/PlateLayoutEngine.swift`：微孔板确定性随机排布（Mulberry32）、正交连通冲突核验、CSV/TSV 样品解析导出及全局微孔板共享状态中心 `PlateLayoutStore`。
- `Engine/PlateReaderAssayEngine.swift`：酶标仪 8×12 矩阵解析、`PlateLayoutStore` 同步配对、BCA 线性/二次拟合与 WB 上样体积配方、多起点 Levenberg-Marquardt 4PL/5PL/IC50 非线性回归，及 CCK-8 Welch/Holm + 单因素方差分析 (One-Way ANOVA) 引擎。
- `Engine/QPCRAnalysisEngine.swift`：qPCR $\Delta\Delta C_t$ 相对定量、多内参几何平均、标准曲线最小二乘回归、反应孔 QC 质控与 Welch's t-test 显著性检验引擎（委托仪器格式自动识别）。
- `Engine/QPCRInstrumentAndRDMLEngine.swift`：Thermo QuantStudio/StepOne、Bio-Rad CFX Maestro、Roche LightCycler 480 与 Agilent MxPro/AriaMx 导表自动嗅探解析，`.rdml` ZIP/XML 双向读写，及 8 项自动化 MIQE 合规子集评估与 Markdown 报告引擎。
- `Engine/CodonOptimizationEngine.swift`：五宿主 Kazusa 密码子表 + 精选 HEG 覆盖 CAI 计算、IUPAC 酶切与定制基序屏蔽、50 bp 滑窗 GC 剖面、同聚物/串联重复扫雷、Turner 2004 5'-mRNA Zuker–Stiegler 发夹 DP 优化与多轮确定性密码子约束求解引擎。
- `Engine/PlasmidSequencingAssemblyEngine.swift`：FASTQ/FASTA (Phred+33) 解析、多条 Sanger 读段 Phred 加权参考拼接 Contig（双链覆盖、Consensus FASTA/FASTQ 导出）及全质粒 Nanopore k-mer 环状 Origin 自动旋转与 SNP/Indel/SV（倒位、串联重复、大片段缺失/插入）检测引擎。
- `Engine/SequenceFormatEngine.swift`：纯 Swift 双向 GenBank (`.gb`/`.gbk`) 解析导出、OpenCloning JSON 图结构与 SBOL3 JSON-LD 双向格式互转引擎。
- `Engine/BioImageProcessor.swift`：生物图像底层处理引擎（RGBA/灰度平面提取、高斯滤波、Otsu 大津法分割、积分图自适应局部均值二值化、形态学开闭运算、一维灰度投影峰值检测、OME-TIFF 物理像素尺寸解析及 WB/凝胶实验示范图生成器）。
- `Engine/WesternBlotEngine.swift`：融合 `WBStudio` 的 16-bit 无损读取、显影增强、同批次曝光配对、有效膜条定位（Active Strip ROI）、Rolling-ball 背景扣除、高斯加权剖面四边收紧框、内参归一化与分组 Welch's t 检验双引擎。
- `Engine/GelAnalysisEngine.swift`：凝胶电泳泳道/条带寻峰、Marker 对数分子量回归拟合（$\log_{10}(\text{size}) = a\cdot y + b$）与 PCHIP 单调样条插值、多模块虚拟电泳预测泳道生成、多泳道不重叠排布、Marker 切换自动重算及 `AnalysisRun` v2 (`.run.json` + 质粒关联索引) 溯源导出引擎。
- `Engine/HomologousPCRGelSimulator.swift`：质粒片段同源重组 PCR 扩增琼脂糖凝胶电泳经验 Logistic 示意预览引擎（`0.8%–2.0%` 未标定孔径筛分经验曲线、单片段/多片段/片段删除/入门克隆扩增子推演、自动 DNA Marker 匹配与条带共迁移分辨率告警）。
- `Engine/ProteinBiophysicsEngine.swift`：蛋白质理化性质（分子量、等电点 pI、消光系数、GRAVY 疏水剖面、不稳定指数；不含 N-end rule 半衰期）、PDB 与完整 `mmCIF` (`_atom_site`) 三维结构解析（first_model、altLoc/H/水过滤与配体共识）、Ramachandran 二面角、Cα 接触图、结合口袋探测与明确标注 `empirical_heuristic` 的点突变 ΔΔG 经验初筛引擎（非 FoldX/Rosetta）。
- `Engine/ProteinDockingBridgeEngine.swift`：本地 `vina` / `smina` / `gnina` / `boltz` / `obabel` CLI 动态探测、`PDBQT -> PDB` 清洗转换、多 Pose 对接结果与 CNN 打分解析、本地分子对接与 Boltz YAML/Confidence 执行桥接引擎。
- `Engine/OrderTemplateEngine.swift`：IDT Bulk / Twist Bioscience / GenScript / Eurofins / BGI 国际合成批量模板预设、名称合规性清洗、`CustomOrderTemplateSpec` 自定义 JSON 列映射与持久化存储引擎。

### 3.4 领域模型 (`Models/`)
- `Models/BioSequence.swift`：DNA 序列清洗、互补链、反向互补与 GC% 基础工具。
- `Models/PrimerItem.swift`：引物数据结构（区分 5' 同源臂/接头与 3' 特异退火序列）及成对命名提取器。
- `Models/RestrictionEnzyme.swift`：限制性内切酶数据库、Type IIS (`BsaI` / `BsmBI` / `BbsI` / `SapI`) 外切规范与双链切点扫描器及 NEB/常用酶预设组。
- `Models/ConstructHistory.swift`：质粒构建谱系树节点与特征偏移模型。
- `Models/CloneStudioIconProvider.swift`：动态深浅色应用图标渲染器与右上角状态栏弹窗视图 `CloneStudioStatusBarPopoverView`。
- `Models/GenomicTarget.swift`、`TargetScore.swift`、`CHOPCHOPResult.swift`、`BroadGPPResult.swift`、`OrderFormProfile.swift`：多源基因组靶点（`hg38` / `mm39` / `mm10` / `Mus_musculus_GRCm39` / NCBI Taxon）、sgRNA 三源共识合并模型、Broad GPP TRC shRNA 克隆与评分数据模型。
- `Models/PlateLayoutModels.swift`：6～384 孔板几何规格、孔位分配模型、排布规则与科研分组调色板定义。
- `Models/AnalysisRun.swift`：科学分析可复现溯源记录模型（`schemaVersion = 2`、`AnyCodableValue`、CryptoKit `SHA256` 文件指纹、`ManualEdit` 手动编辑记录、`Exclusion` 剔除记录、`linkedPlasmidIDs` 关联质粒 ID 列表与 `.run.json` 伴随文件写入器 + `AnalysisRunIndexStore` 跨模块索引）。
- `Models/AppLocalization.swift`：全应用简体中文 / 学术英文双语本地化调度中心（`AppLanguage`、`EnvironmentValues.appLanguage`、线程安全 `L10n.t(...)` / `L10n.tr(...)` 引擎）。

### 3.5 基础服务 (`Services/`)
- `Services/WorkspaceSessionManager.swift`：全模块工作区进度自动保存、异常退出看门狗保护恢复与 Finder 打开文件路由（支持 `.dna`/`.ab1`/`.abi`/`.seq`/`.fasta`/`.fastq`/`.gb`/`.pdb`/`.cif`/`.rdml`/`.json`/`.jsonld`）。
- `Services/PlasmidPoolManager.swift`：本地 `.dna` / `.gb` / OpenCloning JSON / SBOL3 质粒池持久化管理、目录扫描导入与在线数据库入库服务。
- `Services/BioDatabaseFetchService.swift`：NCBI GenBank/RefSeq、Addgene ID、RCSB PDB/mmCIF、UniProt 与 AlphaFold DB 的原生 `URLSession` 在线拉取与自动注释服务。
- `Services/SnapGeneService.swift`：调用 `snapgene_bridge.py` 解析 `.dna` 质粒特征/引物、注入引物及生成重组质粒 `.dna` 文件。
- `Services/ExcelOrderExporter.swift`：调用 `export_order.py` 将引物池、基因合成条目与测序样品灌装导出为擎科/生工、IDT/Twist/GenScript/Eurofins/BGI 或自定义 JSON 列映射的 `.xlsx` / `.csv` 订购表。
- `Services/GenomicLibraryService.swift`：基于 SQLite3 高速检索 `Libraries.sqlite` 中的人源（hg38）/鼠源（mm39）sgRNA 与 shRNA 靶点。
- `Services/CHOPCHOPService.swift`、`BroadGPPService.swift` & `CloneOnlineAPIClient.swift`：sgRNA 三源并发检索服务（CHOPCHOP + VBC-Score + UCSC CRISPOR）、Broad GPP Public Portal TRC shRNA 检索服务与在线克隆引物设计客户端。
- `Services/CloneStudioResourceLocator.swift`：兼容 `.app` Bundle 与 SwiftPM 命令行模式的资源路径定位器。

### 3.6 打包资源 (`Resources/`)
- 图标资源：`AppIcon.icns`、`AppIcon_Light.icns`、`AppIcon_Dark.icns`、`AppIcon_1024.png`、`AppIcon_Light_1024.png`、`AppIcon_Dark_1024.png`、`StatusBarIcon.png`、`StatusBarIcon@2x.png`。
- 数据库与配置：`Libraries.sqlite`（离线基因组 `sgrna`/`shrna` 靶点库、**1,415** 个真实公共质粒元件 `plasmid_features` 特征库及 `neb_t4_overhang_stats`/`neb_t4_ligase_fidelity` 连接保真度矩阵）、`select.json`、`en_translations.json`（全应用生命科学/分子生物学学术英文映射词典）。
- Python 桥接脚本：`snapgene_bridge.py`、`export_order.py`、`chopchop_query.py`、`clonestudio_mcp_server.py`（MCP 20261216 标准协议服务端，暴露 23 项工具含 `deconvolute_crispr_sanger`、`auto_annotate_sequence`、`design_golden_gate_assembly`、`design_hdr_donor` 四大高阶复合引擎，带严格 Pydantic / TypedDict 与 JSON `inputSchema`/`outputSchema` 校验）。
- 离线 3D 渲染静态资源：`molstar.js`、`molstar.css`（Mol* Viewer v5.13.1，MIT 许可）、`molstar_host.html`（无外网依赖本地 `WKWebView` 宿主页）。
- 商业订购表母版：`擎科引物合成订购表.xlsx`、`擎科测序订购表专属电子订单.xlsx`、`生工DNA测序订购表.xlsx`、`DNA测序订购表_V9(1).xlsx`。

## 四、 命令行自检与测试 (`labworker/Tests/`)
- `Tests/CloneStudioVerify/main.swift`：`CloneStudioVerify` 靶点入口，用于对引物设计、Tm 计算、`.dna` 解析、几何排版与实验台算法（含 `Samples/WB/gapdh_*.tif` 真实 16-bit 样本）执行回归校验。
- `Tests/vectors/*.json`：Swift (`CloneStudioCore`) 与 Python (`clonestudio_mcp_server.py`) 跨语言共享黄金测试向量集（`tm_santalucia.json`、`reverse_complement.json`、`primer_thermo_dg.json`、`protein_pi_ddg.json`、`qpcr_ddct.json`、`holm_adjust.json`、`crispr_deconv_golden.json`、`plasmid_auto_annotation.json`、`golden_gate_and_digest.json`、`crispr_hdr_donor.json`）。
- `Tests/vectors/run_python_vectors.py`：Python 端共享测试向量执行器与防篡改校验脚本（支持 `--tamper-check`）。
- `Tests/vectors/generate/generate_vectors.py`：基于独立解析公式 / 文献真值与跨语言一致性规范维护共享测试向量 JSON（保留 `oracle` 元数据与全量用例）的离线生成脚本。
