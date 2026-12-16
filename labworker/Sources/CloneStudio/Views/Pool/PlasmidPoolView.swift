import SwiftUI
import AppKit
import UniformTypeIdentifiers
import CloneStudioCore

/// 质粒池 (`PlasmidPool`) 与三维智能筛选工作台（100% 声明式流式自适应布局 `StudioFlowLayout`，窗口任意拉伸不溢出、不截断）
public struct PlasmidPoolView: View {
    @ObservedObject private var pool = PlasmidPoolManager.shared
    @ObservedObject private var appState = AppState.shared
    @State private var isDropTargeted: Bool = false
    @State private var inspectorFeatureFilter: PlasmidFeatureFilter = .targetGenes
    @State private var showAnnotationSheet: Bool = false
    @State private var annotationInitialItem: PlasmidPoolItem? = nil
    @State private var showDiagnosticDigestSheet: Bool = false
    @State private var showOnlineFetchSheet: Bool = false
    @State private var showClearPoolConfirm: Bool = false
    
    public init() {}
    
    public var body: some View {
        StudioPageLayout(
            title: "质粒池",
            toolbar: [
                .action(
                    title: "导入质粒",
                    icon: "folder.badge.plus",
                    tint: .blue,
                    isProminent: true,
                    help: "从 Finder 导入 .dna / .gb / .fasta / OpenCloning / SBOL3 或扫描文件夹",
                    action: presentImportFilesOrFolderPanel
                ),
                .action(
                    title: "在线拉取",
                    icon: "arrow.down.circle",
                    tint: .indigo,
                    help: "输入 Addgene ID 或 NCBI GenBank/RefSeq 登录号一键导入"
                ) {
                    showOnlineFetchSheet = true
                },
                .action(
                    title: "注释 FASTA",
                    icon: "wand.and.stars",
                    tint: .purple,
                    help: "使用本地千级元件库离线自动注释未知 FASTA / 质粒序列"
                ) {
                    annotationInitialItem = nil
                    showAnnotationSheet = true
                },
                .action(
                    title: "鉴定酶切",
                    icon: "scissors",
                    tint: .teal,
                    help: "对比空载与重组质粒，推荐 Top 3 诊断性限制酶切方案"
                ) {
                    showDiagnosticDigestSheet = true
                },
                .action(
                    id: "clear_pool",
                    title: "",
                    icon: "trash",
                    tint: .red,
                    isDisabled: pool.items.isEmpty,
                    help: "清空本地质粒池"
                ) {
                    showClearPoolConfirm = true
                }
            ]
        ) {
            AdaptiveTwoColumnWorkspace(breakpoint: 780, hasRight: pool.selectedItem != nil) {
                plasmidListCard
            } right: {
                if let selected = pool.selectedItem {
                    plasmidInspectorCard(selected)
                }
            }
        }
        .sheet(isPresented: $showAnnotationSheet) {
            PlasmidAutoAnnotationSheet(initialItem: annotationInitialItem)
        }
        .sheet(isPresented: $showDiagnosticDigestSheet) {
            DiagnosticDigestSheet(
                initialEmptyPlasmidID: pool.selectedItem?.id ?? pool.items.first?.id,
                initialRecombinantPlasmidID: pool.items.first(where: { $0.id != (pool.selectedItem?.id ?? pool.items.first?.id) })?.id
            )
        }
        .sheet(isPresented: $showOnlineFetchSheet) {
            OnlineDatabaseFetchSheet()
        }
        .confirmationDialog(
            L10n.t("确定要清空本地质粒池吗？"),
            isPresented: $showClearPoolConfirm,
            titleVisibility: .visible
        ) {
            Button(
                L10n.tr("清空全部 (\(pool.items.count) 个质粒)", "Clear All (\(pool.items.count) Plasmids)"),
                role: .destructive
            ) {
                pool.clearAll()
            }
            Button(L10n.t("取消"), role: .cancel) {}
        } message: {
            Text(L10n.t("此操作仅会清空 Labworker 内的质粒池索引列表，不会删除磁盘上的原始 .dna / .gb / .fasta 文件。"))
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            FinderFileDropHelper.extractAllFileURLs(from: providers) { urls in
                Task {
                    await pool.importFilesOrFolders(urls: urls)
                }
            }
        }
    }
    
