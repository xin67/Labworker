import CloneStudioCore
import SwiftUI
import AppKit

/// 序列语法高亮组件（放大等宽字体至 13.5pt，精准区分同源臂、酶切位点与基因特异区）
public struct SequenceHighlightText: View {
    @Environment(\.appLanguage) private var appLanguage
    public let primer: PrimerItem
    
    public init(primer: PrimerItem) {
        self.primer = primer
    }
    
    public var body: some View {
        let _ = appLanguage
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("5'-")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.secondary)
                
                formattedSequence
                    .textSelection(.enabled)
                
                Text("-3'")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                StudioActionPillButton(
                    title: "",
                    icon: "doc.on.doc",
                    help: "复制引物完整序列 (5'→3')",
                    action: copySequence
                )
            }
            .padding(10)
            .background(Color(NSColor.textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
            )
            
            HStack(spacing: 14) {
                if !primer.homologyArm.isEmpty {
                    HStack(spacing: 5) {
                        Circle().fill(Color.blue).frame(width: 8, height: 8)
                        Text(L10n.tr("同源臂 (\(primer.homologyArm.count) bp)", "Homology Arm (\(primer.homologyArm.count) bp)"))
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                if let e = primer.enzymeName, let site = primer.enzymeSite, !site.isEmpty {
                    HStack(spacing: 5) {
                        Circle().fill(Color.red).frame(width: 8, height: 8)
                        Text("\(e) (\(site))")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                HStack(spacing: 5) {
                    Circle().fill(Color.primary).frame(width: 8, height: 8)
                    Text(L10n.t("特异结合区"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
    }
    
    @ViewBuilder
    private var formattedSequence: some View {
        let arm = primer.homologyArm.lowercased()
        let site = primer.enzymeSite?.lowercased() ?? ""
        let full = primer.fullSequence
        
        Text(buildAttributedString(arm: arm, site: site, full: full))
            .font(.system(size: 13.5, weight: .medium))
            .fixedSize(horizontal: false, vertical: true)
    }
    
    private func buildAttributedString(arm: String, site: String, full: String) -> AttributedString {
        var str = AttributedString()
        let fullLower = full.lowercased()
        
        var currentIndex = fullLower.startIndex
        
        if !arm.isEmpty && fullLower.hasPrefix(arm) {
            var armAttr = AttributedString(arm)
            armAttr.foregroundColor = .blue
            str.append(armAttr)
            currentIndex = fullLower.index(currentIndex, offsetBy: arm.count)
        }
        
        if !site.isEmpty && fullLower[currentIndex...].hasPrefix(site) {
            var siteAttr = AttributedString(site)
            siteAttr.foregroundColor = .red
            str.append(siteAttr)
            currentIndex = fullLower.index(currentIndex, offsetBy: site.count)
        }
        
        let remaining = String(full[currentIndex...]).uppercased()
        var remainAttr = AttributedString(remaining)
        remainAttr.foregroundColor = .primary
        str.append(remainAttr)
        
        return str
    }
    
    private func copySequence() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(primer.formattedSequence, forType: .string)
        AppState.shared.showToast(L10n.tr("已复制「\(primer.name)」引物序列", "Copied primer \"\(primer.name)\""))
    }
}

/// 成对引物快捷重命名工具条（放大字号与图2胶囊按钮层次）
public struct PrimerPairQuickRenameBar: View {
    public let pairTitle: String
    public let currentForwardName: String
    public let currentReverseName: String
    public let suggestedPrefix: String
    public let onApplyPrefix: (String) -> Void
    
    @State private var prefixText: String = ""
    
    public init(
        pairTitle: String = "成对引物改名",
        currentForwardName: String,
        currentReverseName: String,
        suggestedPrefix: String = "",
        onApplyPrefix: @escaping (String) -> Void
    ) {
        self.pairTitle = pairTitle
        self.currentForwardName = currentForwardName
        self.currentReverseName = currentReverseName
        self.suggestedPrefix = suggestedPrefix
        self.onApplyPrefix = onApplyPrefix
    }
    
    public init(
        pairLabel: String,
        currentPrefix: String,
        suggestedPrefix: String = "",
        onApplyPrefix: @escaping (String) -> Void
    ) {
        let cleanPrefix = PrimerItem.extractPairPrefix(from: currentPrefix)
        self.pairTitle = pairLabel
        self.currentForwardName = "\(cleanPrefix)-F"
        self.currentReverseName = "\(cleanPrefix)-R"
        self.suggestedPrefix = suggestedPrefix
        self.onApplyPrefix = onApplyPrefix
    }
    
    @Environment(\.appLanguage) private var appLanguage

    public var body: some View {
        let _ = appLanguage
        HStack(spacing: 10) {
            Text("\(L10n.t(pairTitle)):")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
                .fixedSize()
            
            TextField(L10n.t("引物前缀 (自动生成 -F / -R)"), text: $prefixText)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13, weight: .medium))
                .frame(minWidth: 140, maxWidth: 220)
                .onSubmit {
                    applyRename()
                }
            
            StudioSegmentedPillGroup(items: {
                var arr: [StudioPillGroupItem] = [
                    StudioPillGroupItem(
                        title: "成对改名",
                        icon: "pencil",
                        tint: .accentColor,
                        isDisabled: prefixText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        action: applyRename
                    )
                ]
                if !suggestedPrefix.isEmpty && PrimerItem.extractPairPrefix(from: currentForwardName) != suggestedPrefix {
                    arr.append(
                        StudioPillGroupItem(
                            title: L10n.tr("设为 \(suggestedPrefix)", "Set \(suggestedPrefix)")
                        ) {
                            prefixText = suggestedPrefix
                            onApplyPrefix(suggestedPrefix)
                        }
                    )
                }
                return arr
            }())
            
            Spacer(minLength: 4)
            
            Text("\(currentForwardName) / \(currentReverseName)")
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.accentColor.opacity(0.18), lineWidth: 0.8)
                )
        )
        .onAppear {
            if prefixText.isEmpty {
                prefixText = PrimerItem.extractPairPrefix(from: currentForwardName)
            }
        }
        .onChange(of: currentForwardName) { _, newVal in
            prefixText = PrimerItem.extractPairPrefix(from: newVal)
        }
    }
    
    private func applyRename() {
        let clean = PrimerItem.extractPairPrefix(from: prefixText)
        guard !clean.isEmpty else { return }
        prefixText = clean
        onApplyPrefix(clean)
    }
}

/// 线程安全的引物二级结构与全长 Tm 渲染缓存（严格不改动核心热力学算法，仅避免 SwiftUI 重复渲染时主线程重复执行 DP）
private enum PrimerCardThermoCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var singleCache: [String: PrimerQualityEngine.SinglePrimerReport] = [:]
    nonisolated(unsafe) private static var heterodimerCache: [String: PrimerQualityEngine.StructureResult] = [:]
    nonisolated(unsafe) private static var pairCache: [String: PrimerQualityEngine.PrimerPairReport] = [:]
    nonisolated(unsafe) private static var tmResultCache: [String: TmCalculator.Result] = [:]
    private static let maxEntries = 512

    @MainActor
    private static func conditionSignature(for appState: AppState) -> String {
        String(
            format: "%.2f|%.2f|%.2f|%.2f|%.2f",
            appState.primerMvConc,
            appState.primerMgConc,
            appState.primerDntpConc,
            appState.primerHairpinAlertDg,
            appState.primerDimerAlertDg
        )
    }

    static func tmResult(for sequence: String) -> TmCalculator.Result {
        lock.lock()
        if let hit = tmResultCache[sequence] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let computed = TmCalculator.calculate(sequence: sequence)
        lock.lock()
        if tmResultCache.count >= maxEntries {
            tmResultCache.removeAll(keepingCapacity: true)
        }
        tmResultCache[sequence] = computed
        lock.unlock()
        return computed
    }

    static func fullLengthTm(for sequence: String) -> Double {
        tmResult(for: sequence).tm
    }

    @MainActor
    static func singleReport(
        for sequence: String,
        appState: AppState
    ) -> PrimerQualityEngine.SinglePrimerReport {
        let key = "\(sequence)#\(conditionSignature(for: appState))"
        lock.lock()
        if let hit = singleCache[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let computed = appState.evaluatePrimerQuality(sequence)
        lock.lock()
        if singleCache.count >= maxEntries {
            singleCache.removeAll(keepingCapacity: true)
        }
        singleCache[key] = computed
        lock.unlock()
        return computed
    }

    @MainActor
    static func heterodimer(
        _ seqA: String,
        _ seqB: String,
        appState: AppState
    ) -> PrimerQualityEngine.StructureResult {
        let key = "\(seqA)|\(seqB)#\(conditionSignature(for: appState))"
        lock.lock()
        if let hit = heterodimerCache[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let computed = PrimerQualityEngine.calcDimer(
            seqA,
            seqB,
            conditions: appState.primerThermoConditions,
            dgAlertThreshold: appState.primerDimerAlertDg
        )
        lock.lock()
        if heterodimerCache.count >= maxEntries {
            heterodimerCache.removeAll(keepingCapacity: true)
        }
        heterodimerCache[key] = computed
        lock.unlock()
        return computed
    }

    @MainActor
    static func pairReport(
        forward: String,
        reverse: String,
        appState: AppState
    ) -> PrimerQualityEngine.PrimerPairReport {
        let key = "\(forward)|\(reverse)#\(conditionSignature(for: appState))"
        lock.lock()
        if let hit = pairCache[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let computed = appState.evaluatePrimerPairQuality(forward: forward, reverse: reverse)
        lock.lock()
        if pairCache.count >= maxEntries {
            pairCache.removeAll(keepingCapacity: true)
        }
        pairCache[key] = computed
        lock.unlock()
        return computed
    }
}

/// 引物展示卡片（放大字号 + 图2风格胶囊操作栏 + primer3 二级结构风险徽章与可展开碱基配对示意图）
public struct PrimerCardView: View {
    public let primer: PrimerItem
    public var partnerPrimer: PrimerItem? = nil
    public var onPairedRename: ((String) -> Void)? = nil
    public var onSingleRename: ((String) -> Void)? = nil
    
    @ObservedObject private var appState = AppState.shared
    @State private var isAdded: Bool = false
    @State private var isEditingName: Bool = false
    @State private var draftNameText: String = ""
    @State private var isShowingStructureDiagram: Bool = false
    
    public init(
        primer: PrimerItem,
        partnerPrimer: PrimerItem? = nil,
        onPairedRename: ((String) -> Void)? = nil,
        onSingleRename: ((String) -> Void)? = nil
    ) {
        self.primer = primer
        self.partnerPrimer = partnerPrimer
        self.onPairedRename = onPairedRename
        self.onSingleRename = onSingleRename
    }
    
    private var fullLengthTm: Double? {
        guard !primer.homologyArm.isEmpty, primer.fullSequence.count > primer.homologyArm.count else {
            return nil
        }
        return PrimerCardThermoCache.fullLengthTm(for: primer.fullSequence)
    }
    
    private var qualityReport: PrimerQualityEngine.SinglePrimerReport {
        PrimerCardThermoCache.singleReport(for: primer.fullSequence, appState: appState)
    }
    
    private var heterodimerResult: PrimerQualityEngine.StructureResult? {
        guard let partner = partnerPrimer else { return nil }
        return PrimerCardThermoCache.heterodimer(
            primer.fullSequence,
            partner.fullSequence,
            appState: appState
        )
    }
    
    private func riskTint(_ risk: PrimerQualityEngine.RiskLevel) -> Color {
        switch risk {
        case .safe: return .green
        case .moderate: return .orange
        case .high: return .red
        }
    }
    
    public var body: some View {
        let qc = qualityReport
        let het = heterodimerResult
        let risk: PrimerQualityEngine.RiskLevel = het.map { max(qc.overallRisk, $0.riskLevel) } ?? qc.overallRisk
        let isLight = appState.isLightAppearance
        return VStack(alignment: .leading, spacing: 10) {
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 6) {
                Text(primer.name)
                    .font(.system(size: 14.5, weight: .bold))
                    .monospacedDigit()
                
                if onPairedRename != nil || onSingleRename != nil {
                    StudioCompactPillButton(title: "改名", icon: "pencil", tint: .accentColor) {
                        draftNameText = onPairedRename != nil
                            ? PrimerItem.extractPairPrefix(from: primer.name)
                            : primer.name
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isEditingName.toggle()
                        }
                    }
                }
                
                StudioMetricBadge(label: "", value: "\(primer.length) bp", color: .secondary)
                
                if let tm = primer.tm {
                    let labelPrefix = primer.homologyArm.isEmpty ? "Tm" : L10n.t("退火")
                    StudioMetricBadge(label: labelPrefix, value: "\(String(format: "%.1f", tm))℃", color: .orange)
                }
                
                if let fullTm = fullLengthTm {
                    StudioMetricBadge(label: L10n.t("全长"), value: "\(String(format: "%.0f", fullTm.rounded()))℃", color: .blue)
                }
                
                if let gc = primer.gcPercent {
                    StudioMetricBadge(label: "GC", value: "\(String(format: "%.0f", gc))%", color: .purple)
                }
                
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isShowingStructureDiagram.toggle()
                    }
                } label: {
                    StudioMetricBadge(
                        label: L10n.t("二级结构"),
                        value: L10n.tr("\(risk.rawValue) (发夹 \(String(format: "%.1f", qc.hairpin.dg)) / 二聚 \(String(format: "%.1f", qc.homodimer.dg)))", "\(L10n.t(risk.rawValue)) (Hairpin \(String(format: "%.1f", qc.hairpin.dg)) / Dimer \(String(format: "%.1f", qc.homodimer.dg)))"),
                        color: riskTint(risk)
                    )
                }
                .buttonStyle(.plain)
                .help(L10n.t("点击展开/收起 primer3 发夹与二聚体 ΔG、Tm 及碱基配对示意图"))
            }
            
            if isEditingName {
                HStack(spacing: 8) {
                    TextField(L10n.t(onPairedRename != nil ? "输入成对前缀" : "输入新名称"), text: $draftNameText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .frame(maxWidth: 220)
                        .onSubmit {
                            commitPairedOrSingleRename()
                        }
                    
                    StudioSegmentedPillGroup(items: {
                        var items: [StudioPillGroupItem] = []
                        if let pairedAction = onPairedRename {
                            items.append(
                                StudioPillGroupItem(title: "成对应用 (-F/-R)", tint: .accentColor) {
                                    let prefix = PrimerItem.extractPairPrefix(from: draftNameText)
                                    if !prefix.isEmpty {
                                        pairedAction(prefix)
                                        isEditingName = false
                                    }
                                }
                            )
                        }
                        if let singleAction = onSingleRename {
                            items.append(
                                StudioPillGroupItem(title: "仅改此条") {
                                    let clean = draftNameText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !clean.isEmpty {
                                        singleAction(clean)
                                        isEditingName = false
                                    }
                                }
                            )
                        }
                        items.append(
                            StudioPillGroupItem(title: "取消", tint: .secondary) {
                                isEditingName = false
                            }
                        )
                        return items
                    }())
                    
                    Spacer()
                }
            }
            
            SequenceHighlightText(primer: primer)
            
            let tmWarnings: [String] = {
                let targetSeq = primer.specificSequence.isEmpty ? primer.fullSequence : primer.specificSequence
                var warns = PrimerCardThermoCache.tmResult(for: targetSeq).warnings
                if fullLengthTm != nil && targetSeq != primer.fullSequence {
                    warns.append(contentsOf: PrimerCardThermoCache.tmResult(for: primer.fullSequence).warnings)
                }
                return warns
            }()
            let structureWarnings: [String] = {
                var seen = Set<String>()
                var out: [String] = []
                for w in tmWarnings + qc.hairpin.warnings + qc.homodimer.warnings + (het?.warnings ?? []) {
                    if seen.insert(w).inserted {
                        out.append(w)
                    }
                }
                return out
            }()
            if !structureWarnings.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(structureWarnings, id: \.self) { warn in
                        Label(warn, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .studioInnerBox(tint: .orange, paddingH: 8, paddingV: 6)
            }
            
            if isShowingStructureDiagram {
                secondaryStructureDrawerView(qc: qc, het: het)
            }
            
            HStack(spacing: 8) {
                if !primer.targetPurpose.isEmpty {
                    Text(primer.targetPurpose)
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                StudioActionPillButton(
                    title: "配对图",
                    icon: isShowingStructureDiagram ? "chevron.up.circle" : "waveform.path.ecg",
                    tint: riskTint(risk),
                    isProminent: false,
                    help: isShowingStructureDiagram ? "收起二级结构配对示意图" : "展开查看引物二级结构配对示意图"
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isShowingStructureDiagram.toggle()
                    }
                }
                StudioActionPillButton(
                    title: isAdded ? "已入池" : "入池",
                    icon: isAdded ? "checkmark.circle.fill" : "cart.badge.plus",
                    tint: isAdded ? .green : .accentColor,
                    isProminent: true,
                    help: isAdded ? "已加入引物合成购物车" : "将该引物加入合成引物池"
                ) {
                    AppState.shared.addPrimerToCart(primer)
                    isAdded = true
                }
            }
        }
        .padding(12)
        .background(StudioPalette.cardBg(isLight: isLight))
        .clipShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                .stroke(StudioPalette.cardBorder(isLight: isLight), lineWidth: 1)
        )
    }
    
    @ViewBuilder
    private func secondaryStructureDrawerView(
        qc: PrimerQualityEngine.SinglePrimerReport,
        het: PrimerQualityEngine.StructureResult?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            StudioFlowLayout(horizontalSpacing: 10, verticalSpacing: 6) {
                Text(L10n.t("缓冲液离子条件:"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                
                HStack(spacing: 4) {
                    Text("Mg²⁺")
                        .font(.system(size: 11, weight: .medium))
                    Slider(value: $appState.primerMgConc, in: 0.0...6.0, step: 0.1)
                        .frame(width: 75)
                    Text(String(format: "%.1f mM", appState.primerMgConc))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                }
                
                HStack(spacing: 4) {
                    Text("dNTP")
                        .font(.system(size: 11, weight: .medium))
                    Slider(value: $appState.primerDntpConc, in: 0.0...4.0, step: 0.1)
                        .frame(width: 75)
                    Text(String(format: "%.1f mM", appState.primerDntpConc))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                }
                
                let eqMm = appState.primerThermoConditions.equivalentMonovalentMolar * 1000.0
                StudioMetricBadge(
                    label: L10n.t("等效 [Na+]"),
                    value: String(format: "%.0f mM", eqMm),
                    color: .teal
                )
            }
            
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260, maximum: 540), spacing: 8)], spacing: 8) {
                structureDetailCard(
                    title: "发夹结构 (calc_hairpin)",
                    result: qc.hairpin
                )
                structureDetailCard(
                    title: "自二聚体 (calc_homodimer)",
                    result: qc.homodimer
                )
                if let het = het, let partner = partnerPrimer {
                    structureDetailCard(
                        title: L10n.tr("异二聚体 (vs \(partner.name))", "Heterodimer (vs \(partner.name))"),
                        result: het
                    )
                }
            }
        }
        .studioInnerBox(paddingH: 10, paddingV: 10)
    }
    
    @ViewBuilder
    private func structureDetailCard(
        title: String,
        result: PrimerQualityEngine.StructureResult
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                StudioMetricBadge(
                    label: "",
                    value: L10n.t(result.riskLevel.rawValue),
                    color: riskTint(result.riskLevel)
                )
                if result.structureFound {
                    StudioMetricBadge(
                        label: "ΔG",
                        value: String(format: "%.2f kcal/mol", result.dg),
                        color: riskTint(result.riskLevel)
                    )
                    StudioMetricBadge(
                        label: "Tm",
                        value: String(format: "%.1f℃", result.tm),
                        color: .blue
                    )
                    if result.threePrimeAnchored {
                        StudioMetricBadge(
                            label: L10n.t("告警"),
                            value: "3'端参与配对",
                            color: .red
                        )
                    }
                }
            }
            
            if result.structureFound && !result.asciiStructure.isEmpty {
                ZStack(alignment: .topTrailing) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        StudioAlignedCharGridView(text: result.asciiStructure, fontSize: 11)
                    }
                    StudioCompactPillButton(title: "复制", icon: "doc.on.doc", tint: .blue) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(result.asciiStructure, forType: .string)
                        AppState.shared.showToast("已复制配对结构图")
                    }
                    .padding(5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                        .fill(Color(NSColor.textBackgroundColor))
                )
            } else {
                Text(L10n.t("未检出显著二级结构 (ΔG ≈ 0.0 kcal/mol)"))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .studioInnerBox(paddingH: 8, paddingV: 8)
    }
    
    private func commitPairedOrSingleRename() {
        let trimmed = draftNameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let pairedAction = onPairedRename {
            pairedAction(PrimerItem.extractPairPrefix(from: trimmed))
        } else if let singleAction = onSingleRename {
            singleAction(trimmed)
        }
        isEditingName = false
    }
}

