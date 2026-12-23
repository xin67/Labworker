import CloneStudioCore
import SwiftUI

/// DNA 序列处理、引物 Tm 测算与宿主密码子约束优化工作台
public struct SequenceToolsView: View {
    private enum SequenceToolMode: String, CaseIterable {
        case basicAndTm = "序列转换与 Tm 测算"
        case codonOptimization = "密码子与合成优化"
    }

    @Environment(\.appLanguage) private var appLanguage
    @ObservedObject private var vm = WorkspaceSessionManager.shared.sequenceToolVM
    @State private var toolMode: SequenceToolMode = .basicAndTm
    @State private var concentrationMode: TmCalculator.ConcentrationMode = .asymmetricExcess
    @State private var saltCorrectionMode: TmCalculator.SaltCorrectionMode = .santaLucia2004

    public init() {}

    private func recalculateTm() {
        let clean = TmCalculator.normalizeOligo(vm.inputSeq)
        guard !clean.isEmpty else {
            vm.tmResult = nil
            return
        }
        let mgMm = saltCorrectionMode == .owczarzy2008 ? 1.5 : 0.0
        let dntpMm = saltCorrectionMode == .owczarzy2008 ? 0.6 : 0.0
        vm.tmResult = TmCalculator.calculate(
            sequence: clean,
            naConcentration: 50.0,
            primerConcNanoMolar: 250.0,
            mgConcentration: mgMm,
            dntpConcentration: dntpMm,
            saltCorrection: saltCorrectionMode,
            concentrationMode: concentrationMode
        )
    }

    private var concentrationModeShortTitle: String {
        concentrationMode == .asymmetricExcess ? "非对称过量 (SnapGene)" : "等摩尔 (Primer3 C_T/4)"
    }

    private var saltCorrectionShortTitle: String {
        saltCorrectionMode == .santaLucia2004 ? "SantaLucia 2004 (50 mM Na⁺)" : "Owczarzy 2008 (1.5 mM Mg²⁺)"
    }

