import Foundation

/// CRISPR/Cas9 sgRNA 透明序列启发式预筛评分引擎
/// 仅基于 GC 含量、Pol III 终止信号、PAM 邻接末端偏好、种子区末端碱基与同聚物游程的透明加减分规则；
/// 并非 Doench Rule Set 2 / Hsu / CRISPRscan 机器学习或全基因组脱靶模型。
public struct SgRNAScoringEngine {
    
    /// 对 20 bp sgRNA Spacer 序列进行透明序列启发式预筛打分（与 Python MCP 100% 同口径）
    /// - Parameter sequence: 靶向 Spacer 序列 (不含 PAM，通常 20nt)
    /// - Returns: TargetScore 综合评分与诊断标签
    public static func evaluate(sequence: String) -> TargetScore {
        let cleanSeq = BioSequence.clean(sequence)
        guard cleanSeq.count >= 15 else {
            return TargetScore(
                score: 20.0,
                tier: .poor,
                gcPercent: 0.0,
                summary: L10n.t("序列过短（通常需 20 bp）"),
                tags: [ScoreTag(name: L10n.t("序列过短"), points: -50, type: .penalty)],
                fatalWarning: L10n.t("序列长度不足 15 bp")
            )
        }
        
        var rawScore: Double = 70.0
        var tags: [ScoreTag] = []
        var fatalWarning: String? = nil
        
        // 1. Pol III 转录终止信号检查 (质粒 U6 启动子致命缺陷)
        if cleanSeq.contains("TTTT") {
            tags.append(ScoreTag(name: L10n.t("⚠️ 含Pol III终止信号TTTT"), points: -40, type: .fatal))
            fatalWarning = L10n.t("含 4 个及以上连续 T，在人/鼠 U6 启动子下会导致转录提前终止无法生成完整 sgRNA")
            rawScore -= 40.0
        }
        
        // 2. GC 含量评估 (理想区间 40–60%)
        let gc = BioSequence.gcContent(cleanSeq)
        if gc >= 40.0 && gc <= 60.0 {
            tags.append(ScoreTag(name: L10n.tr("GC理想 (\(Int(gc))%)", "Optimal GC (\(Int(gc))%)"), points: 15, type: .bonus))
            rawScore += 15.0
        } else if (gc >= 30.0 && gc < 40.0) || (gc > 60.0 && gc <= 70.0) {
            tags.append(ScoreTag(name: L10n.tr("GC略偏离区间 (\(Int(gc))%)", "Suboptimal GC (\(Int(gc))%)"), points: 0, type: .penalty))
        } else {
            tags.append(ScoreTag(name: L10n.tr("极端GC (\(Int(gc))%) 影响结合或形成发夹", "Extreme GC (\(Int(gc))%) affects binding/hairpins"), points: -25, type: .penalty))
            rawScore -= 25.0
        }
        
        // 3. PAM 邻接第 20 位碱基偏好 (G/A 偏好，C/T 不利)
        if let pos20 = cleanSeq.suffix(1).first {
            switch pos20 {
            case "G":
                tags.append(ScoreTag(name: L10n.tr("PAM邻近G优选 (促进Cas9切割)", "Favored PAM-proximal G (enhances Cas9 cleavage)"), points: 10, type: .bonus))
                rawScore += 10.0
            case "A":
                tags.append(ScoreTag(name: L10n.t("PAM邻近A良好"), points: 6, type: .bonus))
                rawScore += 6.0
            case "C":
                tags.append(ScoreTag(name: L10n.tr("PAM邻近C不利 (文献统计偏低效)", "Disfavored PAM-proximal C"), points: -10, type: .penalty))
                rawScore -= 10.0
            case "T":
                tags.append(ScoreTag(name: L10n.tr("PAM邻近T受抑 (3'端T通常伴随低切割效率)", "Inhibited PAM-proximal T (low cleavage activity)"), points: -20, type: .penalty))
                rawScore -= 20.0
            default:
                break
            }
        }
        
        // 4. 种子区第 19 位碱基 (倒数第 2 位)
        if cleanSeq.count >= 2 {
            let pos19 = cleanSeq[cleanSeq.index(cleanSeq.endIndex, offsetBy: -2)]
            if pos19 == "G" || pos19 == "C" {
                tags.append(ScoreTag(name: L10n.t("种子区G/C (形成稳定R-loop)"), points: 5, type: .bonus))
                rawScore += 5.0
            } else if pos19 == "T" {
                tags.append(ScoreTag(name: L10n.t("种子区T (削弱结合稳定性)"), points: -8, type: .penalty))
                rawScore -= 8.0
            }
        }
        
        // 5. 5' 端起始碱基 (U6 启动子偏好)
        if let pos1 = cleanSeq.prefix(1).first {
            if pos1 == "G" {
                tags.append(ScoreTag(name: L10n.t("U6启动子天然起始G"), points: 5, type: .bonus))
                rawScore += 5.0
            }
        }
        
        // 6. 同聚物游程检查 (Poly-N >= 4)
        if cleanSeq.contains("AAAA") || cleanSeq.contains("CCCC") || cleanSeq.contains("GGGG") {
            tags.append(ScoreTag(name: L10n.t("存在同聚物游程 (≥4nt 滑移风险)"), points: -15, type: .penalty))
            rawScore -= 15.0
        }
        
        // 若存在致命终止信号，强制上限封顶 35 分
        if fatalWarning != nil {
            rawScore = min(rawScore, 35.0)
        }
        
        let finalScore = min(max(rawScore, 0.0), 100.0)
        let tier = (fatalWarning != nil) ? .poor : TargetScoreTier.from(score: finalScore)
        
        let provenanceNote = L10n.tr(
            "（本地透明序列启发式预筛评分，非 Doench Rule Set 2/3 或机器学习模型，不含全基因组脱靶与染色质可及性评估；高置信敲除请联查 VBC-Score / Rule Set 3 / CRISPOR / CHOPCHOP）",
            " (Local transparent sequence-heuristic pre-screen, not Doench Rule Set 2/3 or ML model; excludes genome-wide off-target and chromatin accessibility — verify with VBC-Score / Rule Set 3 / CRISPOR / CHOPCHOP)"
        )
        let summary: String
        switch tier {
        case .excellent:
            summary = L10n.t("高分序列靶点：GC平衡、PAM邻接碱基优选、无终止信号") + provenanceNote
        case .good:
            summary = L10n.t("良好靶点：参数正常，适于常规敲除实验") + provenanceNote
        case .fair:
            summary = L10n.t("次选靶点：存在一定偏好偏差，建议优先考虑高分靶点") + provenanceNote
        case .poor:
            summary = (fatalWarning ?? L10n.t("低分靶点：存在显著切割抑制或极端GC")) + provenanceNote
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
