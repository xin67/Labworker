import Foundation

/// 慢病毒 shRNA / siRNA 透明序列启发式预筛评分引擎
/// 基于 Pol III 终止信号检测（Bogenhagen & Brown 1981）、双链末端热力学不对称性与反义链第 10 位 Ago2 裂解区偏好；
/// 并非完整的 Reynolds 8 规则、Ui-Tei 或 Amarzguioui 模型复现。
public struct ShRNAScoringEngine {
    
    /// 对 19~21 nt shRNA Sense 链序列进行透明启发式预筛打分
    /// 坐标对齐说明：反义引导链 (Antisense) 5' 端对应 Sense 链 3' 端（第 L 位）；
    /// 因此反义链第 10 位 Ago2 裂解中心恒定对应 Sense 链 0-based 索引 `L - 10`（19-nt 时为 Sense 第 10 位，21-nt 时为 Sense 第 12 位）。
    /// - Parameters:
    ///   - sequence: 靶向 Sense 序列 (通常 19~21nt)
    ///   - loop: 发夹环序列 (默认 CTCGAG，用于联检 Antisense 链及拼接边界 TTTT)
    /// - Returns: TargetScore 综合评分与诊断标签
    public static func evaluate(sequence: String, loop: String = ShRNADesigner.defaultLoop) -> TargetScore {
        let cleanSeq = BioSequence.clean(sequence)
        guard cleanSeq.count >= 15 else {
            return TargetScore(
                score: 20.0,
                tier: .poor,
                gcPercent: 0.0,
                summary: L10n.t("序列过短（通常需 19~21 bp）"),
                tags: [ScoreTag(name: L10n.t("序列过短"), points: -50, type: .penalty)],
                fatalWarning: L10n.t("序列长度不足 15 bp")
            )
        }
        
        var rawScore: Double = 70.0
        var tags: [ScoreTag] = []
        var fatalWarning: String? = nil
        
        // 1. Pol III 转录终止信号检查 (含 Sense TTTT、Sense AAAA->Antisense TTTT 以及 Sense-Loop-Antisense 边界 TTTT)
        let cleanLoop = BioSequence.clean(loop)
        let antisense = BioSequence.reverseComplement(cleanSeq)
        let hairpinTranscript = cleanSeq + cleanLoop + antisense
        if cleanSeq.contains("TTTT") {
            tags.append(ScoreTag(name: L10n.t("⚠️ 含Pol III终止信号TTTT"), points: -40, type: .fatal))
            fatalWarning = L10n.t("Sense链含 4 个及以上连续 T，在 pLKO.1 载体中会导致转录提前终止无法形成发夹")
            rawScore -= 40.0
        } else if cleanSeq.contains("AAAA") {
            tags.append(ScoreTag(name: L10n.t("⚠️ Sense含AAAA (反义链产生Pol III终止信号TTTT)"), points: -40, type: .fatal))
            fatalWarning = L10n.t("Sense链含 4 个及以上连续 A，其互补反义链将形成 TTTT，导致 pLKO.1/U6 Pol III 转录提前终止")
            rawScore -= 40.0
        } else if hairpinTranscript.contains("TTTT") {
            tags.append(ScoreTag(name: L10n.t("⚠️ 发夹连接处产生Pol III终止信号TTTT"), points: -40, type: .fatal))
            fatalWarning = L10n.t("Sense–Loop–Antisense 拼接处形成连续 4 个 T，会导致 Pol III 转录提前终止")
            rawScore -= 40.0
        }
        
        // 2. 末端热力学不对称性：Sense 链 3' 端 (对应反义引导链 5' 第 1 位)
        // 反义链 5' 端低稳定性 (A/T 富集) 有利于 Ago2/RISC 优先装载反义链作为引导链
        if let lastBase = cleanSeq.suffix(1).first {
            switch lastBase {
            case "A":
                tags.append(ScoreTag(name: L10n.t("3'端A热力学极佳 (RISC优先加载反义链)"), points: 15, type: .bonus))
                rawScore += 15.0
            case "T":
                tags.append(ScoreTag(name: L10n.t("3'端T热力学良好 (促进反义链装载)"), points: 12, type: .bonus))
                rawScore += 12.0
            case "G", "C":
                tags.append(ScoreTag(name: L10n.t("3'端G/C稳定性过高 (降低反义链选择效率)"), points: -10, type: .penalty))
                rawScore -= 10.0
            default:
                break
            }
        }
        
        // 3. 热力学不对称性：Sense 链 5' 端 (反义链 3' 端)
        // Sense 5' 端稳定性高(G/C)有助于抑制无功能的过客链装载进 RISC
        if let firstBase = cleanSeq.prefix(1).first {
            switch firstBase {
            case "G", "C":
                tags.append(ScoreTag(name: L10n.t("5'端G/C高稳定性 (抑制过客链装载)"), points: 8, type: .bonus))
                rawScore += 8.0
            case "A", "T":
                tags.append(ScoreTag(name: L10n.t("5'端A/T较弱 (可能存在微量过客链干扰)"), points: -5, type: .penalty))
                rawScore -= 5.0
            default:
                break
            }
        }
        
        // 4. Ago2 催化中心裂解位点（按反义引导链 5'->3' 第 10 位对齐，消除 19-nt 与 21-nt 坐标漂移）
        // Sense 长度 L 时：反义链第 10 位配对 Sense 链 0-based 索引 `L - 10`（L=19 -> Sense pos10；L=21 -> Sense pos12）
        if cleanSeq.count >= 10 {
            let cleavageOffset0 = cleanSeq.count - 10
            let cleavageSensePos1 = cleavageOffset0 + 1
            let cleavageIdx = cleanSeq.index(cleanSeq.startIndex, offsetBy: cleavageOffset0)
            let cleavageBase = cleanSeq[cleavageIdx]
            if cleavageBase == "A" || cleavageBase == "T" {
                tags.append(ScoreTag(
                    name: L10n.tr(
                        "反义链第10位(Sense第\(cleavageSensePos1)位)裂解中心A/T偏好",
                        "Antisense pos10 (Sense pos\(cleavageSensePos1)) A/T cleavage preference"
                    ),
                    points: 8,
                    type: .bonus
                ))
                rawScore += 8.0
            } else {
                tags.append(ScoreTag(
                    name: L10n.tr(
                        "反义链第10位(Sense第\(cleavageSensePos1)位)G/C较难裂解释放",
                        "Antisense pos10 (Sense pos\(cleavageSensePos1)) G/C cleavage penalty"
                    ),
                    points: -4,
                    type: .penalty
                ))
                rawScore -= 4.0
            }
        }
        
        // 5. GC 含量评估 (35%~55% 易于双链解旋与 RISC 组装)
        let gc = BioSequence.gcContent(cleanSeq)
        if gc >= 35.0 && gc <= 50.0 {
            tags.append(ScoreTag(name: L10n.tr("GC理想 (\(Int(gc))%) 便于解旋", "Optimal GC (\(Int(gc))%) for unwinding"), points: 12, type: .bonus))
            rawScore += 12.0
        } else if gc > 50.0 && gc <= 55.0 {
            tags.append(ScoreTag(name: L10n.tr("GC适中 (\(Int(gc))%)", "Moderate GC (\(Int(gc))%)"), points: 6, type: .bonus))
            rawScore += 6.0
        } else if (gc >= 30.0 && gc < 35.0) || (gc > 55.0 && gc <= 65.0) {
            tags.append(ScoreTag(name: L10n.tr("GC略偏离最佳区间 (\(Int(gc))%)", "Suboptimal GC (\(Int(gc))%)"), points: 0, type: .penalty))
        } else {
            tags.append(ScoreTag(name: L10n.tr("极端GC (\(Int(gc))%) 影响Dicer加工或解旋", "Extreme GC (\(Int(gc))%) impairs Dicer processing"), points: -25, type: .penalty))
            rawScore -= 25.0
        }
        
        // 6. C/G 同聚物游程检查 (Poly-C / Poly-G >= 4；Poly-A 已按反义链 Pol III TTTT 致命缺陷处理)
        if cleanSeq.contains("CCCC") || cleanSeq.contains("GGGG") {
            tags.append(ScoreTag(name: L10n.t("存在同聚物游程 (≥4nt)"), points: -15, type: .penalty))
            rawScore -= 15.0
        }
        
        // 若存在致命终止信号，强制上限封顶 35 分
        if fatalWarning != nil {
            rawScore = min(rawScore, 35.0)
        }
        
        let finalScore = min(max(rawScore, 0.0), 100.0)
        let tier = (fatalWarning != nil) ? .poor : TargetScoreTier.from(score: finalScore)
        
        let provenanceNote = L10n.tr(
            "（本地透明序列与末端不对称启发式预筛评分，非完整 Reynolds/Ui-Tei/Amarzguioui 模型复现，不含全转录组脱靶比对；建议联查 Broad GPP / SplashRNA）",
            " (Local transparent sequence & asymmetry heuristic pre-screen, not a full Reynolds/Ui-Tei/Amarzguioui reproduction; excludes transcriptome-wide off-targets — verify with Broad GPP / SplashRNA)"
        )
        let summary: String
        switch tier {
        case .excellent:
            summary = L10n.t("高分序列靶点：热力学不对称性显著、RISC加载专一、无终止信号") + provenanceNote
        case .good:
            summary = L10n.t("良好靶点：下调效能稳定，适于常规基因敲低实验") + provenanceNote
        case .fair:
            summary = L10n.t("次选靶点：存在过客链竞争或解旋偏离，建议优先选高分") + provenanceNote
        case .poor:
            summary = (fatalWarning ?? L10n.t("低分靶点：存在早停信号或严重解旋阻力")) + provenanceNote
        }
        
        return TargetScore(
            score: finalScore,
            tier: tier,
            gcPercent: gc,
            summary: summary,
            tags: tags,
            fatalWarning: fatalWarning
        )
    }
}
