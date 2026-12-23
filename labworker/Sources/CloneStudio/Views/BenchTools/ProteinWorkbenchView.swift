import SwiftUI
import AppKit
import Charts
import UniformTypeIdentifiers
import CloneStudioCore

// MARK: - 极简声明式窗口响应式蛋白质工作台视图 (SPICE + LIGSITE P-S-P 口袋 + Vina 对接盒)

public struct ProteinWorkbenchView: View {
    @ObservedObject private var appState = AppState.shared
    @ObservedObject private var plasmidPool = PlasmidPoolManager.shared

    @State private var selectedPresetID: String = ProteinBiophysicsEngine.builtinExamples[0].id
    @State private var rawSequence: String = ProteinBiophysicsEngine.builtinExamples[0].sequence
    @State private var importedPDBText: String? = nil
    @State private var env: ProteinEnvironmentParams = ProteinEnvironmentParams()

    // 极简折叠抽屉：默认收起序列编辑框与环境滑块，保持首屏清爽
    @State private var isShowingSourceEditor: Bool = false

    // 3D 视口旋转、缩放与着色模式（无画布遮挡浮层）
    @State private var yawAngle: Double = 0.45
    @State private var pitchAngle: Double = 0.25
    @State private var lastYaw: Double = 0.45
    @State private var lastPitch: Double = 0.25
    @State private var zoomScale: Double = 1.0
    @State private var colorSchemeMode: StructureColorMode = .plddt
    @State private var showContactLines: Bool = true
    @State private var showPocketHighlight: Bool = true
    @State private var focusPocketOnly: Bool = false
    @State private var showDockingBoxWireframe: Bool = true
    @State private var selectedResidueIndex: Int? = nil

    // 精简为 4 个短标签，消除窄窗口分段控件挤压
    @State private var analysisTab: ProteinAnalysisTab = .dockingBox
    @State private var mutantInputText: String = "R82H\nR155Q\nR180H\nV50A + Y127C"
    @State private var showOnlineFetchSheet: Bool = false
    @State private var onlineSourceNote: String? = nil

    // 离线 Mol* 3D 视窗与本地计算桥接 (Vina / Smina / Gnina / Boltz)
    @State private var viewerMode: StructureViewerMode = .nativeCanvas
    @State private var molstarStyle: MolstarRenderStyle = .cartoon
    @State private var molstarColorMode: MolstarColorPreset = .plddt
    @State private var molstarShowInteractions: Bool = true
    @State private var molstarShowControls: Bool = false
    @State private var molstarResetTrigger: Int = 0
    @State private var molstarStatusNote: String? = nil
    @State private var isMolstarRendering: Bool = false

    @State private var detectedTools: [ProteinDockingBridgeEngine.DetectedCLITool] = []
    @State private var selectedDockingTool: ProteinDockingBridgeEngine.LocalComputeToolKind = .vina
    @State private var ligandSMILESInput: String = ""
    @State private var selectedLigandFileURL: URL? = nil
    @State private var customPathTextByTool: [String: String] = [:]
    @State private var isShowingCustomToolPaths: Bool = false
    @State private var isRunningLocalCompute: Bool = false
    @State private var dockingResult: ProteinDockingBridgeEngine.DockingExecutionResult? = nil
    @State private var importedDockingPoses: [ProteinDockingBridgeEngine.DockingPose] = []
    @State private var selectedPoseIndex: Int? = nil
    @State private var boltzSummary: ProteinDockingBridgeEngine.BoltzConfidenceSummary? = nil
    @State private var localComputeError: String? = nil
    @State private var isPoseAutoPlaying: Bool = false
    @State private var poseAutoPlayTask: Task<Void, Never>? = nil

    @State private var cachedReport: ProteinBiophysicsReport
    @State private var cachedMutants: [ProteinMutantEvaluation]

    public enum StructureViewerMode: String, CaseIterable, Identifiable, Hashable {
        case nativeCanvas = "Native Canvas (极速)"
        case molstar3D = "Mol* 3D (离线)"

        public var id: String { rawValue }
    }