    // MARK: - 左侧：三维筛选（载体 / 基因 / 抗性）与质粒列表
    private var plasmidListCard: some View {
        StudioCard(title: L10n.tr("质粒筛选与列表 (\(pool.filteredItems.count)/\(pool.items.count))", "Plasmid Filter & List (\(pool.filteredItems.count)/\(pool.items.count))")) {
            HStack(spacing: 8) {
                StudioMetricBadge(
                    label: L10n.t("共"),
                    value: L10n.tr("\(pool.items.count) 个", "\(pool.items.count)"),
                    color: .blue
                )
                if pool.isScanning {
                    ProgressView().controlSize(.small)
                }
                if pool.hasActiveFilters {
                    StudioSectionClearButton(
                        title: "重置筛选",
                        action: pool.resetAllFilters
                    )
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                // 1. 搜索框（简洁提示语，绝不截断）
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                    TextField(L10n.t("搜索质粒、载体、基因、抗性或酶切位点"), text: $pool.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                    if !pool.searchQuery.isEmpty {
                        Button(action: { pool.searchQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.t("清除搜索"))
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(
                    Capsule(style: .continuous)
                        .fill(StudioPalette.controlBg(isLight: appState.isLightAppearance))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(StudioPalette.controlBorder(isLight: appState.isLightAppearance), lineWidth: 1)
                        )
                )
                
                // 2. 三维动态筛选栏：载体 / 基因 / 抗性（全部采用 StudioFlowLayout 流式自动折行）
                VStack(alignment: .leading, spacing: 8) {
                    filterDimensionRow(
                        label: L10n.t("载体"),
                        icon: "circle.dashed",
                        options: pool.availableVectors,
                        selection: $pool.selectedVectorFilter,
                        tint: .blue
                    )
                    
                    filterDimensionRow(
                        label: L10n.t("基因"),
                        icon: "sparkles",
                        options: pool.availableGenes,
                        selection: $pool.selectedGeneFilter,
                        tint: .purple
                    )
                    
                    filterDimensionRow(
                        label: L10n.t("抗性"),
                        icon: "shield.lefthalf.filled",
                        options: pool.availableResistances,
                        selection: $pool.selectedResistanceFilter,
                        tint: .green
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .studioInnerBox(paddingH: 10, paddingV: 10)
                
                // 3. 质粒列表
                if pool.filteredItems.isEmpty {
                    if pool.items.isEmpty {
                        StudioEmptyStateView(
                            icon: "tray.and.arrow.down",
                            title: "本地质粒池为空",
                            subtitle: "导入或拖入 .dna / .gb / .fasta 文件与文件夹，或从 Addgene / NCBI 在线拉取",
                            tint: .blue,
                            dashedBorder: true
                        ) {
                            StudioActionPillButton(
                                title: "选择或拖入 .dna 质粒文件 / 文件夹",
                                icon: "folder.badge.plus",
                                tint: .blue,
                                isProminent: true,
                                action: presentImportFilesOrFolderPanel
                            )
                        }
                    } else {
                        StudioEmptyStateView(
                            icon: "line.3.horizontal.decrease.circle",
                            title: "未找到匹配的质粒",
                            subtitle: "没有质粒符合当前的「载体 / 基因 / 抗性」或搜索筛选条件",
                            tint: .secondary,
                            dashedBorder: true
                        ) {
                            StudioActionPillButton(
                                title: "重置全部筛选条件",
                                icon: "arrow.counterclockwise",
                                tint: .blue,
                                action: pool.resetAllFilters
                            )
                        }
                    }
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(pool.filteredItems) { item in
                            PlasmidPoolRowCard(
                                item: item,
                                isSelected: pool.selectedItem?.id == item.id,
                                pool: pool
                            )
                        }
                    }
                }
            }
        }
    }
    
    /// 单行筛选维度胶囊条（采用声明式 `StudioFlowLayout` 流式自动换行）
    private func filterDimensionRow(
        label: String,
        icon: String,
        options: [String],
        selection: Binding<String>,
        tint: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(tint)
                Text(label)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.secondary)
            }
            .frame(width: 48, alignment: .leading)
            .padding(.top, 3)
            
            StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(options, id: \.self) { opt in
                    let isSelected = (selection.wrappedValue.caseInsensitiveCompare(opt) == .orderedSame)
                    StudioCompactPillButton(
                        title: opt == "全部" ? L10n.t("全部") : opt,
                        tint: tint,
                        isProminent: isSelected
                    ) {
                        if isSelected && opt != "全部" {
                            selection.wrappedValue = "全部"
                        } else {
                            selection.wrappedValue = opt
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    /// 单个质粒列表卡片（独立子视图：支持 macOS 悬停反馈、动态强调色与 VoiceOver 选中语义）
    private struct PlasmidPoolRowCard: View {
        let item: PlasmidPoolItem
        let isSelected: Bool
        let pool: PlasmidPoolManager
        @Environment(\.studioAppearance) private var appearance
        @State private var isHovered: Bool = false

        var body: some View {
            let vectorName = item.resolvedVectorBackbone
            let genes = item.resolvedTargetGenes
            let resistances = item.resolvedResistances
            let isLight = appearance.isLightAppearance
            let accent = appearance.accentColor

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: item.dnaInfo.isCircular ? "circle.circle.fill" : "line.diagonal")
                        .foregroundColor(isSelected ? accent : .teal)
                        .font(.system(size: 14, weight: .bold))
                    
                    Text(item.name)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Text("\(item.dnaInfo.length) bp")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: true, vertical: false)
                    
                    StudioCompactPillButton(
                        title: "图谱",
                        icon: "eye.fill",
                        tint: accent
                    ) {
                        PlasmidWindowPresenter.shared.openPreviewWindow(
                            for: item.dnaInfo,
                            roleLabel: item.name,
                            highlightRange: nil
                        )
                    }

                    StudioCompactPillButton(
                        title: "",
                        icon: "trash",
                        tint: .secondary,
                        help: "从质粒池移除"
                    ) {
                        pool.removeItem(item)
                    }
                }
                
                StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    Button(action: {
                        pool.selectedVectorFilter = (pool.selectedVectorFilter == vectorName) ? "全部" : vectorName
                    }) {
                        StudioMetricBadge(label: L10n.t("载体"), value: vectorName, color: .blue)
                    }
                    .buttonStyle(.plain)
                    
                    ForEach(genes, id: \.self) { g in
                        Button(action: {
                            pool.selectedGeneFilter = (pool.selectedGeneFilter == g) ? "全部" : g
                        }) {
                            StudioMetricBadge(label: L10n.t("基因"), value: g, color: .purple)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    ForEach(resistances, id: \.self) { r in
                        Button(action: {
                            pool.selectedResistanceFilter = (pool.selectedResistanceFilter == r) ? "全部" : r
                        }) {
                            StudioMetricBadge(label: L10n.t("抗性"), value: r, color: .green)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                    .fill(
                        isSelected
                            ? accent.opacity(isLight ? 0.10 : 0.16)
                            : (isHovered
                                ? Color.primary.opacity(isLight ? 0.045 : 0.075)
                                : StudioPalette.controlSubtleBg(isLight: isLight))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                    .stroke(
                        isSelected
                            ? accent.opacity(0.55)
                            : (isHovered ? accent.opacity(0.24) : StudioPalette.cardBorder(isLight: isLight)),
                        lineWidth: isSelected ? 1.4 : 1.0
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .onHover { hovering in
                isHovered = hovering
            }
            .onTapGesture {
                pool.selectedItemID = item.id
            }
            .contextMenu {
                Button(L10n.t("送入单片段克隆（作为载体）")) { pool.sendToSingleCloneAsVector(item) }
                Button(L10n.t("送入单片段克隆（作为供体）")) { pool.sendToSingleCloneAsDonor(item) }
                Button(L10n.t("送入多片段克隆（作为载体）")) { pool.sendToMultiCloneAsVector(item) }
                Divider()
                Button(L10n.t("送入定点突变")) { pool.sendToMutagenesis(item) }
                Button(L10n.t("送入片段删除")) { pool.sendToFragmentDeletion(item) }
                Divider()
                Button(L10n.t("打开独立质粒图谱")) {
                    PlasmidWindowPresenter.shared.openPreviewWindow(for: item.dnaInfo, roleLabel: item.name, highlightRange: nil)
                }
                Button(L10n.t("从质粒池移除"), role: .destructive) { pool.removeItem(item) }
            }
        }
    }
    
    // MARK: - 右侧：选中质粒详情与图2风格双列对称胶囊派发面板
    private func plasmidInspectorCard(_ item: PlasmidPoolItem) -> some View {
        let vectorName = item.resolvedVectorBackbone
        let genes = item.resolvedTargetGenes
        let resistances = item.resolvedResistances
        let filteredFeatures = item.dnaInfo.features.filter { feat in
            guard !feat.segments.isEmpty else { return false }
            return inspectorFeatureFilter.matches(feat)
        }
        let displayedFeatures = filteredFeatures.isEmpty ? item.dnaInfo.features.filter { !$0.segments.isEmpty } : filteredFeatures
        
        return StudioCard(title: "选中质粒详情") {
            StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 4) {
                FinderRevealButton(filePath: item.dnaInfo.filePath, label: "Finder")
                StudioMenuPillButton(
                    title: "导出格式",
                    icon: "square.and.arrow.up",
                    tint: .teal,
                    help: "导出标准 GenBank (.gb)、OpenCloning (.json) 或 SBOL3 (.jsonld)"
                ) {
                    Button(L10n.t("导出 GenBank (.gb)")) {
                        let gb = SequenceFormatEngine.exportGenBank(info: item.dnaInfo, name: item.name)
                        FinderFileDropHelper.saveTextToFile(
                            content: gb,
                            defaultFileName: "\(item.name).gb",
                            contentType: .plainText,
                            toastPrefix: "已导出 GenBank 文件"
                        )
                    }
                    Button(L10n.t("导出 OpenCloning (.json)")) {
                        if let json = try? SequenceFormatEngine.exportOpenCloningJSON(info: item.dnaInfo, name: item.name) {
                            FinderFileDropHelper.saveTextToFile(
                                content: json,
                                defaultFileName: "\(item.name).opencloning.json",
                                contentType: .json,
                                toastPrefix: "已导出 OpenCloning JSON"
                            )
                        }
                    }
                    Button(L10n.t("导出 SBOL3 JSON-LD (.jsonld)")) {
                        if let jsonld = try? SequenceFormatEngine.exportSBOL3JSONLD(info: item.dnaInfo, name: item.name) {
                            FinderFileDropHelper.saveTextToFile(
                                content: jsonld,
                                defaultFileName: "\(item.name).sbol3.jsonld",
                                contentType: .json,
                                toastPrefix: "已导出 SBOL3 JSON-LD"
                            )
                        }
                    }
                }
                StudioActionPillButton(
                    title: "离线注释",
                    icon: "wand.and.stars",
                    tint: .purple,
                    help: "使用本地 Libraries.sqlite 自动重新注释该质粒特征"
                ) {
                    annotationInitialItem = item
                    showAnnotationSheet = true
                }
                StudioActionPillButton(
                    title: "查看图谱",
                    icon: "eye.fill",
                    tint: .blue,
                    isProminent: true
                ) {
                    PlasmidWindowPresenter.shared.openPreviewWindow(
                        for: item.dnaInfo,
                        roleLabel: item.name,
                        highlightRange: nil
                    )
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                // 1. 质粒完整名称与解析出的载体/基因/抗性概览（使用 StudioFlowLayout 流式自动换行，绝不截断右侧徽章）
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        StudioMetricBadge(label: L10n.t("载体"), value: vectorName, color: .blue)
                        if !genes.isEmpty {
                            StudioMetricBadge(label: L10n.t("基因"), value: genes.joined(separator: " / "), color: .purple)
                        }
                        if !resistances.isEmpty {
                            StudioMetricBadge(label: L10n.t("抗性"), value: resistances.joined(separator: " / "), color: .green)
                        }
                        StudioMetricBadge(label: L10n.t("全长"), value: "\(item.dnaInfo.length) bp", color: .teal)
                        StudioMetricBadge(label: "GC", value: String(format: "%.1f%%", item.gcPercent), color: .orange)
                        StudioMetricBadge(label: "", value: item.categoryTag, color: .indigo)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .studioInnerBox(paddingH: 10, paddingV: 10)
                
                // 2. 参考图2的双列对称胶囊按钮矩阵（一键送入各分子克隆模块）
                VStack(alignment: .leading, spacing: 7) {
                    Text(L10n.t("一键送入克隆模块"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        StudioActionPillButton(
                            title: "作为单片段载体",
                            icon: "circle.dashed",
                            tint: .blue,
                            fillWidth: true
                        ) {
                            pool.sendToSingleCloneAsVector(item)
                        }
                        
                        StudioActionPillButton(
                            title: "作为单片段供体",
                            icon: "arrow.down.forward.circle",
                            tint: .teal,
                            fillWidth: true
                        ) {
                            pool.sendToSingleCloneAsDonor(item)
                        }
                    }
                    
                    HStack(spacing: 8) {
                        StudioActionPillButton(
                            title: "作为多片段载体",
                            icon: "square.stack.3d.up",
                            tint: .indigo,
                            fillWidth: true
                        ) {
                            pool.sendToMultiCloneAsVector(item)
                        }
                        
                        StudioActionPillButton(
                            title: "送入定点突变",
                            icon: "wand.and.rays",
                            tint: .pink,
                            fillWidth: true
                        ) {
                            pool.sendToMutagenesis(item)
                        }
                    }
                    
                    HStack(spacing: 8) {
                        StudioActionPillButton(
                            title: "送入片段删除",
                            icon: "scissors",
                            tint: .purple,
                            fillWidth: true
                        ) {
                            pool.sendToFragmentDeletion(item)
                        }
                        
                        StudioActionPillButton(
                            title: "算用量",
                            icon: "function",
                            tint: .orange,
                            fillWidth: true,
                            help: "将载体长度送入重组用量计算器"
                        ) {
                            let calcVM = WorkspaceSessionManager.shared.calculatorVM
                            calcVM.vectorName = item.name
                            calcVM.vectorLengthKb = String(format: "%.2f", Double(item.dnaInfo.length) / 1000.0)
                            WorkspaceSessionManager.shared.bioCalculatorVM.selectedCategory = .cloningAndLigation
                            AppState.shared.selectedNav = .dnaCalculator
                            AppState.shared.showToast(L10n.tr("已将载体 \(item.name) (\(item.dnaInfo.length) bp) 送入用量计算器", "Sent vector \(item.name) (\(item.dnaInfo.length) bp) to Dosage Calculator"))
                        }
                    }
                }
                
                // 3. 唯一酶切位点（采用 StudioFlowLayout 流式自动换行，杜绝右侧截断）
                if !item.uniqueCutSites.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.tr("唯一酶切位点 (\(item.uniqueCutSites.count))", "Unique Cutters (\(item.uniqueCutSites.count))"))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.secondary)
                        
                        StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                            ForEach(item.uniqueCutSites.prefix(16), id: \.self) { site in
                                Text(site)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.orange.opacity(0.11))
                                    )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                
                // 4. 质粒特征列表（支持按目的基因 / 标签调控 / 骨架抗性 / 全部过滤，标题栏响应式自动折行）
                VStack(alignment: .leading, spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Text(L10n.tr("特征注释 (\(displayedFeatures.count))", "Features (\(displayedFeatures.count))"))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer()
                            StudioSegmentedPicker(
                                selection: $inspectorFeatureFilter,
                                options: PlasmidFeatureFilter.allCases.map {
                                    StudioSegmentedOption(value: $0, title: $0.shortTitle, tint: .purple)
                                }
                            )
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("特征注释 (\(displayedFeatures.count))", "Features (\(displayedFeatures.count))"))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.secondary)
                            StudioSegmentedPicker(
                                selection: $inspectorFeatureFilter,
                                options: PlasmidFeatureFilter.allCases.map {
                                    StudioSegmentedOption(value: $0, title: $0.shortTitle, tint: .purple)
                                }
                            )
                        }
                    }
                    
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(displayedFeatures) { feat in
                                let s = feat.segments.first?.start ?? 1
                                let e = feat.segments.last?.end ?? 1
                                let len = max(0, e - s + 1)
                                let dir = feat.directionality == "2" ? "←" : "→"
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(feat.name)
                                                .font(.system(size: 12.5, weight: .bold))
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                            Text(feat.type)
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundColor(.secondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    Capsule(style: .continuous)
                                                        .fill(Color.primary.opacity(0.07))
                                                )
                                                .fixedSize(horizontal: true, vertical: false)
                                        }
                                        Text("\(s)..\(e) · \(len) bp (\(dir))")
                                            .font(.system(size: 11.5))
                                            .monospacedDigit()
                                            .foregroundColor(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    
                                    if len >= 30 {
                                        StudioActionPillButton(
                                            title: "提取克隆",
                                            icon: "arrow.up.right.square",
                                            tint: .teal
                                        ) {
                                            extractFeatureToSingleClone(plasmid: item, feature: feat, start: s, end: e)
                                        }
                                        .fixedSize(horizontal: true, vertical: false)
                                    }
                                }
                                .studioInnerBox(paddingH: 10, paddingV: 7)
                            }
                        }
                    }
                    .frame(maxHeight: 290)
                }
                
                // 5. 关联分析记录 (AnalysisRun 跨模块实验溯源, P15)
                linkedAnalysisRunsSection(for: item)
            }
        }
    }
    