/// 成对引物 (Forward × Reverse) 异二聚体与配对质量摘要条（默认收起配对图）
public struct PrimerPairDimerSummaryBar: View {
    public let forwardPrimer: PrimerItem
    public let reversePrimer: PrimerItem
    
    @ObservedObject private var appState = AppState.shared
    @State private var isExpanded: Bool = false
    
    public init(forwardPrimer: PrimerItem, reversePrimer: PrimerItem) {
        self.forwardPrimer = forwardPrimer
        self.reversePrimer = reversePrimer
    }
    
    private var pairReport: PrimerQualityEngine.PrimerPairReport {
        PrimerCardThermoCache.pairReport(
            forward: forwardPrimer.fullSequence,
            reverse: reversePrimer.fullSequence,
            appState: appState
        )
    }
    
    private func riskTint(_ risk: PrimerQualityEngine.RiskLevel) -> Color {
        switch risk {
        case .safe: return .green
        case .moderate: return .orange
        case .high: return .red
        }
    }
    
    public var body: some View {
        let rep = pairReport
        let het = rep.heterodimer
        return VStack(alignment: .leading, spacing: 6) {
            StudioFlowLayout(horizontalSpacing: 8, verticalSpacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "link.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(riskTint(rep.overallRisk))
                    Text(L10n.t("F/R 对间异二聚体 (calc_dimer):"))
                        .font(.system(size: 11.5, weight: .semibold))
                }
                
                StudioMetricBadge(
                    label: L10n.t("对间风险"),
                    value: L10n.t(het.riskLevel.rawValue),
                    color: riskTint(het.riskLevel)
                )
                
                if het.structureFound {
                    StudioMetricBadge(
                        label: "ΔG",
                        value: String(format: "%.2f kcal/mol", het.dg),
                        color: riskTint(het.riskLevel)
                    )
                    StudioMetricBadge(
                        label: L10n.t("二聚体 Tm"),
                        value: String(format: "%.1f℃", het.tm),
                        color: .blue
                    )
                    if het.threePrimeAnchored {
                        StudioMetricBadge(
                            label: L10n.t("注意"),
                            value: "3'端交叉互补",
                            color: .red
                        )
                    }
                } else {
                    Text(L10n.t("无显著交叉二聚体"))
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                
                if het.structureFound {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isExpanded.toggle()
                        }
                    } label: {
                        Text(L10n.t(isExpanded ? "收起 F×R 配对图" : "查看 F×R 配对图"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
            
            if isExpanded && het.structureFound {
                ZStack(alignment: .topTrailing) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        StudioAlignedCharGridView(text: het.asciiStructure, fontSize: 11)
                    }
                    StudioCompactPillButton(title: "复制", icon: "doc.on.doc", tint: .blue) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(het.asciiStructure, forType: .string)
                        AppState.shared.showToast("已复制 F×R 配对图")
                    }
                    .padding(5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                        .fill(Color(NSColor.textBackgroundColor))
                )
            }
        }
        .studioInnerBox(tint: riskTint(rep.overallRisk), paddingH: 10, paddingV: 7)
    }
}