    public enum StructureColorMode: String, CaseIterable, Identifiable {
        case plddt = "plddt"
        case secondary = "secondary"
        case hydropathy = "hydropathy"
        case pocket = "pocket"

        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .plddt:      return "pLDDT"
            case .secondary:  return "二级结构"
            case .hydropathy: return "疏水性"
            case .pocket:     return "结合口袋"
            }
        }
    }

    public enum ProteinAnalysisTab: String, CaseIterable, Identifiable {
        case dockingBox = "dockingBox"
        case ramachandran = "ramachandran"
        case contactAndHydro = "contactAndHydro"
        case mutants = "mutants"

        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .dockingBox:      return "口袋与对接盒"
            case .ramachandran:    return "拉氏构象图"
            case .contactAndHydro: return "接触与疏水"
            case .mutants:         return "点突变 ΔΔG"
            }
        }
    }

    public init() {
        let initialEnv = ProteinEnvironmentParams()
        let initialSeq = ProteinBiophysicsEngine.builtinExamples[0].sequence
        let initialReport = ProteinBiophysicsEngine.analyzeProtein(
            sequence: initialSeq,
            pdbText: nil,
            env: initialEnv
        )
        let initialMutants = ProteinBiophysicsEngine.evaluateMutantsBatch(
            wildTypeSequence: initialReport.sequence,
            mutationSpecs: ["R82H", "R155Q", "R180H", "V50A + Y127C"],
            env: initialEnv,
            residues3D: initialReport.isSyntheticTeachingModel ? nil : initialReport.residues
        )
        _cachedReport = State(initialValue: initialReport)
        _cachedMutants = State(initialValue: initialMutants)
    }

    private var report: ProteinBiophysicsReport {
        cachedReport
    }

    private var mutantResults: [ProteinMutantEvaluation] {
        cachedMutants
    }

    private func recomputeProteinReport() {
        let nextReport = ProteinBiophysicsEngine.analyzeProtein(
            sequence: rawSequence,
            pdbText: importedPDBText,
            env: env
        )
        cachedReport = nextReport
        if analysisTab == .mutants {
            recomputeMutants(wildTypeSequence: nextReport.sequence, residues3D: nextReport.isSyntheticTeachingModel ? nil : nextReport.residues)
        }
    }

    private func recomputeMutants(wildTypeSequence: String? = nil, residues3D: [ProteinResidue3D]? = nil) {
        let lines = mutantInputText.components(separatedBy: .newlines)
        let effective3D = residues3D ?? (cachedReport.isSyntheticTeachingModel ? nil : cachedReport.residues)
        cachedMutants = ProteinBiophysicsEngine.evaluateMutantsBatch(
            wildTypeSequence: wildTypeSequence ?? cachedReport.sequence,
            mutationSpecs: lines,
            env: env,
            residues3D: effective3D
        )
    }

    public var body: some View {
        let currentReport = report
        StudioPageLayout(
            title: "蛋白工作台",
            toolbar: [
                .action(title: "导入", icon: "folder.badge.plus", help: "导入 PDB / mmCIF (.cif) / FASTA 文件", action: importStructureOrSequenceFile),
                .action(title: "在线拉取", icon: "arrow.down.circle", tint: .indigo, help: "通过 RCSB PDB / AlphaFold DB / UniProt ID 一键拉取三维结构或序列") {
                    showOnlineFetchSheet = true
                },
                .action(title: "Vina", icon: "cube.box.fill", tint: .orange, help: "复制 AutoDock Vina 结合口袋对接盒参数") {
                    copyVinaConfig(report: currentReport)
                },
                .action(title: "HTML", icon: "doc.richtext", tint: .teal, help: "导出离线 HTML 生物物理分析报告") {
                    exportHTMLReport(report: currentReport)
                },
                .action(title: "PDB", icon: "square.and.arrow.up", tint: .green, help: "导出带 B-factor 质控信息的 PDB 结构文件") {
                    exportPDBFile(report: currentReport)
                }
            ]
        ) {
            // 1. 极简样本切换与按需展开的序列/环境参数抽屉
            compactPresetAndSourceBar(report: currentReport)

            // 2. 声明式窗口响应式主工作区：宽屏左右双栏，窄屏 (<860pt) 自动切换为上下堆叠
            StudioResponsiveSplitLayout(breakpoint: 860, spacing: 14, leftRatio: 0.50) {
                VStack(spacing: 14) {
                    structure3DViewerCard(report: currentReport)
                    spiceQualityMetricsCard(report: currentReport)
                }

                VStack(spacing: 14) {
                    biophysicsSummaryCard(report: currentReport)
                    analysisChartsCard(report: currentReport)
                }
            }
        }
        .sheet(isPresented: $showOnlineFetchSheet) {
            ProteinOnlineFetchSheet { res in
                applyFetchedProteinResult(res)
            }
        }
        .onAppear {
            env.ph = appState.defaultProteinPH
            env.temperatureK = appState.defaultProteinTempK
            consumePendingFinderProteinFileIfNeeded()
            recomputeProteinReport()
            refreshDetectedCLITools()
        }
        .onDisappear {
            poseAutoPlayTask?.cancel()
            poseAutoPlayTask = nil
            isPoseAutoPlaying = false
        }
        .onChange(of: rawSequence) { _, _ in
            recomputeProteinReport()
        }
        .onChange(of: importedPDBText) { _, _ in
            recomputeProteinReport()
        }
        .onChange(of: env) { _, _ in
            recomputeProteinReport()
        }
        .onChange(of: mutantInputText) { _, _ in
            if analysisTab == .mutants {
                recomputeMutants()
            }
        }
        .onChange(of: analysisTab) { _, newTab in
            if newTab == .mutants {
                recomputeMutants()
            }
        }
        .onChange(of: appState.pendingFinderOpenedFileURL) { _, _ in
            consumePendingFinderProteinFileIfNeeded()
        }
        .onChange(of: appState.defaultProteinPH) { _, newPH in
            env.ph = newPH
        }
        .onChange(of: appState.defaultProteinTempK) { _, newT in
            env.temperatureK = newT
        }
        .onChange(of: appState.appLanguage) { _, _ in
            recomputeProteinReport()
        }
    }

    private func consumePendingFinderProteinFileIfNeeded() {
        guard let url = appState.pendingFinderOpenedFileURL,
              let content = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .ascii)) else { return }
        let ext = url.pathExtension.lowercased()
        guard ["pdb", "cif", "ent", "fa", "fasta", "seq", "txt"].contains(ext) else { return }
        appState.pendingFinderOpenedFileURL = nil
        if ["pdb", "cif", "ent"].contains(ext) || content.contains("ATOM  ") || ProteinBiophysicsEngine.isMMCIFFormat(content) {
            importedPDBText = content
            let parsed = ProteinBiophysicsEngine.parsePDBResidues(content)
            if !parsed.isEmpty {
                rawSequence = parsed.map(\.oneLetter).joined()
            }
            onlineSourceNote = ProteinBiophysicsEngine.isMMCIFFormat(content) ? "本地 mmCIF (.cif)" : nil
        } else {
            importedPDBText = nil
            onlineSourceNote = nil
            rawSequence = ProteinBiophysicsEngine.cleanProteinSequence(content)
        }
    }

    // MARK: - 1. 极简样本切换条 + 按需展开的序列/环境抽屉

    private func compactPresetAndSourceBar(report currentReport: ProteinBiophysicsReport) -> some View {
        StudioCard(title: "样本选择与生理环境参数") {
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 4) {
                StudioMetricBadge(
                    label: "",
                    value: "\(currentReport.length) aa · \(String(format: "%.1f kDa", currentReport.molecularWeightDa / 1000.0))",
                    color: .blue
                )
                StudioMetricBadge(
                    label: "pI / Q",
                    value: "\(String(format: "%.2f", currentReport.isoelectricPoint)) / \(String(format: "%.1f", currentReport.compositeQScore))",
                    color: .teal
                )
                StudioMetricBadge(
                    label: L10n.t("坐标源"),
                    value: onlineSourceNote.map { L10n.t($0) } ?? (importedPDBText != nil ? L10n.t("外部 PDB / mmCIF") : L10n.tr("教学示意骨架 (无 3D PDB)", "Synthetic Teaching Trace (No 3D PDB)")),
                    color: importedPDBText != nil ? .green : .teal
                )
                StudioCompactPillButton(
                    title: isShowingSourceEditor ? L10n.t("收起配置") : L10n.tr("编辑序列 (pH \(String(format: "%.1f", env.ph)) · \(String(format: "%.0fK", env.temperatureK)))", "Edit Sequence (pH \(String(format: "%.1f", env.ph)) · \(String(format: "%.0fK", env.temperatureK)))"),
                    icon: isShowingSourceEditor ? "chevron.up.circle.fill" : "slider.horizontal.3",
                    tint: .accentColor,
                    isSelected: isShowingSourceEditor
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isShowingSourceEditor.toggle()
                    }
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                    ForEach(ProteinBiophysicsEngine.builtinExamples) { ex in
                        let isSel = (selectedPresetID == ex.id && importedPDBText == nil)
                        StudioCompactPillButton(
                            title: ex.name,
                            icon: "atom",
                            isProminent: isSel
                        ) {
                            selectedPresetID = ex.id
                            importedPDBText = nil
                            rawSequence = ex.sequence
                        }
                    }

                    if !plasmidPool.items.isEmpty {
                        StudioMenuPillButton(
                            title: "质粒池 CDS 导入",
                            icon: "tray.2.fill",
                            tint: .purple,
                            compact: true,
                            help: "从质粒池选区 CDS 翻译导入蛋白序列"
                        ) {
                            ForEach(plasmidPool.items) { item in
                                ForEach(item.cdsAndGeneFeatures) { feat in
                                    Button("\(item.name) → \(feat.name)") {
                                        loadCDSFromPlasmid(item: item, feature: feat)
                                    }
                                }
                            }
                        }
                    }
                }

                if isShowingSourceEditor {
                    VStack(alignment: .leading, spacing: 8) {
                        TextEditor(text: $rawSequence)
                            .font(.system(size: 12, weight: .regular))
                            .scrollContentBackground(.hidden)
                            .padding(6)
                            .frame(height: 58)
                            .background(Color(NSColor.textBackgroundColor).opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                            )

                        StudioFlowLayout(horizontalSpacing: 16, verticalSpacing: 8) {
                            HStack(spacing: 6) {
                                Text(L10n.t("溶液 pH"))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.secondary)
                                Slider(value: $env.ph, in: 4.0...10.0, step: 0.2)
                                    .frame(width: 95)
                                Text(String(format: "%.1f", env.ph))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                                    .frame(width: 32, alignment: .trailing)
                            }

                            HStack(spacing: 6) {
                                Text(L10n.t("温度 (K)"))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.secondary)
                                Slider(value: $env.temperatureK, in: 275.0...350.0, step: 5.0)
                                    .frame(width: 95)
                                Text(String(format: "%.0f K", env.temperatureK))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                                    .frame(width: 44, alignment: .trailing)
                            }

                            HStack(spacing: 6) {
                                Text(L10n.t("离子强度"))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.secondary)
                                Slider(value: $env.ionicStrengthM, in: 0.0...1.0, step: 0.05)
                                    .frame(width: 85)
                                Text(String(format: "%.2f M · κ⁻¹ %.1f Å", env.ionicStrengthM, currentReport.debyeLengthA))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                            }

                            StudioMenuPicker(
                                selection: $env.pkaScale,
                                options: ProteinPKaScale.allCases.map {
                                    StudioMenuPickerOption(value: $0, title: $0.displayTitle)
                                },
                                prefix: "pKa",
                                icon: "scalemass",
                                tint: .teal,
                                compact: true
                            )
                        }
                    }
                    .transition(.opacity)
                }
            }
        }
    }

    private var activeDockingPoses: [ProteinDockingBridgeEngine.DockingPose] {
        dockingResult?.poses.isEmpty == false ? (dockingResult?.poses ?? []) : importedDockingPoses
    }

    private var selectedPose: ProteinDockingBridgeEngine.DockingPose? {
        guard let idx = selectedPoseIndex else { return nil }
        return activeDockingPoses.first(where: { $0.modeIndex == idx })
    }

    private func buildMolstarPayload(report: ProteinBiophysicsReport) -> MolstarRenderPayload {
        let isCIF = importedPDBText.map { ProteinBiophysicsEngine.isMMCIFFormat($0) } ?? false
        let receptorText = importedPDBText ?? ProteinBiophysicsEngine.exportPDB(report: report)
        let receptorFormat = isCIF ? "mmcif" : "pdb"
        let receptorLabel = onlineSourceNote ?? (importedPDBText != nil ? "Imported_Structure" : "SPICE_Model")
        let ligData: String?
        let ligFmt: String?
        let ligLabel: String?
        if let pose = selectedPose {
            let usePDB = !pose.pdbBlock.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ligData = usePDB ? pose.pdbBlock : pose.pdbqtBlock
            ligFmt = usePDB ? "pdb" : "sdf"
            ligLabel = "Pose_\(pose.modeIndex)_dG_\(String(format: "%.2f", pose.affinityKcalMol))"
        } else {
            ligData = nil
            ligFmt = nil
            ligLabel = nil
        }
        return MolstarRenderPayload(
            receptorData: receptorText,
            receptorFormat: receptorFormat,
            receptorLabel: receptorLabel,
            ligandData: ligData,
            ligandFormat: ligFmt,
            ligandLabel: ligLabel,
            style: molstarStyle,
            colorMode: molstarColorMode,
            showInteractions: molstarShowInteractions,
            showControls: molstarShowControls,
            darkBackground: !appState.isLightAppearance
        )
    }

    // MARK: - 2. 无浮层遮挡的三维视窗 (Native Canvas / 离线 Mol* 3D 双模式)

    private func structure3DViewerCard(report: ProteinBiophysicsReport) -> some View {
        StudioCard(title: viewerMode == .nativeCanvas ? "三维 Cα 骨架与 Vina 对接盒视窗" : "Mol* 全原子 3D 与对接构象视窗 (离线)") {
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 4) {
                StudioSegmentedPicker(
                    selection: $viewerMode,
                    options: [
                        StudioSegmentedOption(value: StructureViewerMode.nativeCanvas, title: "Canvas 极速", tint: .blue),
                        StudioSegmentedOption(value: StructureViewerMode.molstar3D, title: "Mol* 3D (离线)", tint: .indigo)
                    ]
                )
                if viewerMode == .nativeCanvas {
                    StudioSegmentedPicker(
                        selection: $colorSchemeMode,
                        options: StructureColorMode.allCases.map { mode in
                            let label: String
                            if mode == .plddt {
                                switch report.temperatureFactorMetric {
                                case .bFactor: label = "B-factor"
                                case .syntheticHeuristic: label = L10n.tr("示意分值", "Synthetic")
                                case .pLDDT: label = "pLDDT"
                                }
                            } else {
                                label = mode.title
                            }
                            return StudioSegmentedOption(value: mode, title: label, tint: .blue)
                        }
                    )
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                if viewerMode == .nativeCanvas {
                    // 响应式控制栏：脱离 3D 画布，窄窗自动换行，不遮挡三维结构
                    StudioFlowLayout(horizontalSpacing: 10, verticalSpacing: 6) {
                        Toggle(L10n.t("聚焦口袋"), isOn: $focusPocketOnly)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))
                        Toggle(L10n.t("Vina 对接盒"), isOn: $showDockingBoxWireframe)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))
                        Toggle(L10n.t("接触虚线"), isOn: $showContactLines)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))
                        Toggle(L10n.t("口袋光晕"), isOn: $showPocketHighlight)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))

                        HStack(spacing: 4) {
                            Text(L10n.t("缩放"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Slider(value: $zoomScale, in: 0.65...2.2)
                                .frame(width: 72)
                        }

                        StudioCompactPillButton(title: "重置视角", icon: "arrow.counterclockwise") {
                            yawAngle = 0.45
                            pitchAngle = 0.25
                            lastYaw = 0.45
                            lastPitch = 0.25
                            zoomScale = 1.0
                        }
                    }

                    // 纯净 3D 画布（无右下角黑色胶囊浮层遮挡）
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.07, green: 0.09, blue: 0.14),
                                        Color(red: 0.11, green: 0.14, blue: 0.21)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )

                        Canvas { ctx, size in
                            drawProtein3DScene(
                                ctx: &ctx,
                                size: size,
                                report: report
                            )
                        }
                        .gesture(
                            DragGesture(minimumDistance: 2)
                                .onChanged { val in
                                    yawAngle = lastYaw + Double(val.translation.width) * 0.012
                                    pitchAngle = max(-1.45, min(1.45, lastPitch + Double(val.translation.height) * 0.012))
                                }
                                .onEnded { _ in
                                    lastYaw = yawAngle
                                    lastPitch = pitchAngle
                                }
                        )

                        if let selIdx = selectedResidueIndex,
                           let res = report.residues.first(where: { $0.index == selIdx }) {
                            let tfBadge: String = {
                                switch report.temperatureFactorMetric {
                                case .bFactor: return "B-factor \(String(format: "%.1f", res.temperatureFactor)) Å²"
                                case .syntheticHeuristic: return L10n.tr("无实验置信度", "No 3D Confidence")
                                case .pLDDT: return "pLDDT \(String(format: "%.1f", res.plddt))"
                                }
                            }()
                            Text("\(res.threeLetter)\(res.resSeq) (\(res.oneLetter)) · \(res.secondary.title) · \(tfBadge)")
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.55)))
                                .padding(8)
                        }
                    }
                    .frame(minHeight: 270, idealHeight: 310)
                } else {
                    // Mol* 3D 离线全原子渲染控制栏（位于画布上方，绝不遮挡画面）
                    StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                        StudioMenuPicker(
                            selection: $molstarStyle,
                            options: MolstarRenderStyle.allCases.map {
                                StudioMenuPickerOption(value: $0, title: $0.title)
                            },
                            prefix: "样式",
                            icon: "cube.transparent",
                            tint: .indigo,
                            compact: true
                        )

                        StudioMenuPicker(
                            selection: $molstarColorMode,
                            options: MolstarColorPreset.allCases.map {
                                StudioMenuPickerOption(value: $0, title: $0.title)
                            },
                            prefix: "着色",
                            icon: "paintpalette",
                            tint: .teal,
                            compact: true
                        )

                        Toggle(L10n.t("非共价相互作用"), isOn: $molstarShowInteractions)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))

                        Toggle(L10n.t("Mol* 控件"), isOn: $molstarShowControls)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))

                        StudioCompactPillButton(title: "重置视角", icon: "arrow.counterclockwise") {
                            molstarResetTrigger += 1
                        }
                    }

                    if !activeDockingPoses.isEmpty {
                        StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 4) {
                            StudioMenuPicker(
                                selection: Binding(
                                    get: { selectedPoseIndex ?? activeDockingPoses[0].modeIndex },
                                    set: { selectedPoseIndex = $0 }
                                ),
                                options: activeDockingPoses.map { pose in
                                    StudioMenuPickerOption(
                                        value: pose.modeIndex,
                                        title: "Pose #\(pose.modeIndex) (\(String(format: "%.2f", pose.affinityKcalMol)) kcal/mol)"
                                    )
                                },
                                prefix: "对接构象",
                                icon: "capsule.fill",
                                tint: .orange,
                                compact: true
                            )

                            StudioCompactPillButton(title: "", icon: "chevron.left", help: "上一构象") {
                                stepSelectedPose(delta: -1)
                            }
                            StudioCompactPillButton(title: "", icon: "chevron.right", help: "下一构象") {
                                stepSelectedPose(delta: 1)
                            }
                            StudioCompactPillButton(
                                title: isPoseAutoPlaying ? "停止轮播" : "轮播 Pose",
                                icon: isPoseAutoPlaying ? "stop.fill" : "play.fill",
                                tint: isPoseAutoPlaying ? .red : .orange,
                                isSelected: isPoseAutoPlaying
                            ) {
                                togglePoseAutoPlay()
                            }
                        }
                    }

                    MolstarWebView(
                        payload: buildMolstarPayload(report: report),
                        resetCameraTrigger: molstarResetTrigger
                    ) { status, loading in
                        molstarStatusNote = status
                        isMolstarRendering = loading
                    }
                    .frame(minHeight: 330, idealHeight: 370)
                    .clipShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                            .stroke(StudioPalette.cardBorder(isLight: appState.isLightAppearance), lineWidth: 1)
                    )

                    if isMolstarRendering || (molstarStatusNote?.isEmpty == false) {
                        HStack(spacing: 6) {
                            if isMolstarRendering {
                                ProgressView().controlSize(.small)
                                Text(L10n.t("正在离线载入 Mol* 全原子模型..."))
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            } else if let note = molstarStatusNote {
                                Text(note)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                // 底部轻量状态摘要行（自适应折行）
                StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 4) {
                    StudioMetricBadge(
                        label: L10n.t("回旋半径 Rg"),
                        value: String(format: "%.1f Å", report.radiusOfGyrationA),
                        color: .cyan
                    )
                    if let pocket = report.pockets.first {
                        StudioMetricBadge(
                            label: L10n.t("主口袋评分"),
                            value: String(format: L10n.tr("%.2f · 包埋 %.0f%%", "%.2f · Buried %.0f%%"), pocket.druggabilityScore, pocket.enclosureRatio * 100.0),
                            color: .orange
                        )
                    }
                    StudioMetricBadge(
                        label: L10n.t("盒子依据"),
                        value: report.dockingBox.sourceTitle,
                        color: .indigo
                    )
                }
            }
        }
    }

    private func drawProtein3DScene(
        ctx: inout GraphicsContext,
        size: CGSize,
        report: ProteinBiophysicsReport
    ) {
        let residues = report.residues
        guard !residues.isEmpty else { return }

        let n = Double(residues.count)
        let cx = residues.reduce(0.0) { $0 + $1.x } / n
        let cy = residues.reduce(0.0) { $0 + $1.y } / n
        let cz = residues.reduce(0.0) { $0 + $1.z } / n

        let cosY = cos(yawAngle), sinY = sin(yawAngle)
        let cosP = cos(pitchAngle), sinP = sin(pitchAngle)

        func project(_ x: Double, _ y: Double, _ z: Double) -> (px: CGFloat, py: CGFloat, depth: Double) {
            let dx = x - cx
            let dy = y - cy
            let dz = z - cz
            let rx = dx * cosY + dz * sinY
            let rz1 = -dx * sinY + dz * cosY
            let ry = dy * cosP - rz1 * sinP
            let rz = dy * sinP + rz1 * cosP
            let baseScale = min(size.width, size.height) / max(26.0, report.radiusOfGyrationA * 2.5) * CGFloat(zoomScale)
            let perspective = 1.0 + rz * 0.012
            let px = size.width * 0.5 + CGFloat(rx * perspective) * baseScale
            let py = size.height * 0.5 + CGFloat(ry * perspective) * baseScale
            return (px, py, rz)
        }

        let projected = residues.map { r in
            (res: r, pt: project(r.x, r.y, r.z))
        }

        // 1. 绘制结合口袋半透明球形包络
        if showPocketHighlight {
            for pocket in report.pockets {
                let pCenter = project(pocket.centerX, pocket.centerY, pocket.centerZ)
                let radiusPx = CGFloat(max(24.0, min(68.0, cbrt(pocket.volumeA3) * 3.8 * zoomScale)))
                let rect = CGRect(
                    x: pCenter.px - radiusPx,
                    y: pCenter.py - radiusPx,
                    width: radiusPx * 2,
                    height: radiusPx * 2
                )
                ctx.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [Color.orange.opacity(0.30), Color.orange.opacity(0.02)]),
                        center: CGPoint(x: pCenter.px, y: pCenter.py),
                        startRadius: 2,
                        endRadius: radiusPx
                    )
                )
            }
        }

        // 2. 绘制三维 Vina 搜索盒子 12 棱线框
        if showDockingBoxWireframe {
            let b = report.dockingBox
            let hx = b.sizeX * 0.5, hy = b.sizeY * 0.5, hz = b.sizeZ * 0.5
            let corners: [(Double, Double, Double)] = [
                (b.centerX - hx, b.centerY - hy, b.centerZ - hz),
                (b.centerX + hx, b.centerY - hy, b.centerZ - hz),
                (b.centerX + hx, b.centerY + hy, b.centerZ - hz),
                (b.centerX - hx, b.centerY + hy, b.centerZ - hz),
                (b.centerX - hx, b.centerY - hy, b.centerZ + hz),
                (b.centerX + hx, b.centerY - hy, b.centerZ + hz),
                (b.centerX + hx, b.centerY + hy, b.centerZ + hz),
                (b.centerX - hx, b.centerY + hy, b.centerZ + hz)
            ]
            let pCorners = corners.map { project($0.0, $0.1, $0.2) }
            let edges: [(Int, Int)] = [
                (0, 1), (1, 2), (2, 3), (3, 0),
                (4, 5), (5, 6), (6, 7), (7, 4),
                (0, 4), (1, 5), (2, 6), (3, 7)
            ]
            var boxPath = Path()
            for (u, v) in edges {
                boxPath.move(to: CGPoint(x: pCorners[u].px, y: pCorners[u].py))
                boxPath.addLine(to: CGPoint(x: pCorners[v].px, y: pCorners[v].py))
            }
            ctx.stroke(
                boxPath,
                with: .color(Color.yellow.opacity(0.68)),
                style: StrokeStyle(lineWidth: 1.25, dash: [5, 3])
            )
        }

        // 3. 绘制长程非共价接触虚线 (< 8.5 Å)
        if showContactLines {
            for contact in report.contacts.prefix(120) {
                guard contact.resI >= 1 && contact.resI <= projected.count,
                      contact.resJ >= 1 && contact.resJ <= projected.count else { continue }
                let a = projected[contact.resI - 1]
                let b = projected[contact.resJ - 1]
                if focusPocketOnly && !(a.res.isPocketResidue || b.res.isPocketResidue) {
                    continue
                }
                var path = Path()
                path.move(to: CGPoint(x: a.pt.px, y: a.pt.py))
                path.addLine(to: CGPoint(x: b.pt.px, y: b.pt.py))
                ctx.stroke(
                    path,
                    with: .color(focusPocketOnly ? Color.yellow.opacity(0.55) : Color.cyan.opacity(0.24)),
                    style: StrokeStyle(lineWidth: focusPocketOnly ? 1.4 : 0.9, dash: [3, 3])
                )
            }
        }

        // 4. 绘制主链连续骨架丝带
        for i in 0..<(projected.count - 1) {
            let a = projected[i]
            let b = projected[i + 1]
            if a.res.chainID != b.res.chainID { continue }
            var seg = Path()
            seg.move(to: CGPoint(x: a.pt.px, y: a.pt.py))
            seg.addLine(to: CGPoint(x: b.pt.px, y: b.pt.py))
            let isPocketSeg = a.res.isPocketResidue && b.res.isPocketResidue
            let col = colorForResidue(a.res, metric: report.temperatureFactorMetric)
            let alpha: Double = focusPocketOnly ? (isPocketSeg ? 0.95 : 0.14) : 0.88
            let lineW: CGFloat = focusPocketOnly
                ? (isPocketSeg ? 3.2 : 1.1)
                : ((a.res.secondary == .helix) ? 3.6 : ((a.res.secondary == .sheet) ? 3.2 : 2.0))
            ctx.stroke(seg, with: .color(col.opacity(alpha)), style: StrokeStyle(lineWidth: lineW, lineCap: .round))
        }

        // 5. 按 Z 深度排序绘制 Cα 球体节点
        for item in projected.sorted(by: { $0.pt.depth < $1.pt.depth }) {
            if focusPocketOnly && !item.res.isPocketResidue {
                continue
            }
            let col = colorForResidue(item.res, metric: report.temperatureFactorMetric)
            let rad: CGFloat = item.res.isPocketResidue ? 5.4 : 4.0
            let rect = CGRect(
                x: item.pt.px - rad,
                y: item.pt.py - rad,
                width: rad * 2,
                height: rad * 2
            )
            ctx.fill(Path(ellipseIn: rect), with: .color(col))
            if item.res.isPocketResidue && showPocketHighlight {
                ctx.stroke(Path(ellipseIn: rect.insetBy(dx: -1.5, dy: -1.5)), with: .color(.orange), lineWidth: 1.2)
            }
        }
    }

    private func colorForResidue(_ r: ProteinResidue3D, metric: TemperatureFactorMetric) -> Color {
        switch colorSchemeMode {
        case .plddt:
            if metric == .bFactor {
                // B-factor (Å²)：低值=刚性蓝，高值=柔性红（与 pLDDT 严格反向区分）
                if r.temperatureFactor <= 20 { return Color(red: 0.12, green: 0.48, blue: 0.96) }
                if r.temperatureFactor <= 40 { return Color(red: 0.25, green: 0.78, blue: 0.88) }
                if r.temperatureFactor <= 65 { return Color(red: 0.96, green: 0.75, blue: 0.18) }
                return Color(red: 0.92, green: 0.30, blue: 0.22)
            }
            if r.plddt >= 90 { return Color(red: 0.12, green: 0.48, blue: 0.96) }
            if r.plddt >= 70 { return Color(red: 0.25, green: 0.78, blue: 0.88) }
            if r.plddt >= 50 { return Color(red: 0.96, green: 0.80, blue: 0.18) }
            return Color(red: 0.95, green: 0.42, blue: 0.22)
        case .secondary:
            switch r.secondary {
            case .helix: return .pink
            case .sheet: return .yellow
            case .coil:  return .mint
            }
        case .hydropathy:
            if r.hydropathy >= 1.5 { return .orange }
            if r.hydropathy <= -1.5 { return .cyan }
            return .gray
        case .pocket:
            return r.isPocketResidue ? .orange : Color.white.opacity(0.35)
        }
    }

    // MARK: - 3. SPICE 五维折叠与热力学质量评分卡 (自适应网格)

    private func spiceQualityMetricsCard(report: ProteinBiophysicsReport) -> some View {
        StudioCard(title: "SPICE 五维构象与能量评估 (M1–M5)") {
            StudioMetricBadge(
                label: L10n.t("综合 Q 分"),
                value: String(format: "%.1f / 100", report.compositeQScore),
                color: report.compositeQScore >= 75 ? .green : .orange
            )
        } content: {
            let items: [(label: String, val: Double, color: Color)] = [
                (L10n.t("M1 疏水核心堆积密度"), report.metricM1Packing, .blue),
                (L10n.t("M2 主链氢键网络饱和度"), report.metricM2HBond, .teal),
                (L10n.t("M3 拉氏构象允许区占比"), report.metricM3Ramachandran, .green),
                (L10n.t("M4 溶剂化自由能匹配度"), report.metricM4Solvation, .indigo),
                (L10n.t("M5 表面静电互补性"), report.metricM5Electrostatics, .purple)
            ]
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180, maximum: 360), spacing: 10)], spacing: 8) {
                ForEach(items, id: \.label) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.label)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Text(String(format: "%.1f%%", item.val))
                                .font(.system(size: 11, weight: .bold))
                                .monospacedDigit()
                                .foregroundColor(item.color)
                        }
                        GeometryReader { barGeo in
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous)
                                    .fill(Color.primary.opacity(0.08))
                                Capsule(style: .continuous)
                                    .fill(item.color.gradient)
                                    .frame(width: barGeo.size.width * CGFloat(min(1.0, max(0.0, item.val / 100.0))))
                            }
                        }
                        .frame(height: 5)
                    }
                    .studioInnerBox(paddingH: 8, paddingV: 7)
                }
            }
        }
    }

    // MARK: - 4. 理化性质汇总卡片 (GridItem(.adaptive) 窗口缩放自适应列数)

    private func biophysicsSummaryCard(report: ProteinBiophysicsReport) -> some View {
        StudioCard(title: "蛋白质生物物理与溶液性质") {
            StudioMetricBadge(
                label: L10n.t("稳定性判定"),
                value: report.isStable ? "稳定 (II < 40)" : "易降解风险",
                color: report.isStable ? .green : .orange
            )
        } content: {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 145, maximum: 260), spacing: 8)],
                spacing: 8
            ) {
                metricTile(
                    title: L10n.t("分子量 (MW)"),
                    value: String(format: "%.2f kDa", report.molecularWeightDa / 1000.0),
                    sub: "\(Int(report.molecularWeightDa)) Da"
                )
                metricTile(
                    title: L10n.tr("理论等电点 (pI · \(report.pkaScale.displayTitle))", "Theoretical pI (\(report.pkaScale.displayTitle))"),
                    value: String(format: "%.2f", report.isoelectricPoint),
                    sub: L10n.tr("pH \(String(format: "%.1f", env.ph)) 电荷 \(String(format: "%+.1f", report.netChargeAtEnvPh)) · κ⁻¹ \(String(format: "%.1f", report.debyeLengthA)) Å", "pH \(String(format: "%.1f", env.ph)) Charge \(String(format: "%+.1f", report.netChargeAtEnvPh)) · κ⁻¹ \(String(format: "%.1f", report.debyeLengthA)) Å")
                )
                metricTile(
                    title: L10n.t("消光系数 ε280"),
                    value: "\(report.extinctionReduced)",
                    sub: "A0.1% = \(String(format: "%.2f", report.abs01PctReduced))"
                )
                metricTile(
                    title: L10n.t("平均疏水性 GRAVY"),
                    value: String(format: "%+.3f", report.gravy),
                    sub: L10n.tr("脂溶指数 \(String(format: "%.1f", report.aliphaticIndex))", "Aliphatic Index \(String(format: "%.1f", report.aliphaticIndex))")
                )
                metricTile(
                    title: L10n.t("不稳定指数 (II)"),
                    value: String(format: "%.1f", report.instabilityIndex),
                    sub: L10n.tr("无序倾向 \(String(format: "%.1f%%", report.disorderPct))", "Disorder Propensity \(String(format: "%.1f%%", report.disorderPct))")
                )
                metricTile(
                    title: L10n.t("二级结构分布"),
                    value: report.dsspComputed ? "H \(Int(report.helixPct))% · E \(Int(report.sheetPct))%" : L10n.tr("需导入 3D PDB", "Requires 3D PDB"),
                    sub: report.dsspComputed ? "Coil \(Int(report.coilPct))%" : L10n.tr("未运行主链 DSSP", "DSSP not computed")
                )
            }
        }
    }

    private func metricTile(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .monospacedDigit()
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(sub)
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .studioInnerBox(paddingH: 9, paddingV: 9)
    }

    // MARK: - 5. 四合一结构、对接盒子与突变分析面板

    private func analysisChartsCard(report: ProteinBiophysicsReport) -> some View {
        StudioCard(title: "对接盒子、构象评估与点突变热力学") {
            StudioSegmentedPicker(
                selection: $analysisTab,
                options: ProteinAnalysisTab.allCases.map {
                    StudioSegmentedOption(value: $0, title: $0.title, tint: .indigo)
                }
            )
        } content: {
            switch analysisTab {
            case .dockingBox:
                dockingBoxAndHealthView(report: report)
            case .ramachandran:
                ramachandranPlotView(report: report)
            case .contactAndHydro:
                contactAndHydropathyCombinedView(report: report)
            case .mutants:
                mutantScreeningView
            }
        }
    }

    /// 响应式「证据优先 Vina 对接搜索盒子 + 柔性侧链推荐 + 结构体检卡」视图
    private func dockingBoxAndHealthView(report: ProteinBiophysicsReport) -> some View {
        let box = report.dockingBox
        let hc = report.healthCard
        return VStack(alignment: .leading, spacing: 10) {
            // 1. 证据来源与一键复制 Vina 配置（使用 StudioFlowLayout 自适应折行）
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                StudioMetricBadge(label: L10n.t("决策来源"), value: box.sourceTitle, color: .orange)
                StudioMetricBadge(label: L10n.t("盒子体积"), value: String(format: "%.0f Å³", box.volumeA3), color: .blue)
                StudioMetricBadge(label: "Exhaustiveness", value: "\(box.recommendedExhaustiveness)", color: .teal)
                StudioActionPillButton(title: "复制 vina_config.txt", icon: "doc.on.doc", tint: .blue, isProminent: true) {
                    copyVinaConfig(report: report)
                }
            }

            Text(box.sourceNote)
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // 2. 中心坐标与尺寸自适应网格（窄窗单列，宽窗双列）
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 380), spacing: 8)], spacing: 8) {
                metricTile(
                    title: L10n.t("对接盒子中心 (Center X, Y, Z)"),
                    value: String(format: "(%.2f, %.2f, %.2f) Å", box.centerX, box.centerY, box.centerZ),
                    sub: "Vina center_x / center_y / center_z"
                )
                metricTile(
                    title: L10n.t("对接盒子尺寸 (Size X × Y × Z)"),
                    value: String(format: "%.1f × %.1f × %.1f Å", box.sizeX, box.sizeY, box.sizeZ),
                    sub: L10n.t("已包含 ±4.0 Å 配体旋转安全边距")
                )
            }

            if report.pockets.count > 1 {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("检测到 \(report.pockets.count) 个独立 LIGSITE 3D 连通口袋：", "Detected \(report.pockets.count) independent LIGSITE 3D pockets:"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                    ForEach(report.pockets.prefix(5)) { pk in
                        HStack(spacing: 8) {
                            Text("#\(pk.id)")
                                .font(.system(size: 10.5, weight: .bold))
                                .monospacedDigit()
                                .foregroundColor(.orange)
                            Text(String(format: "(%.1f, %.1f, %.1f) Å", pk.centerX, pk.centerY, pk.centerZ))
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                            Spacer()
                            Text(String(format: "V %.0f Å³ · Ψ %.2f · Score %.2f", pk.volumeA3, pk.compactness, pk.druggabilityScore))
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .studioInnerBox(paddingH: 9, paddingV: 7)
            }

            // 3. 柔性侧链 (--flex) 推荐与耗时提示（使用 ViewThatFits 适配窄窗）
            VStack(alignment: .leading, spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(L10n.t("近端可旋转柔性侧链推荐 (≤ 6.0 Å):"))
                            .font(.system(size: 11.5, weight: .semibold))
                        Spacer()
                        Text(box.recommendedFlexResidues.isEmpty ? L10n.t("无") : box.recommendedFlexResidues.joined(separator: ", "))
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(.indigo)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("近端可旋转柔性侧链推荐 (≤ 6.0 Å):"))
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(box.recommendedFlexResidues.isEmpty ? L10n.t("无") : box.recommendedFlexResidues.joined(separator: ", "))
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(.indigo)
                    }
                }
                Text(box.runtimeEstimateNote)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .studioInnerBox(paddingH: 9, paddingV: 9)

            // 4. 结构体检与可信度卡（流式徽章头 + 自动换行告警）
            VStack(alignment: .leading, spacing: 6) {
                StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: hc.isExperimentalOrAlphaFoldPDB ? "checkmark.shield.fill" : "info.circle.fill")
                            .foregroundColor(hc.isExperimentalOrAlphaFoldPDB ? .green : .orange)
                        Text(L10n.tr("结构体检 (\(hc.coordinateSource))", "Structure Diagnostics (\(L10n.t(hc.coordinateSource)))"))
                            .font(.system(size: 12, weight: .bold))
                    }
                    StudioMetricBadge(label: L10n.t("链"), value: hc.chainIDs.joined(separator: ","), color: .secondary)
                    if !hc.coCrystalLigands.isEmpty {
                        StudioMetricBadge(label: L10n.t("共晶配体"), value: hc.coCrystalLigands.joined(separator: "/"), color: .green)
                    }
                    if !hc.metalIons.isEmpty {
                        StudioMetricBadge(label: L10n.t("金属离子"), value: hc.metalIons.joined(separator: "/"), color: .orange)
                    }
                }

                ForEach(hc.warnings, id: \.self) { warn in
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                            .foregroundColor(.orange)
                        Text(warn)
                            .font(.system(size: 11.5))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .studioInnerBox(tint: .orange, paddingH: 10, paddingV: 10)

            // 5. 本地计算工具探测与对接 / Boltz 共折叠桥接面板
            localComputeBridgeSection(report: report)
        }
    }

    private func localComputeBridgeSection(report: ProteinBiophysicsReport) -> some View {
        let runnableEngines: [ProteinDockingBridgeEngine.LocalComputeToolKind] = [.vina, .smina, .gnina, .boltz]
        let detectedSelected = detectedTools.first(where: { $0.kind == selectedDockingTool })
        let obabelDetected = detectedTools.first(where: { $0.kind == .obabel })

        return VStack(alignment: .leading, spacing: 10) {
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "terminal.fill")
                        .foregroundColor(.indigo)
                    Text(L10n.t("本地计算桥接 (Vina / Smina / Gnina / Boltz)"))
                        .font(.system(size: 12, weight: .bold))
                }

                StudioCompactPillButton(title: "刷新探测", icon: "arrow.clockwise", tint: .blue) {
                    refreshDetectedCLITools()
                }
                StudioCompactPillButton(
                    title: isShowingCustomToolPaths ? "收起路径设置" : "自定义路径",
                    icon: "wrench.and.screwdriver",
                    isSelected: isShowingCustomToolPaths
                ) {
                    isShowingCustomToolPaths.toggle()
                }
                StudioCompactPillButton(title: "导出 Boltz YAML", icon: "doc.text", tint: .teal) {
                    let yaml = ProteinDockingBridgeEngine.generateBoltzYAML(
                        proteinSequence: report.sequence,
                        ligandSMILES: ligandSMILESInput
                    )
                    FinderFileDropHelper.saveTextToFile(
                        content: yaml,
                        defaultFileName: "Labworker_Boltz_Complex.yaml",
                        contentType: .plainText,
                        toastPrefix: "已导出 Boltz 共折叠 YAML"
                    )
                }
                StudioCompactPillButton(title: "导入对接结果 (.pdbqt/.sdf)", icon: "tray.and.arrow.down.fill", tint: .orange) {
                    importExternalDockingResult()
                }
            }

            // 工具链可用状态徽章条
            StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 5) {
                ForEach(detectedTools) { tool in
                    let isSelectedTool = (selectedDockingTool == tool.kind)
                    StudioCompactPillButton(
                        title: "\(tool.kind.cliName)\(tool.isAvailable ? " ✓" : "")",
                        dotColor: tool.isAvailable ? .green : .orange.opacity(0.75),
                        tint: isSelectedTool ? .indigo : (tool.isAvailable ? .green : nil),
                        isSelected: isSelectedTool,
                        help: tool.isAvailable
                            ? L10n.tr("\(tool.kind.displayName)\n路径：\(tool.executablePath ?? "")\n版本：\(tool.versionText ?? "已就绪")", "\(tool.kind.displayName)\nPath: \(tool.executablePath ?? "")\nVersion: \(tool.versionText ?? L10n.t("已就绪"))")
                            : L10n.tr("未在本机检测到 \(tool.kind.cliName)\n安装建议：\(tool.installHint)", "\(tool.kind.cliName) not detected locally\nInstall: \(tool.installHint)")
                    ) {
                        if tool.kind != .obabel {
                            selectedDockingTool = tool.kind
                        } else {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(tool.installHint, forType: .string)
                            appState.showToast(L10n.tr("已复制安装命令：\(tool.installHint)", "Copied install command: \(tool.installHint)"))
                        }
                    }
                }
            }

            if isShowingCustomToolPaths {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(ProteinDockingBridgeEngine.LocalComputeToolKind.allCases) { kind in
                        HStack(spacing: 6) {
                            Text(kind.cliName)
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 56, alignment: .leading)
                            TextField(
                                L10n.t("留空则自动从 PATH / Homebrew / Conda 探测"),
                                text: Binding(
                                    get: { customPathTextByTool[kind.rawValue] ?? "" },
                                    set: { customPathTextByTool[kind.rawValue] = $0 }
                                )
                            )
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))
                        }
                    }
                }
                .padding(.top, 2)
            }

            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                StudioMenuPicker(
                    selection: $selectedDockingTool,
                    options: runnableEngines.map { StudioMenuPickerOption(value: $0, title: $0.displayName) },
                    prefix: "计算引擎",
                    icon: "cpu",
                    tint: .indigo,
                    compact: true
                )

                TextField(L10n.t("输入配体 SMILES（或右侧选 .pdbqt/.sdf）"), text: $ligandSMILESInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5))
                    .frame(minWidth: 200, maxWidth: 320)

                StudioCompactPillButton(
                    title: selectedLigandFileURL?.lastPathComponent ?? "选择配体文件",
                    icon: "doc.fill",
                    tint: .blue
                ) {
                    pickLigandFile()
                }

                if selectedLigandFileURL != nil {
                    StudioCompactPillButton(title: "清除配体", icon: "xmark", tint: .secondary) {
                        selectedLigandFileURL = nil
                    }
                }
            }

            if report.isSyntheticTeachingModel && selectedDockingTool.isDockingEngine {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(L10n.t("当前结构为教学用 SPICE 虚拟 Cα 模型，已阻止直接运行 Vina/Smina/Gnina 对接。请先导入/在线拉取实验 PDB/mmCIF 或 AlphaFold 全原子结构，或切换至 Boltz 共折叠。"))
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .studioInnerBox(tint: .orange, paddingH: 8, paddingV: 6)
            }

            StudioActionBar {
                let blockedSyntheticDocking = report.isSyntheticTeachingModel && selectedDockingTool.isDockingEngine
                StudioPrimaryActionButton(
                    title: isRunningLocalCompute
                        ? L10n.tr("正在运行 \(selectedDockingTool.cliName)...", "Running \(selectedDockingTool.cliName)...")
                        : (selectedDockingTool == .boltz ? L10n.t("运行本地 Boltz 共折叠") : L10n.tr("运行本地 \(selectedDockingTool.cliName) 对接", "Run Local \(selectedDockingTool.cliName) Docking")),
                    icon: "play.circle.fill",
                    tint: .indigo,
                    isLoading: isRunningLocalCompute,
                    isDisabled: isRunningLocalCompute || (detectedSelected?.isAvailable != true) || blockedSyntheticDocking
                ) {
                    launchLocalCompute(report: report, obabelPath: obabelDetected?.executablePath)
                }

                if detectedSelected?.isAvailable != true, let hint = detectedSelected?.installHint {
                    StudioActionPillButton(title: L10n.tr("复制安装命令: \(hint)", "Copy Install Cmd: \(hint)"), icon: "doc.on.doc", tint: .orange) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(hint, forType: .string)
                        appState.showToast(L10n.tr("已复制：\(hint)", "Copied: \(hint)"))
                    }
                }
            }

            if let err = localComputeError {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .studioInnerBox(tint: .red, paddingH: 8, paddingV: 6)
            }

            if let bz = boltzSummary {
                StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 4) {
                    if let c = bz.confidenceScore {
                        StudioMetricBadge(label: "Confidence", value: String(format: "%.3f", c), color: .indigo)
                    }
                    if let ptm = bz.ptm {
                        StudioMetricBadge(label: "pTM", value: String(format: "%.3f", ptm), color: .blue)
                    }
                    if let iptm = bz.iptm {
                        StudioMetricBadge(label: "ipTM", value: String(format: "%.3f", iptm), color: .teal)
                    }
                    if let plddt = bz.complexPLDDT {
                        StudioMetricBadge(label: "Complex pLDDT", value: String(format: "%.2f", plddt), color: .green)
                    }
                }
            }

            if !activeDockingPoses.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L10n.t("对接结合构象表（点击任意行在 Mol* 3D 中查看配体与氢键/疏水相互作用）："))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)

                    ForEach(activeDockingPoses) { pose in
                        let isSel = (selectedPoseIndex == pose.modeIndex)
                        Button {
                            selectedPoseIndex = pose.modeIndex
                            if viewerMode != .molstar3D {
                                viewerMode = .molstar3D
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("Mode #\(pose.modeIndex)")
                                    .font(.system(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .frame(width: 64, alignment: .leading)
                                Text(String(format: "%.2f kcal/mol", pose.affinityKcalMol))
                                    .font(.system(size: 11.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundColor(pose.affinityKcalMol <= -7.0 ? .green : .blue)
                                Text(String(format: "RMSD %.2f / %.2f Å", pose.rmsdLB, pose.rmsdUB))
                                    .font(.system(size: 10.5))
                                    .monospacedDigit()
                                    .foregroundColor(.secondary)
                                if let cs = pose.cnnScore {
                                    Text(String(format: "CNN %.3f", cs))
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundColor(.purple)
                                }
                                if let ca = pose.cnnAffinity {
                                    Text(String(format: "CNN-Aff %.2f", ca))
                                        .font(.system(size: 10.5))
                                        .monospacedDigit()
                                        .foregroundColor(.indigo)
                                }
                                Spacer()
                                Image(systemName: isSel ? "checkmark.circle.fill" : "eye")
                                    .foregroundColor(isSel ? .indigo : .secondary)
                            }
                            .studioInnerBox(tint: isSel ? .indigo : nil, isHighlighted: isSel, paddingH: 8, paddingV: 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .studioInnerBox(tint: .indigo, paddingH: 10, paddingV: 10)
    }

    private func refreshDetectedCLITools() {
        var overrides: [ProteinDockingBridgeEngine.LocalComputeToolKind: String] = [:]
        for (raw, val) in customPathTextByTool {
            if let kind = ProteinDockingBridgeEngine.LocalComputeToolKind(rawValue: raw),
               !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                overrides[kind] = val
            }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let found = ProteinDockingBridgeEngine.detectInstalledTools(customOverrides: overrides)
            DispatchQueue.main.async {
                self.detectedTools = found
                if let current = found.first(where: { $0.kind == self.selectedDockingTool }), !current.isAvailable,
                   let firstAvail = found.first(where: { $0.kind != .obabel && $0.isAvailable }) {
                    self.selectedDockingTool = firstAvail.kind
                }
            }
        }
    }

    private func pickLigandFile() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择小分子配体文件 (.pdbqt / .sdf / .mol2 / .pdb)")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            selectedLigandFileURL = url
        }
    }

    private func importExternalDockingResult() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("导入对接输出构象文件 (.pdbqt / .sdf / .pdb)")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url,
           let raw = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .ascii)) {
            let poses = ProteinDockingBridgeEngine.parseDockingResults(
                stdoutText: "",
                outputFileText: raw,
                tool: selectedDockingTool.isDockingEngine ? selectedDockingTool : .vina
            )
            if poses.isEmpty {
                localComputeError = L10n.tr("未能在 \(url.lastPathComponent) 中解析出有效 Pose 构象。", "No valid binding poses parsed from \(url.lastPathComponent).")
            } else {
                localComputeError = nil
                dockingResult = nil
                importedDockingPoses = poses
                selectedPoseIndex = poses.first?.modeIndex
                viewerMode = .molstar3D
                appState.showToast(L10n.tr("已导入 \(poses.count) 个对接 Pose，正在 Mol* 3D 中载入", "Imported \(poses.count) docking poses; loading in Mol* 3D"))
            }
        }
    }

    private func launchLocalCompute(report: ProteinBiophysicsReport, obabelPath: String?) {
        guard let toolInfo = detectedTools.first(where: { $0.kind == selectedDockingTool }),
              let exe = toolInfo.executablePath else {
            localComputeError = L10n.tr("未在本机检测到 \(selectedDockingTool.displayName) 可执行文件。", "\(selectedDockingTool.displayName) executable not detected on this Mac.")
            return
        }
        isRunningLocalCompute = true
        localComputeError = nil

        if selectedDockingTool == .boltz {
            let yaml = ProteinDockingBridgeEngine.generateBoltzYAML(
                proteinSequence: report.sequence,
                ligandSMILES: ligandSMILESInput
            )
            Task {
                do {
                    let summary = try await ProteinDockingBridgeEngine.runLocalBoltz(
                        yamlContent: yaml,
                        boltzExecutable: exe
                    )
                    await MainActor.run {
                        self.boltzSummary = summary
                        if let st = summary.structureText, !st.isEmpty {
                            self.importedPDBText = st
                            let parsed = ProteinBiophysicsEngine.parsePDBResidues(st)
                            if !parsed.isEmpty {
                                self.rawSequence = parsed.map(\.oneLetter).joined()
                            }
                            self.onlineSourceNote = "Boltz 本地共折叠"
                            self.viewerMode = .molstar3D
                        }
                        self.isRunningLocalCompute = false
                        appState.showToast("Boltz 本地共折叠完成！")
                    }
                } catch {
                    await MainActor.run {
                        self.localComputeError = error.localizedDescription
                        self.isRunningLocalCompute = false
                    }
                }
            }
        } else {
            let isCIF = importedPDBText.map { ProteinBiophysicsEngine.isMMCIFFormat($0) } ?? false
            let receptorText = importedPDBText ?? ProteinBiophysicsEngine.exportPDB(report: report)
            let receptorFormat = isCIF ? "mmcif" : "pdb"
            let ligURL = selectedLigandFileURL
            let ligSMILES = ligandSMILESInput
            let box = report.dockingBox
            let tool = selectedDockingTool
            Task {
                do {
                    let res = try await ProteinDockingBridgeEngine.runLocalDocking(
                        tool: tool,
                        executablePath: exe,
                        receptorText: receptorText,
                        receptorFormat: receptorFormat,
                        ligandFileURL: ligURL,
                        ligandSMILES: ligSMILES,
                        box: box,
                        obabelExecutable: obabelPath
                    )
                    await MainActor.run {
                        self.dockingResult = res
                        self.importedDockingPoses = []
                        self.selectedPoseIndex = res.poses.first?.modeIndex
                        self.viewerMode = .molstar3D
                        self.isRunningLocalCompute = false
                        let bestAff = res.poses.first.map { String(format: "%.2f kcal/mol", $0.affinityKcalMol) } ?? "-"
                        appState.showToast(L10n.tr("\(tool.displayName) 对接完成：\(res.poses.count) 个构象（最优 \(bestAff)）", "\(tool.displayName) complete: \(res.poses.count) poses (best \(bestAff))"))
                    }
                } catch {
                    await MainActor.run {
                        self.localComputeError = error.localizedDescription
                        self.isRunningLocalCompute = false
                    }
                }
            }
        }
    }

    private func stepSelectedPose(delta: Int) {
        let poses = activeDockingPoses
        guard !poses.isEmpty else { return }
        guard let cur = selectedPoseIndex,
              let pos = poses.firstIndex(where: { $0.modeIndex == cur }) else {
            selectedPoseIndex = poses[0].modeIndex
            return
        }
        let next = (pos + delta + poses.count) % poses.count
        selectedPoseIndex = poses[next].modeIndex
    }

    private func togglePoseAutoPlay() {
        if isPoseAutoPlaying {
            poseAutoPlayTask?.cancel()
            poseAutoPlayTask = nil
            isPoseAutoPlaying = false
            return
        }
        guard activeDockingPoses.count > 1 else { return }
        isPoseAutoPlaying = true
        poseAutoPlayTask = Task { @MainActor in
            while !Task.isCancelled && isPoseAutoPlaying {
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                if Task.isCancelled || !isPoseAutoPlaying { break }
                stepSelectedPose(delta: 1)
            }
        }
    }

    private func ramachandranPlotView(report: ProteinBiophysicsReport) -> some View {
        let validResidues = report.residues.filter { $0.phi != nil && $0.psi != nil }
        return VStack(alignment: .leading, spacing: 6) {
            Text(L10n.tr("主链二面角分布 (φ, ψ ∈ [-180°, +180°]) · 核心允许区占比 \(String(format: "%.1f%%", report.metricM3Ramachandran))", "Backbone Dihedrals (φ, ψ ∈ [-180°, +180°]) · Favored \(String(format: "%.1f%%", report.metricM3Ramachandran))"))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            Chart {
                ForEach(validResidues) { r in
                    PointMark(
                        x: .value("Phi (φ)", r.phi ?? 0),
                        y: .value("Psi (ψ)", r.psi ?? 0)
                    )
                    .foregroundStyle(by: .value(L10n.t("二级结构"), r.secondary.title))
                    .symbolSize(36)
                }
            }
            .chartXScale(domain: -180...180)
            .chartYScale(domain: -180...180)
            .frame(minHeight: 220)
        }
    }

    /// 合并「Cα 接触图」与「KD 疏水剖面」，宽屏双列并排、窄屏 (<500pt) 自动上下堆叠
    private func contactAndHydropathyCombinedView(report: ProteinBiophysicsReport) -> some View {
        StudioResponsiveSplitLayout(breakpoint: 500, spacing: 12, leftRatio: 0.48) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Cα–Cα 接触图 (≤ 8.5 Å，\(report.contacts.count) 对)", "Cα–Cα Contact Map (≤ 8.5 Å, \(report.contacts.count) pairs)"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.secondary)

                Chart {
                    ForEach(report.contacts) { c in
                        PointMark(
                            x: .value(L10n.t("残基 i"), c.resI),
                            y: .value(L10n.t("残基 j"), c.resJ)
                        )
                        .foregroundStyle(Color.teal.opacity(0.75))
                        .symbolSize(22)

                        PointMark(
                            x: .value(L10n.t("残基 i"), c.resJ),
                            y: .value(L10n.t("残基 j"), c.resI)
                        )
                        .foregroundStyle(Color.indigo.opacity(0.65))
                        .symbolSize(22)
                    }
                }
                .chartXScale(domain: 1...max(2, report.length))
                .chartYScale(domain: 1...max(2, report.length))
                .frame(minHeight: 200)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("Kyte-Doolittle 疏水性剖面 (窗口 = 7 aa)"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.secondary)

                Chart {
                    RuleMark(y: .value(L10n.t("中性线"), 0.0))
                        .foregroundStyle(Color.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    ForEach(report.hydropathyProfile, id: \.index) { pt in
                        LineMark(
                            x: .value(L10n.t("残基位置"), pt.index),
                            y: .value(L10n.t("KD 疏水指数"), pt.value)
                        )
                        .foregroundStyle(Color.orange)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                }
                .frame(minHeight: 200)
            }
        }
    }

    private var mutantScreeningView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t("输入单点或组合突变（每行一条，如 V13A 或 I15L + L19M），按疏水性/位阻/脯氨酸经验启发式模型 (empirical_heuristic) 进行快速初筛（不等同于 FoldX/Rosetta 全原子自由能计算）："))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            TextEditor(text: $mutantInputText)
                .font(.system(size: 11.5))
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(height: 64)
                .background(Color(NSColor.textBackgroundColor).opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                )

            ForEach(mutantResults) { m in
                VStack(alignment: .leading, spacing: 4) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            Text(m.mutationSpec)
                                .font(.system(size: 11.5, weight: .bold))
                                .monospacedDigit()
                                .frame(minWidth: 80, alignment: .leading)
                            Text(m.isValidWildType ? L10n.tr(String(format: "经验稳定分 %+.2f (代理)", m.empiricalDDGScore), String(format: "Empirical proxy %+.2f", m.empiricalDDGScore)) : L10n.t("校验失败"))
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundColor(!m.isValidWildType ? .red : (m.empiricalDDGScore <= 0 ? .green : .orange))
                            Spacer()
                            StudioMetricBadge(
                                label: "",
                                value: m.stabilityVerdict,
                                color: !m.isValidWildType ? .red : (m.empiricalDDGScore <= -0.4 ? .green : (m.empiricalDDGScore <= 0.5 ? .blue : .red))
                            )
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(m.mutationSpec)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .monospacedDigit()
                                Spacer()
                                Text(m.isValidWildType ? L10n.tr(String(format: "经验稳定分 %+.2f (代理)", m.empiricalDDGScore), String(format: "Empirical proxy %+.2f", m.empiricalDDGScore)) : L10n.t("校验失败"))
                                    .font(.system(size: 11))
                                    .monospacedDigit()
                                    .foregroundColor(!m.isValidWildType ? .red : (m.empiricalDDGScore <= 0 ? .green : .orange))
                            }
                            StudioMetricBadge(
                                label: "",
                                value: m.stabilityVerdict,
                                color: !m.isValidWildType ? .red : (m.empiricalDDGScore <= -0.4 ? .green : (m.empiricalDDGScore <= 0.5 ? .blue : .red))
                            )
                        }
                    }
                    if let warn = m.validationWarning, !warn.isEmpty {
                        Text(warn)
                            .font(.system(size: 10.5))
                            .foregroundColor(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .studioInnerBox(tint: m.isValidWildType ? nil : .red, paddingH: 8, paddingV: 6)
            }
        }
    }

    // MARK: - 6. 导入与导出辅助函数

    private func loadCDSFromPlasmid(item: PlasmidPoolItem, feature: SnapGeneFeature) {
        let fullSeq = BioSequence.clean(item.dnaInfo.sequence)
        guard let seg = feature.segments.first,
              seg.start >= 1, seg.end <= fullSeq.count, seg.start <= seg.end else { return }
        let startIdx = fullSeq.index(fullSeq.startIndex, offsetBy: seg.start - 1)
        let endIdx = fullSeq.index(fullSeq.startIndex, offsetBy: seg.end)
        var subDNA = String(fullSeq[startIdx..<endIdx])
        if feature.directionality == "2" {
            subDNA = BioSequence.reverseComplement(subDNA)
        }
        let codons = CodonTranslator.translateSequence(subDNA, readingFrameOffset: 0)
        let aaSeq = String(codons.map(\.aminoAcid).filter { $0 != "*" })
        if !aaSeq.isEmpty {
            importedPDBText = nil
            rawSequence = aaSeq
            appState.showToast(L10n.tr("已将「\(item.name) : \(feature.name)」翻译为 \(aaSeq.count) aa 蛋白质序列", "Translated \"\(item.name) : \(feature.name)\" to \(aaSeq.count) aa"))
        }
    }

    private func importStructureOrSequenceFile() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择 PDB / mmCIF 结构文件 (.pdb / .cif) 或 FASTA 氨基酸序列")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url,
           let content = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .ascii)) {
            let ext = url.pathExtension.lowercased()
            if ["pdb", "cif", "ent"].contains(ext) || content.contains("ATOM  ") || ProteinBiophysicsEngine.isMMCIFFormat(content) {
                importedPDBText = content
                let parsed = ProteinBiophysicsEngine.parsePDBResidues(content)
                if !parsed.isEmpty {
                    rawSequence = parsed.map(\.oneLetter).joined()
                }
                onlineSourceNote = ProteinBiophysicsEngine.isMMCIFFormat(content) ? "mmCIF (.cif)" : "PDB (.pdb)"
                appState.showToast(L10n.tr("已载入三维结构：\(url.lastPathComponent) (\(parsed.count) 残基)", "Loaded 3D structure: \(url.lastPathComponent) (\(parsed.count) residues)"))
            } else {
                importedPDBText = nil
                onlineSourceNote = nil
                rawSequence = ProteinBiophysicsEngine.cleanProteinSequence(content)
                appState.showToast(L10n.tr("已导入氨基酸序列：\(url.lastPathComponent)", "Imported amino acid sequence: \(url.lastPathComponent)"))
            }
        }
    }

    private func applyFetchedProteinResult(_ res: BioDatabaseFetchService.FetchedProteinStructureResult) {
        if res.format == "cif" || res.format == "pdb" {
            importedPDBText = res.contentText
            let parsed = ProteinBiophysicsEngine.parsePDBResidues(res.contentText)
            if !parsed.isEmpty {
                rawSequence = parsed.map(\.oneLetter).joined()
            }
            onlineSourceNote = "\(res.source) · \(res.identifier)"
            appState.showToast(L10n.tr("已从 \(res.source) 载入 \(res.identifier) (\(parsed.count) 残基)", "Loaded \(res.identifier) from \(res.source) (\(parsed.count) residues)"))
        } else {
            importedPDBText = nil
            rawSequence = ProteinBiophysicsEngine.cleanProteinSequence(res.contentText)
            onlineSourceNote = "\(res.source) · \(res.identifier)"
            appState.showToast(L10n.tr("已从 \(res.source) 载入序列 \(res.identifier) (\(rawSequence.count) aa)", "Loaded sequence \(res.identifier) from \(res.source) (\(rawSequence.count) aa)"))
        }
    }

    private func copyVinaConfig(report: ProteinBiophysicsReport) {
        let cfg = report.dockingBox.vinaConfigText
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(cfg, forType: .string)
        appState.showToast("已复制 AutoDock Vina / Smina 对接盒子配置 (vina_config.txt) 至剪贴板")
    }

    private func exportHTMLReport(report: ProteinBiophysicsReport) {
        recomputeMutants(wildTypeSequence: report.sequence)
        let box = report.dockingBox
        let html = FinderFileDropHelper.buildOfflineHTMLReport(
            title: L10n.t("蛋白质三维结构、LIGSITE 结合口袋与 Vina 对接盒子报告"),
            subtitle: L10n.tr("序列长度 \(report.length) aa · 环境 pH \(String(format: "%.1f", env.ph)) · 温度 \(String(format: "%.0f K", env.temperatureK))", "Length \(report.length) aa · pH \(String(format: "%.1f", env.ph)) · \(String(format: "%.0f K", env.temperatureK))"),
            credibilityBadge: report.healthCard.credibilitySummary,
            warnings: report.healthCard.warnings + [
                box.sourceNote,
                box.runtimeEstimateNote,
                L10n.t("点突变 ΔΔG 评估采用经验启发式模型 (empirical_heuristic：基于 Kyte-Doolittle 疏水性差异、残基质量位阻与脯氨酸罚分)，仅用于快速初筛，不等同于 FoldX / Rosetta 全原子能量函数。")
            ],
            metrics: [
                (L10n.t("氨基酸长度"), "\(report.length) aa"),
                (L10n.t("分子量 (MW)"), String(format: "%.2f kDa", report.molecularWeightDa / 1000.0)),
                (L10n.t("理论等电点 (pI)"), String(format: "%.2f", report.isoelectricPoint)),
                (L10n.t("平均疏水性 GRAVY"), String(format: "%+.3f", report.gravy)),
                (L10n.t("回旋半径 Rg"), String(format: "%.2f Å", report.radiusOfGyrationA)),
                (L10n.t("综合折叠质量 Q"), String(format: "%.1f / 100", report.compositeQScore)),
                (L10n.t("口袋 LIGSITE 评分"), String(format: "%.2f", report.pockets.first?.druggabilityScore ?? 0)),
                (L10n.t("Vina 盒子中心"), String(format: "(%.1f, %.1f, %.1f)", box.centerX, box.centerY, box.centerZ))
            ],
            tableHeaders: [L10n.t("突变组合"), L10n.t("经验稳定分 (代理)"), "ΔGRAVY", "ΔCharge", L10n.t("综合评分"), L10n.t("稳定性结论")],
            tableRows: mutantResults.map { m in
                [
                    m.mutationSpec,
                    String(format: "%+.2f", m.empiricalDDGScore),
                    String(format: "%+.3f", m.deltaGravy),
                    String(format: "%+.2f", m.deltaCharge),
                    String(format: "%.1f", m.compositeScore),
                    m.stabilityVerdict
                ]
            },
            extraPreBlockTitle: L10n.t("4. AutoDock Vina / Smina 对接配置文件 (vina_config.txt)"),
            extraPreBlockContent: box.vinaConfigText
        )
        FinderFileDropHelper.saveHTMLReport(
            htmlContent: html,
            defaultFileName: "Labworker_Protein_DockingBox_Report_\(report.length)aa.html"
        )
    }

    private func exportPDBFile(report: ProteinBiophysicsReport) {
        let pdb = ProteinBiophysicsEngine.exportPDB(report: report)
        FinderFileDropHelper.saveTextToFile(
            content: pdb,
            defaultFileName: "Labworker_Folded_Structure_\(report.length)aa.pdb",
            contentType: .plainText,
            toastPrefix: "已导出三维结构 PDB"
        )
    }
}