    @ViewBuilder
    private func linkedAnalysisRunsSection(for item: PlasmidPoolItem) -> some View {
        let linkedEntries = AnalysisRunIndexStore.entries(forPlasmidID: item.id, plasmidName: item.name)
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L10n.t("关联分析记录 (AnalysisRun 溯源)"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                Spacer()
                Text(L10n.tr("\(linkedEntries.count) 条", "\(linkedEntries.count)"))
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(.teal)
            }
            
            if linkedEntries.isEmpty {
                Text(L10n.t("暂无关联的 Sanger / WB / qPCR 分析导出记录；在对应模块关联该质粒并导出即可自动归档至此。"))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .studioInnerBox(paddingH: 10, paddingV: 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(linkedEntries.prefix(10)) { entry in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(entry.module)
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(.teal)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.teal.opacity(0.12)))
                                    Text(entry.createdAt, style: .date)
                                        .font(.system(size: 10.5))
                                        .monospacedDigit()
                                        .foregroundColor(.secondary)
                                    Text("v\(entry.schemaVersion)")
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundColor(.secondary)
                                }
                                Text(entry.summary)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            
                            FinderRevealButton(filePath: entry.sidecarFilePath, label: ".run.json")
                        }
                        .studioInnerBox(paddingH: 10, paddingV: 7)
                    }
                }
            }
        }
    }
    
    private func presentImportFilesOrFolderPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择 .dna / .fasta 文件或文件夹")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            let selectedURLs = panel.urls
            Task {
                await pool.importFilesOrFolders(urls: selectedURLs)
            }
        }
    }
    
    private func extractFeatureToSingleClone(plasmid: PlasmidPoolItem, feature: SnapGeneFeature, start: Int, end: Int) {
        let vm = WorkspaceSessionManager.shared.singleFragmentVM
        let seq = BioSequence.clean(plasmid.dnaInfo.sequence)
        guard start >= 1, end <= seq.count, start <= end else { return }
        vm.insertSourceDNAInfo = plasmid.dnaInfo
        vm.donorExtractSource = .byFeature
        vm.selectInsertFeature(id: feature.id)
        AppState.shared.selectedNav = .singleFragment
        AppState.shared.showToast(L10n.tr("已从「\(plasmid.name)」提取特征「\(feature.name)」(\(end - start + 1) bp) 至单片段克隆！", "Extracted feature \"\(feature.name)\" (\(end - start + 1) bp) from \(plasmid.name) into Single-Fragment Cloning!"))
    }
}