    public var body: some View {
        let _ = appLanguage
        StudioPageLayout(
            title: "序列工具与 Tm 测算",
            toolbar: [
                .action(
                    id: "clear_seqtools",
                    groupKey: nil,
                    title: "",
                    icon: "trash",
                    tint: .red,
                    isDisabled: toolMode == .basicAndTm && vm.inputSeq.isEmpty && vm.outputSeq.isEmpty && vm.tmResult == nil,
                    help: "清空序列工具输入与计算结果"
                ) {
                    vm.inputSeq = ""
                    vm.outputSeq = ""
                    vm.tmResult = nil
                }
            ]
        ) {
                StudioSegmentedPicker(
                    selection: $toolMode,
                    options: [
                        StudioSegmentedOption(value: SequenceToolMode.basicAndTm, title: SequenceToolMode.basicAndTm.rawValue, tint: .blue),
                        StudioSegmentedOption(value: SequenceToolMode.codonOptimization, title: SequenceToolMode.codonOptimization.rawValue, tint: .mint)
                    ]
                )

                if toolMode == .codonOptimization {
                    CodonOptimizationPanelView()
                } else {
                StudioCard(title: "输入序列 (5' → 3')") {
                    HStack(spacing: 8) {
                        StudioMetricBadge(label: L10n.t("长度"), value: "\(vm.cleanLength) bp", color: .blue)
                        StudioMetricBadge(label: "GC", value: "\(String(format: "%.0f", vm.cleanGC))%", color: .purple)
                    }
                } content: {
                    VStack(alignment: .leading, spacing: 12) {
                        SequenceEditorBox(
                            text: $vm.inputSeq,
                            placeholder: L10n.t("输入或粘贴 DNA 序列"),
                            minHeight: 100
                        )
                        
                        // Tm 浓度口径与盐校正模型选择（P2-1 / P2-2 透明暴露）
                        VStack(alignment: .leading, spacing: 8) {
                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .center, spacing: 10) {
                                    Text(L10n.t("Tm 浓度口径"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: true, vertical: false)
                                    StudioSegmentedPicker(
                                        selection: $concentrationMode,
                                        options: [
                                            StudioSegmentedOption(value: TmCalculator.ConcentrationMode.asymmetricExcess, title: "SnapGene / PCR 过量 (默认)", tint: .indigo),
                                            StudioSegmentedOption(value: TmCalculator.ConcentrationMode.equimolar, title: "Primer3 等摩尔 (C_T/4)", tint: .blue)
                                        ]
                                    )
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(L10n.t("Tm 浓度口径"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.secondary)
                                    StudioSegmentedPicker(
                                        selection: $concentrationMode,
                                        options: [
                                            StudioSegmentedOption(value: TmCalculator.ConcentrationMode.asymmetricExcess, title: "SnapGene / PCR 过量 (默认)", tint: .indigo),
                                            StudioSegmentedOption(value: TmCalculator.ConcentrationMode.equimolar, title: "Primer3 等摩尔 (C_T/4)", tint: .blue)
                                        ]
                                    )
                                }
                            }

                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .center, spacing: 10) {
                                    Text(L10n.t("盐校正模型"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: true, vertical: false)
                                    StudioSegmentedPicker(
                                        selection: $saltCorrectionMode,
                                        options: [
                                            StudioSegmentedOption(value: TmCalculator.SaltCorrectionMode.santaLucia2004, title: "SantaLucia 2004 (50 mM Na⁺)", tint: .teal),
                                            StudioSegmentedOption(value: TmCalculator.SaltCorrectionMode.owczarzy2008, title: "Owczarzy 2008 (+1.5 mM Mg²⁺)", tint: .orange)
                                        ]
                                    )
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(L10n.t("盐校正模型"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.secondary)
                                    StudioSegmentedPicker(
                                        selection: $saltCorrectionMode,
                                        options: [
                                            StudioSegmentedOption(value: TmCalculator.SaltCorrectionMode.santaLucia2004, title: "SantaLucia 2004 (50 mM Na⁺)", tint: .teal),
                                            StudioSegmentedOption(value: TmCalculator.SaltCorrectionMode.owczarzy2008, title: "Owczarzy 2008 (+1.5 mM Mg²⁺)", tint: .orange)
                                        ]
                                    )
                                }
                            }

                            Text(L10n.t("浓度口径说明：SnapGene 默认非对称过量 (C_eff = C_T) 较 Primer3 等摩尔 (C_T/4) 对非自互补引物偏高约 +1.6 ℃；Owczarzy 2008 默认按 50 mM Na⁺ / 1.5 mM Mg²⁺ / 0.6 mM dNTP 游离 Mg²⁺ 校正。"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .onChange(of: concentrationMode) { _, _ in
                            if vm.tmResult != nil { recalculateTm() }
                        }
                        .onChange(of: saltCorrectionMode) { _, _ in
                            if vm.tmResult != nil { recalculateTm() }
                        }

                        // 居左紧凑操作栏（测算主按钮 + 序列转换分段胶囊组）
                        StudioActionBar {
                            StudioPrimaryActionButton(
                                title: vm.isCalculating ? "计算中..." : "测算解链温度 (Tm)",
                                icon: "thermometer.medium",
                                tint: .orange,
                                isLoading: vm.isCalculating,
                                isDisabled: vm.cleanLength == 0
                            ) {
                                recalculateTm()
                            }
                            
                            StudioSegmentedPillGroup(
                                items: [
                                    StudioPillGroupItem(title: "反向互补", icon: "arrow.left.arrow.right", tint: .blue, action: vm.doReverseComplement),
                                    StudioPillGroupItem(title: "仅反向", icon: "arrow.uturn.backward", action: vm.doReverse),
                                    StudioPillGroupItem(title: "仅互补", icon: "arrow.up.arrow.down", action: vm.doComplement)
                                ]
                            )
                        }
                    }
                }
                
                if let tm = vm.tmResult {
                    StudioCard(title: "Tm 与二级结构热力学评估 (SantaLucia 2004 DP)") {
                        EmptyView()
                    } content: {
                        VStack(alignment: .leading, spacing: 10) {
                            StudioFlowLayout(horizontalSpacing: 10, verticalSpacing: 6) {
                                StudioMetricBadge(label: L10n.t("长度"), value: "\(tm.length) bp", color: .blue)
                                StudioMetricBadge(label: L10n.t("GC 含量"), value: "\(String(format: "%.1f", tm.gcPercent))%", color: .purple)
                                StudioMetricBadge(label: L10n.t("解链温度 Tm"), value: "\(String(format: "%.1f", tm.tm)) ℃", color: .red)
                                StudioMetricBadge(label: L10n.t("推荐退火 Ta"), value: "\(String(format: "%.1f", tm.recommendedTa)) ℃", color: .green)
                                StudioMetricBadge(label: L10n.t("浓度口径"), value: L10n.t(concentrationModeShortTitle), color: .indigo)
                                StudioMetricBadge(label: L10n.t("盐校正"), value: L10n.t(saltCorrectionShortTitle), color: .teal)
                            }
                            if !tm.warnings.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(tm.warnings, id: \.self) { warn in
                                        Label(warn, systemImage: "exclamationmark.triangle.fill")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.orange)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .studioInnerBox(tint: .orange, paddingH: 10, paddingV: 8)
                            }
                            PrimerCardView(
                                primer: PrimerItem(
                                    name: "Query-Oligo",
                                    fullSequence: vm.inputSeq,
                                    specificSequence: vm.inputSeq,
                                    tm: tm.tm,
                                    gcPercent: tm.gcPercent,
                                    targetPurpose: "序列工具单链热力学与二级结构评估"
                                )
                            )
                        }
                    }
                }
                
                if !vm.outputSeq.isEmpty {
                    StudioCard(title: "转换结果") {
                        StudioActionPillButton(title: "复制结果", icon: "doc.on.doc", tint: .blue, action: vm.copyOutput)
                    } content: {
                        Text(vm.outputSeq)
                            .font(.system(size: 13.5, weight: .medium))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .studioInnerBox(paddingH: 10, paddingV: 10)
                    }
                }
                }
        }
    }
}