private struct ProteinOnlineFetchSheet: View {
    enum Source: String, CaseIterable, Identifiable {
        case rcsb = "RCSB PDB (.cif)"
        case alphafold = "AlphaFold DB / UniProt"
        var id: String { rawValue }
    }

    @Environment(\.appLanguage) private var appLanguage
    @Environment(\.dismiss) private var dismiss
    let onFetched: (BioDatabaseFetchService.FetchedProteinStructureResult) -> Void

    @State private var source: Source = .rcsb
    @State private var identifier: String = ""
    @State private var isFetching: Bool = false
    @State private var errorMessage: String? = nil

    var body: some View {
        let _ = appLanguage
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("在线拉取蛋白三维结构 (RCSB PDB / AlphaFold DB / UniProt)"))
                        .font(.system(size: 15, weight: .bold))
                    Text(L10n.t("自动优先拉取完整 mmCIF (.cif) 坐标，保留实验配体或 AlphaFold 逐残基 pLDDT 置信度"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(L10n.t("关闭")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            Divider()

            StudioSegmentedPicker(
                selection: $source,
                options: [
                    StudioSegmentedOption(value: Source.rcsb, title: Source.rcsb.rawValue, tint: .blue),
                    StudioSegmentedOption(value: Source.alphafold, title: Source.alphafold.rawValue, tint: .teal)
                ]
            )

            HStack(spacing: 8) {
                TextField(L10n.t(source == .rcsb ? "输入 4 位 PDB ID（如 1ATP、1UBQ）" : "输入 UniProt ID（如 P04637）"), text: $identifier)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5))
                StudioCompactPillButton(title: "示例", icon: "sparkles", tint: .blue) {
                    identifier = source == .rcsb ? "1ATP" : "P04637"
                }
            }

            if let err = errorMessage {
                Text(err)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.red)
                    .studioInnerBox(tint: .red, paddingH: 10, paddingV: 8)
            }

            StudioActionBar {
                StudioPrimaryActionButton(
                    title: isFetching ? "正在在线拉取..." : "拉取并载入工作台",
                    icon: "arrow.down.circle.fill",
                    tint: .indigo,
                    isLoading: isFetching,
                    isDisabled: identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isFetching
                ) {
                    isFetching = true
                    errorMessage = nil
                    let q = identifier
                    let src = source
                    Task {
                        do {
                            let res = src == .rcsb
                                ? try await BioDatabaseFetchService.fetchRCSBStructure(pdbID: q)
                                : try await BioDatabaseFetchService.fetchAlphaFoldOrUniProt(identifier: q)
                            await MainActor.run {
                                onFetched(res)
                                isFetching = false
                                dismiss()
                            }
                        } catch {
                            await MainActor.run {
                                errorMessage = error.localizedDescription
                                isFetching = false
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 560)
    }
}
