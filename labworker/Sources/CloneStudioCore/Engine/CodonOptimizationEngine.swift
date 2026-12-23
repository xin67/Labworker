import Foundation

// MARK: - 宿主生物密码子频率与多约束序列优化引擎 (DnaChisel / poly 对标)

public enum CodonHostOrganism: String, CaseIterable, Identifiable, Codable, Sendable {
    case human = "human"
    case mouse = "mouse"
    case eColi = "ecoli"
    case yeast = "yeast"
    case insect = "insect"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .human:  return "人 (H. sapiens)"
        case .mouse:  return "鼠 (M. musculus)"
        case .eColi:  return "大肠杆菌 (E. coli)"
        case .yeast:  return "酿酒酵母 (S. cerevisiae)"
        case .insect: return "昆虫 (Sf9 / S. frugiperda)"
        }
    }

    public var shortTitle: String {
        switch self {
        case .human:  return "Human"
        case .mouse:  return "Mouse"
        case .eColi:  return "E. coli"
        case .yeast:  return "Yeast"
        case .insect: return "Insect (Sf9)"
        }
    }

    /// 宿主密码子使用表溯源元数据（NCBI TaxID / 数据库版本 / 发布日期）
    public struct CodonTableMetadata: Sendable, Equatable, Codable {
        public let ncbiTaxID: Int
        public let scientificName: String
        public let sourceDatabase: String
        public let releaseDate: String
        public let note: String

        public init(
            ncbiTaxID: Int,
            scientificName: String,
            sourceDatabase: String,
            releaseDate: String,
            note: String
        ) {
            self.ncbiTaxID = ncbiTaxID
            self.scientificName = scientificName
            self.sourceDatabase = sourceDatabase
            self.releaseDate = releaseDate
            self.note = note
        }
    }

    /// 各宿主密码子使用表的 NCBI TaxID 与 Kazusa CUTG 溯源信息
    public var tableMetadata: CodonTableMetadata {
        switch self {
        case .human:
            return CodonTableMetadata(
                ncbiTaxID: 9606,
                scientificName: "Homo sapiens",
                sourceDatabase: "Kazusa CUTG (GenBank Rel. 160.0)",
                releaseDate: "2007-06-15",
                note: "Genome-wide codon usage table (93,487 CDSs; sum=1000.2/1000)"
            )
        case .mouse:
            return CodonTableMetadata(
                ncbiTaxID: 10090,
                scientificName: "Mus musculus",
                sourceDatabase: "Kazusa CUTG (GenBank Rel. 160.0)",
                releaseDate: "2007-06-15",
                note: "Genome-wide codon usage table (77,764 CDSs; sum=1000.1/1000)"
            )
        case .eColi:
            return CodonTableMetadata(
                ncbiTaxID: 562,
                scientificName: "Escherichia coli",
                sourceDatabase: "Kazusa CUTG (GenBank Rel. 160.0)",
                releaseDate: "2007-06-15",
                note: "Species-level genome-wide codon usage table (E. coli aggregate; sum=999.4/1000)"
            )
        case .yeast:
            return CodonTableMetadata(
                ncbiTaxID: 4932,
                scientificName: "Saccharomyces cerevisiae",
                sourceDatabase: "Kazusa CUTG (GenBank Rel. 160.0)",
                releaseDate: "2007-06-15",
                note: "Genome-wide codon usage table (14,411 CDSs; sum=1000.5/1000)"
            )
        case .insect:
            return CodonTableMetadata(
                ncbiTaxID: 7108,
                scientificName: "Spodoptera frugiperda",
                sourceDatabase: "Kazusa CUTG (GenBank Rel. 160.0)",
                releaseDate: "2007-06-15",
                note: "Genome-wide codon usage table (142 CDSs, 38,777 codons; sum=999.9/1000)"
            )
        }
    }

    /// Kazusa CUTG (GenBank Rel. 160.0, 2007-06-15) 全基因组标准密码子使用频率表 (per 1,000 codons; 溯源见 `tableMetadata`)
    public var codonFrequenciesPerThousand: [String: Double] {
        switch self {
        case .human:
            // Homo sapiens (NCBI taxid: 9606, Kazusa CUTG GenBank Rel. 160.0, 2007-06-15)
            return [
                "TTT": 17.6, "TTC": 20.3, "TTA": 7.7,  "TTG": 12.9, "CTT": 13.2, "CTC": 19.6, "CTA": 7.2,  "CTG": 39.6,
                "ATT": 16.0, "ATC": 20.8, "ATA": 7.5,  "ATG": 22.0, "GTT": 11.0, "GTC": 14.5, "GTA": 7.1,  "GTG": 28.1,
                "TCT": 15.2, "TCC": 17.7, "TCA": 12.2, "TCG": 4.4,  "AGT": 12.1, "AGC": 19.5,
                "CCT": 17.5, "CCC": 19.8, "CCA": 16.9, "CCG": 6.9,
                "ACT": 13.1, "ACC": 18.9, "ACA": 15.1, "ACG": 6.1,
                "GCT": 18.4, "GCC": 27.7, "GCA": 15.8, "GCG": 7.4,
                "TAT": 12.2, "TAC": 15.3, "TAA": 1.0,  "TAG": 0.8,  "TGA": 1.6,
                "CAT": 10.9, "CAC": 15.1, "CAA": 12.3, "CAG": 34.2,
                "AAT": 17.0, "AAC": 19.1, "AAA": 24.4, "AAG": 31.9,
                "GAT": 21.8, "GAC": 25.1, "GAA": 29.0, "GAG": 39.6,
                "TGT": 10.6, "TGC": 12.6, "TGG": 13.2,
                "CGT": 4.5,  "CGC": 10.4, "CGA": 6.2,  "CGG": 11.4, "AGA": 12.2, "AGG": 12.0,
                "GGT": 10.8, "GGC": 22.2, "GGA": 16.5, "GGG": 16.5
            ]
        case .mouse:
            // Mus musculus (NCBI taxid: 10090, Kazusa CUTG GenBank Rel. 160.0, 2007-06-15)
            return [
                "TTT": 17.2, "TTC": 21.8, "TTA": 6.7,  "TTG": 13.4, "CTT": 13.4, "CTC": 20.2, "CTA": 8.1,  "CTG": 39.5,
                "ATT": 15.4, "ATC": 22.5, "ATA": 7.4,  "ATG": 22.8, "GTT": 10.7, "GTC": 15.4, "GTA": 7.4,  "GTG": 28.4,
                "TCT": 16.2, "TCC": 18.1, "TCA": 11.8, "TCG": 4.2,  "AGT": 12.7, "AGC": 19.7,
                "CCT": 18.4, "CCC": 18.2, "CCA": 17.3, "CCG": 6.2,
                "ACT": 13.7, "ACC": 19.0, "ACA": 16.0, "ACG": 5.6,
                "GCT": 20.0, "GCC": 26.0, "GCA": 15.8, "GCG": 6.4,
                "TAT": 12.2, "TAC": 16.1, "TAA": 1.0,  "TAG": 0.8,  "TGA": 1.6,
                "CAT": 10.6, "CAC": 15.3, "CAA": 12.0, "CAG": 34.1,
                "AAT": 15.6, "AAC": 20.3, "AAA": 21.9, "AAG": 33.6,
                "GAT": 21.0, "GAC": 26.0, "GAA": 27.0, "GAG": 39.4,
                "TGT": 11.4, "TGC": 12.3, "TGG": 12.5,
                "CGT": 4.7,  "CGC": 9.4,  "CGA": 6.6,  "CGG": 10.2, "AGA": 12.1, "AGG": 12.2,
                "GGT": 11.4, "GGC": 21.2, "GGA": 16.8, "GGG": 15.2
            ]
        case .eColi:
            // Escherichia coli (NCBI taxid: 562, Kazusa CUTG GenBank Rel. 160.0, 2007-06-15)
            return [
                "TTT": 22.1, "TTC": 16.6, "TTA": 13.8, "TTG": 13.7, "CTT": 11.0, "CTC": 11.0, "CTA": 3.9,  "CTG": 52.6,
                "ATT": 30.3, "ATC": 25.1, "ATA": 4.4,  "ATG": 27.8, "GTT": 18.3, "GTC": 15.3, "GTA": 10.9, "GTG": 26.4,
                "TCT": 8.5,  "TCC": 8.6,  "TCA": 7.2,  "TCG": 8.9,  "AGT": 8.8,  "AGC": 16.1,
                "CCT": 7.0,  "CCC": 5.5,  "CCA": 8.4,  "CCG": 23.2,
                "ACT": 9.0,  "ACC": 23.4, "ACA": 7.1,  "ACG": 14.4,
                "GCT": 15.3, "GCC": 25.5, "GCA": 20.2, "GCG": 33.6,
                "TAT": 16.2, "TAC": 12.2, "TAA": 2.0,  "TAG": 0.2,  "TGA": 1.0,
                "CAT": 12.9, "CAC": 9.7,  "CAA": 15.3, "CAG": 28.8,
                "AAT": 17.7, "AAC": 21.7, "AAA": 33.6, "AAG": 10.3,
                "GAT": 32.1, "GAC": 19.1, "GAA": 39.4, "GAG": 17.8,
                "TGT": 5.2,  "TGC": 6.5,  "TGG": 15.2,
                "CGT": 20.9, "CGC": 22.0, "CGA": 3.6,  "CGG": 5.4,  "AGA": 2.1,  "AGG": 1.2,
                "GGT": 24.7, "GGC": 29.6, "GGA": 8.0,  "GGG": 11.1
            ]
        case .yeast:
            // Saccharomyces cerevisiae (NCBI taxid: 4932, Kazusa CUTG GenBank Rel. 160.0, 2007-06-15)
            return [
                "TTT": 26.1, "TTC": 18.4, "TTA": 26.2, "TTG": 27.2, "CTT": 12.3, "CTC": 5.4,  "CTA": 13.4, "CTG": 10.5,
                "ATT": 30.1, "ATC": 17.2, "ATA": 17.8, "ATG": 20.9, "GTT": 22.1, "GTC": 11.8, "GTA": 11.8, "GTG": 10.8,
                "TCT": 23.5, "TCC": 14.2, "TCA": 18.7, "TCG": 8.6,  "AGT": 14.2, "AGC": 9.8,
                "CCT": 13.5, "CCC": 6.8,  "CCA": 18.3, "CCG": 5.3,
                "ACT": 20.3, "ACC": 12.7, "ACA": 17.8, "ACG": 8.0,
                "GCT": 21.2, "GCC": 12.6, "GCA": 16.2, "GCG": 6.2,
                "TAT": 18.8, "TAC": 14.8, "TAA": 1.1,  "TAG": 0.5,  "TGA": 0.7,
                "CAT": 13.6, "CAC": 7.8,  "CAA": 27.3, "CAG": 12.1,
                "AAT": 35.7, "AAC": 24.8, "AAA": 41.9, "AAG": 30.8,
                "GAT": 37.6, "GAC": 20.2, "GAA": 45.6, "GAG": 19.2,
                "TGT": 8.1,  "TGC": 4.8,  "TGG": 10.4,
                "CGT": 6.4,  "CGC": 2.6,  "CGA": 3.0,  "CGG": 1.7,  "AGA": 21.3, "AGG": 9.2,
                "GGT": 23.9, "GGC": 9.8,  "GGA": 10.9, "GGG": 6.0
            ]
        case .insect:
            // Spodoptera frugiperda (NCBI taxid: 7108, Kazusa CUTG GenBank Rel. 160.0, 2007-06-15, 142 CDSs / 38,777 codons; sum = 999.9/1000)
            return [
                "TTT": 10.1, "TTC": 27.5, "TTA": 7.7,  "TTG": 15.9, "CTT": 9.6,  "CTC": 17.0, "CTA": 7.0,  "CTG": 24.1,
                "ATT": 15.5, "ATC": 28.3, "ATA": 8.3,  "ATG": 27.0, "GTT": 14.1, "GTC": 20.1, "GTA": 12.0, "GTG": 24.1,
                "TCT": 10.7, "TCC": 12.6, "TCA": 10.6, "TCG": 7.7,  "AGT": 8.4,  "AGC": 11.1,
                "CCT": 14.1, "CCC": 13.7, "CCA": 13.6, "CCG": 7.8,
                "ACT": 14.3, "ACC": 17.2, "ACA": 12.3, "ACG": 9.4,
                "GCT": 24.6, "GCC": 20.8, "GCA": 12.8, "GCG": 12.4,
                "TAT": 10.0, "TAC": 24.4, "TAA": 2.3,  "TAG": 0.7,  "TGA": 0.7,
                "CAT": 8.7,  "CAC": 15.6, "CAA": 16.1, "CAG": 21.6,
                "AAT": 13.4, "AAC": 28.8, "AAA": 26.8, "AAG": 49.2,
                "GAT": 21.9, "GAC": 33.4, "GAA": 27.6, "GAG": 33.1,
                "TGT": 8.5,  "TGC": 13.2, "TGG": 13.3,
                "CGT": 15.3, "CGC": 15.6, "CGA": 5.4,  "CGG": 3.7,  "AGA": 12.1, "AGG": 12.6,
                "GGT": 21.5, "GGC": 19.6, "GGA": 17.8, "GGG": 4.6
            ]
        }
    }

    /// 基于 Kazusa 全基因组使用频率表的相对适应度 w_i = f_i / max(f_synonymous) ∈ [0.01, 1.0]
    /// 注：此默认表来源于 Kazusa 全基因组平均密码子频率，而非 Sharp & Li (1987) 高表达核糖体参考集；
    /// 若需偏向高表达基因（HEG）经验权重，请将 `OptimizationConfig.useHighExpressionWeights` 设为 `true`。
    public var relativeAdaptivenessTable: [String: Double] {
        let freq = codonFrequenciesPerThousand
        var maxByAA: [Character: Double] = [:]
        for (codon, pair) in CodonTranslator.standardTable {
            let f = freq[codon] ?? 1.0
            maxByAA[pair.0] = max(maxByAA[pair.0] ?? 0.001, f)
        }
        var w: [String: Double] = [:]
        for (codon, pair) in CodonTranslator.standardTable {
            let f = freq[codon] ?? 1.0
            w[codon] = min(1.0, max(0.01, f / (maxByAA[pair.0] ?? 1.0)))
        }
        return w
    }
}

public enum SynthesisVendorPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case twist = "Twist Bioscience"
    case idt = "IDT gBlocks"
    case tsingke = "擎科生物 (Tsingke)"
    case custom = "自定义规则"

    public var id: String { rawValue }
}

public enum CodonOptimizationEngine {

    public static let defaultForbiddenEnzymes: [String] = [
        "BsaI", "BsmBI", "BbsI", "SapI", "EcoRI", "BamHI", "HindIII"
    ]

    public static let selectableEnzymes: [String] = [
        "BsaI", "BsmBI", "BbsI", "SapI", "EcoRI", "BamHI", "XhoI", "HindIII", "NotI", "NdeI", "NcoI"
    ]

    public struct OptimizationConfig: Codable, Equatable, Sendable {
        public var host: CodonHostOrganism
        public var preset: SynthesisVendorPreset
        public var forbiddenEnzymeNames: [String]
        public var customForbiddenMotifs: [String]
        public var minWindowGC: Double
        public var maxWindowGC: Double
        public var gcWindowSizeBp: Int
        public var maxHomopolymerLength: Int
        public var maxDirectRepeatLength: Int
        public var optimizeFivePrimeStructure: Bool
        public var preserveOriginalTerminalStop: Bool
        public var useHighExpressionWeights: Bool
        /// 可选自定义上游 5'-UTR 序列（留空时按宿主默认 E. coli RBS 或 Kozak）
        public var customUpstream5UTR: String?

        public init(
            host: CodonHostOrganism = .human,
            preset: SynthesisVendorPreset = .twist,
            forbiddenEnzymeNames: [String] = CodonOptimizationEngine.defaultForbiddenEnzymes,
            customForbiddenMotifs: [String] = [],
            minWindowGC: Double = 0.35,
            maxWindowGC: Double = 0.65,
            gcWindowSizeBp: Int = 50,
            maxHomopolymerLength: Int = 5,
            maxDirectRepeatLength: Int = 10,
            optimizeFivePrimeStructure: Bool = true,
            preserveOriginalTerminalStop: Bool = true,
            useHighExpressionWeights: Bool = false,
            customUpstream5UTR: String? = nil
        ) {
            self.host = host
            self.preset = preset
            self.forbiddenEnzymeNames = forbiddenEnzymeNames
            self.customForbiddenMotifs = customForbiddenMotifs
            self.minWindowGC = min(0.60, max(0.15, minWindowGC))
            self.maxWindowGC = max(self.minWindowGC + 0.10, min(0.85, maxWindowGC))
            self.gcWindowSizeBp = max(21, min(120, gcWindowSizeBp))
            self.maxHomopolymerLength = max(4, min(10, maxHomopolymerLength))
            self.maxDirectRepeatLength = max(8, min(20, maxDirectRepeatLength))
            self.optimizeFivePrimeStructure = optimizeFivePrimeStructure
            self.preserveOriginalTerminalStop = preserveOriginalTerminalStop
            self.useHighExpressionWeights = useHighExpressionWeights
            self.customUpstream5UTR = customUpstream5UTR
        }

        public static func presetConfig(_ preset: SynthesisVendorPreset, host: CodonHostOrganism = .human) -> OptimizationConfig {
            switch preset {
            case .twist:
                return OptimizationConfig(
                    host: host,
                    preset: .twist,
                    forbiddenEnzymeNames: defaultForbiddenEnzymes,
                    minWindowGC: 0.35,
                    maxWindowGC: 0.65,
                    gcWindowSizeBp: 50,
                    maxHomopolymerLength: 5,
                    maxDirectRepeatLength: 10,
                    optimizeFivePrimeStructure: true
                )
            case .idt:
                return OptimizationConfig(
                    host: host,
                    preset: .idt,
                    forbiddenEnzymeNames: ["BsaI", "BsmBI", "BbsI", "SapI", "EcoRI", "BamHI"],
                    minWindowGC: 0.32,
                    maxWindowGC: 0.68,
                    gcWindowSizeBp: 50,
                    maxHomopolymerLength: 6,
                    maxDirectRepeatLength: 10,
                    optimizeFivePrimeStructure: true
                )
            case .tsingke:
                return OptimizationConfig(
                    host: host,
                    preset: .tsingke,
                    forbiddenEnzymeNames: defaultForbiddenEnzymes,
                    minWindowGC: 0.30,
                    maxWindowGC: 0.70,
                    gcWindowSizeBp: 50,
                    maxHomopolymerLength: 6,
                    maxDirectRepeatLength: 12,
                    optimizeFivePrimeStructure: true
                )
            case .custom:
                return OptimizationConfig(host: host, preset: .custom)
            }
        }
    }

    public struct GCWindowPoint: Identifiable, Sendable, Equatable {
        public var id: Int { centerBp }
        public let centerBp: Int
        public let gcPercent: Double
    }

    public struct ConstraintCheckItem: Identifiable, Sendable, Equatable {
        public let id: String
        public let title: String
        public let passed: Bool
        public let detail: String
        public let violationPositions1Based: [Int]
    }

    public struct OptimizationReport: Sendable, Equatable {
        public let host: CodonHostOrganism
        public let isProteinInput: Bool
        public let originalDNA: String?
        public let optimizedDNA: String
        public let proteinSequence: String
        public let lengthBp: Int
        public let codonCount: Int
        public let originalCAI: Double?
        public let optimizedCAI: Double
        /// 当序列包含至少 1 个具同义密码子的氨基酸（非仅 Met/Trp/终止密码子）时为 true；否则为 false（CAI 无定义，数值字段为 0.0 占位）
        public let isCAIDefined: Bool
        public let originalGCPercent: Double?
        public let optimizedGCPercent: Double
        public let originalFivePrimeDG: Double?
        public let optimizedFivePrimeDG: Double
        public let codonChangesCount: Int
        public let changedCodonIndices: [Int]
        public let gcProfileBefore: [GCWindowPoint]
        public let gcProfileAfter: [GCWindowPoint]
        public let constraintChecks: [ConstraintCheckItem]
        public let notices: [String]
        public let isSynthesisReady: Bool

        public init(
            host: CodonHostOrganism,
            isProteinInput: Bool,
            originalDNA: String?,
            optimizedDNA: String,
            proteinSequence: String,
            lengthBp: Int,
            codonCount: Int,
            originalCAI: Double?,
            optimizedCAI: Double,
            isCAIDefined: Bool? = nil,
            originalGCPercent: Double?,
            optimizedGCPercent: Double,
            originalFivePrimeDG: Double?,
            optimizedFivePrimeDG: Double,
            codonChangesCount: Int,
            changedCodonIndices: [Int],
            gcProfileBefore: [GCWindowPoint],
            gcProfileAfter: [GCWindowPoint],
            constraintChecks: [ConstraintCheckItem],
            notices: [String],
            isSynthesisReady: Bool
        ) {
            self.host = host
            self.isProteinInput = isProteinInput
            self.originalDNA = originalDNA
            self.optimizedDNA = optimizedDNA
            self.proteinSequence = proteinSequence
            self.lengthBp = lengthBp
            self.codonCount = codonCount
            self.originalCAI = originalCAI
            self.optimizedCAI = optimizedCAI
            self.isCAIDefined = isCAIDefined ?? (optimizedCAI > 0)
            self.originalGCPercent = originalGCPercent
            self.optimizedGCPercent = optimizedGCPercent
            self.originalFivePrimeDG = originalFivePrimeDG
            self.optimizedFivePrimeDG = optimizedFivePrimeDG
            self.codonChangesCount = codonChangesCount
            self.changedCodonIndices = changedCodonIndices
            self.gcProfileBefore = gcProfileBefore
            self.gcProfileAfter = gcProfileAfter
            self.constraintChecks = constraintChecks
            self.notices = notices
            self.isSynthesisReady = isSynthesisReady
        }
    }

    public static let demoEGFPFragmentDNA: String =
        "ATGGTGAGCAAGGGCGAGGAGCTGTTCACCGGGGTGGTGCCCATCCTGGTCGAGCTGGAC" +
        "GGCGACGTAAACGGCCACAAGTTCAGCGTGTCCGGCGAGGGCGAGGGCGATGCCACCTAC" +
        "GGCAAGCTGACCCTGAAGTTCATCTGCACCACCGGCAAGCTGCCCGTGCCCTGGCCCACC" +
        "CTCGTGACCACCCTGACCTACGGCGTGCAGTGCTTCAGCCGCTACCCCGACCACATGAAG" +
        "CAGCACGACTTCTTCAAGTCCGCCATGCCCGAAGGCTACGTCCAGGAGCGCACCATCTTC" +
        "TTCAAGGACGACGGCAACTACAAGACCCGCGCCGAGGTGAAGTTCGAGGGCGACACCCTG" +
        "GTGAACCGCATCGAGCTGAAGGGCATCGACTTCAAGGAGGACGGCAACATCCTGGGGCAC" +
        "AAGCTGGAGTACAACTACAACAGCCACAACGTCTATATCATGGCCGACAAGCAGAAGAAC" +
        "GGCATCAAGGTGAACTTCAAGATCCGCCACAACATCGAGGACGGCAGCGTGCAGCTCGCC" +
        "GACCACTACCAGCAGAACACCCCCATCGGCGACGGCCCCGTGCTGCTGCCCGACAACCAC" +
        "TACCTGAGCACCCAGTCCGCCCTGAGCAAAGACCCCAACGAGAAGCGCGATCACATGGTC" +
        "CTGCTGGAGTTCGTGACCGCCGCCGGGATCACTCTCGGCATGGACGAGCTGTACAAGTAA"

    // MARK: - 内部字典与辅助工具

    private struct ResolvedMotif {
        let name: String
        let forwardPattern: String
        let revCompPattern: String
        let length: Int
    }

    private static let iupacMap: [Character: Set<Character>] = [
        "A": ["A"], "C": ["C"], "G": ["G"], "T": ["T"],
        "R": ["A", "G"], "Y": ["C", "T"], "S": ["G", "C"], "W": ["A", "T"],
        "K": ["G", "T"], "M": ["A", "C"], "B": ["C", "G", "T"], "D": ["A", "G", "T"],
        "H": ["A", "C", "T"], "V": ["A", "C", "G"], "N": ["A", "C", "G", "T"]
    ]

    private static let synonymousCodonsByAA: [Character: [String]] = {
        var map: [Character: [String]] = [:]
        for (codon, pair) in CodonTranslator.standardTable {
            map[pair.0, default: []].append(codon)
        }
        return map.mapValues { $0.sorted() }
    }()

    public static func translateDNA(_ dna: String) -> String {
        let chars = Array(BioSequence.clean(dna))
        let count = chars.count / 3
        var out = ""
        out.reserveCapacity(count)
        for i in 0..<count {
            let codon = String(chars[(i * 3)..<(i * 3 + 3)])
            let aa = CodonTranslator.standardTable[codon]?.0 ?? "X"
            out.append(aa)
        }
        return out
    }

    /// 计算密码子适应指数 (CAI = exp(mean(ln w_i)))
    /// - 默认 (`useHighExpressionWeights == false`) 基于 Kazusa 全基因组平均频率表计算的相对适应度 w_i（非 Sharp & Li 1987 核糖体高表达参考集）
    /// - 启用 `useHighExpressionWeights == true` 时使用 Kazusa 基础表 + 策展高表达偏好覆盖权重 (HEG heuristic overrides)
    /// - 严格遵循 Sharp & Li (1987) 排除单密码子 Met (ATG)、Trp (TGG) 与终止密码子；若输入仅含 M/W/终止密码子（无信息密码子，used == 0），返回 0.0 而非虚高 1.0
    public static func calculateCAI(_ dna: String, host: CodonHostOrganism, useHighExpressionWeights: Bool = false) -> Double {
        let wTable = useHighExpressionWeights ? highExpressionCodonWeights(for: host) : host.relativeAdaptivenessTable
        let chars = Array(BioSequence.clean(dna))
        let nCodons = chars.count / 3
        guard nCodons > 0 else { return 0.0 }
        var logSum = 0.0
        var used = 0
        for i in 0..<nCodons {
            let codon = String(chars[(i * 3)..<(i * 3 + 3)])
            if let aa = CodonTranslator.standardTable[codon]?.0, aa == "*" || aa == "M" || aa == "W" {
                // 标准 Sharp & Li (1987) 排除单密码子 Met/Trp 与终止密码子
                continue
            }
            if let w = wTable[codon] {
                logSum += log(max(0.01, w))
                used += 1
            }
        }
        guard used > 0 else { return 0.0 }
        return exp(logSum / Double(used))
    }

    public static func slidingGCProfile(_ dna: String, windowSize: Int = 50, step: Int = 5) -> [GCWindowPoint] {
        let chars = Array(BioSequence.clean(dna))
        guard !chars.isEmpty else { return [] }
        let w = max(10, min(chars.count, windowSize))
        if chars.count <= w {
            return [GCWindowPoint(centerBp: chars.count / 2 + 1, gcPercent: BioSequence.gcContent(dna))]
        }
        var prefixGC = Array(repeating: 0, count: chars.count + 1)
        for i in 0..<chars.count {
            prefixGC[i + 1] = prefixGC[i] + ((chars[i] == "G" || chars[i] == "C") ? 1 : 0)
        }
        var pts: [GCWindowPoint] = []
        let safeStep = max(1, step)
        var s = 0
        while s + w <= chars.count {
            let gc = Double(prefixGC[s + w] - prefixGC[s]) * 100.0 / Double(w)
            pts.append(GCWindowPoint(centerBp: s + w / 2 + 1, gcPercent: gc))
            s += safeStep
        }
        return pts
    }

    // MARK: - 主优化入口

    public static func optimize(
        inputSequence: String,
        isProteinInput: Bool? = nil,
        config: OptimizationConfig = OptimizationConfig()
    ) -> OptimizationReport {
        var notices: [String] = []
        let resolvedIsProtein: Bool = {
            if let explicit = isProteinInput { return explicit }
            let trimmed = inputSequence
                .components(separatedBy: .newlines)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(">") }
                .joined()
                .uppercased()
                .filter { $0.isLetter || $0 == "*" }
            guard !trimmed.isEmpty else { return false }
            let nonNucleic = trimmed.filter { !"ATCGUN".contains($0) }.count
            return Double(nonNucleic) / Double(trimmed.count) > 0.08
        }()

        let validAA = Set("ACDEFGHIKLMNPQRSTVWY*")
        let originalDNA: String?
        let aaChars: [Character]
        let originalStopCodon: String?

        if resolvedIsProtein {
            let lines = inputSequence.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(">") }
            let rawAA = Array(lines.joined().uppercased().filter { validAA.contains($0) })
            aaChars = rawAA
            originalDNA = nil
            originalStopCodon = rawAA.last == "*" ? "TAA" : nil
        } else {
            let rawDNA = BioSequence.clean(inputSequence)
            let rem = rawDNA.count % 3
            if rem != 0 {
                notices.append(L10n.tr("输入 DNA 序列长度 (\(rawDNA.count) bp) 非 3 的整数倍，已截去末尾 \(rem) bp 用于密码子优化。", "Input DNA length (\(rawDNA.count) bp) is not a multiple of 3; truncated trailing \(rem) bp for optimization."))
            }
            let usableCount = rawDNA.count - rem
            let trimmedDNA = String(rawDNA.prefix(usableCount))
            originalDNA = trimmedDNA
            let translated = Array(translateDNA(trimmedDNA))
            aaChars = translated
            if usableCount >= 3 && translated.last == "*" {
                originalStopCodon = String(trimmedDNA.suffix(3))
            } else {
                originalStopCodon = nil
            }
        }

        let proteinSeq = String(aaChars)
        guard !aaChars.isEmpty else {
            return OptimizationReport(
                host: config.host,
                isProteinInput: resolvedIsProtein,
                originalDNA: originalDNA,
                optimizedDNA: "",
                proteinSequence: "",
                lengthBp: 0,
                codonCount: 0,
                originalCAI: nil,
                optimizedCAI: 0,
                isCAIDefined: false,
                originalGCPercent: nil,
                optimizedGCPercent: 0,
                originalFivePrimeDG: nil,
                optimizedFivePrimeDG: 0,
                codonChangesCount: 0,
                changedCodonIndices: [],
                gcProfileBefore: [],
                gcProfileAfter: [],
                constraintChecks: [],
                notices: [L10n.t("请输入有效的 DNA CDS 或氨基酸序列。")],
                isSynthesisReady: false
            )
        }

        let motifs = resolveForbiddenMotifs(config: config)
        let wTable = config.useHighExpressionWeights ? highExpressionCodonWeights(for: config.host) : config.host.relativeAdaptivenessTable
        var rankedSynonymous: [Character: [String]] = [:]
        for (aa, list) in synonymousCodonsByAA {
            rankedSynonymous[aa] = list.sorted { (wTable[$0] ?? 0) > (wTable[$1] ?? 0) }
        }

        // 构建可优化密码子数组
        var codons: [String] = []
        codons.reserveCapacity(aaChars.count)
        for (idx, aa) in aaChars.enumerated() {
            if idx == aaChars.count - 1, aa == "*", config.preserveOriginalTerminalStop, let stop = originalStopCodon {
                codons.append(stop)
            } else if let best = rankedSynonymous[aa]?.first {
                codons.append(best)
            } else {
                codons.append("NNN")
            }
        }

        // 构建全长碱基缓冲以便快速局部修改与全局评分
        var baseBuffer = Array(codons.joined())
        func setCodon(_ cIdx: Int, to codon: String) {
            codons[cIdx] = codon
            let cChars = Array(codon)
            let b = cIdx * 3
            baseBuffer[b] = cChars[0]
            baseBuffer[b + 1] = cChars[1]
            baseBuffer[b + 2] = cChars[2]
        }

        // Pass 1: 基于 RNA Turner 2004 参数（含 G:U 摇摆配对 + 上游 Kozak/RBS 5'-UTR 上下文）的 5' mRNA 二级结构缓解
        let upstream5UTR: String = {
            if let custom = config.customUpstream5UTR?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
                return custom
            }
            return (config.host == .eColi) ? "AGGAGGTA" : "GCCACC"
        }()
        let fivePrimeCodonLimit = min(15, codons.count)
        if config.optimizeFivePrimeStructure && fivePrimeCodonLimit >= 4 {
            for _ in 0..<2 {
                let prefixSeq = String(baseBuffer.prefix(min(45, baseBuffer.count)))
                if calcRNA5PrimeHairpinDG(dnaSeq: prefixSeq, upstreamUTR: upstream5UTR) >= -3.0 { break }
                for cIdx in 0..<fivePrimeCodonLimit {
                    let aa = aaChars[cIdx]
                    guard let candidates = rankedSynonymous[aa], candidates.count > 1 else { continue }
                    if cIdx == codons.count - 1 && aa == "*" && config.preserveOriginalTerminalStop { continue }
                    let origCodon = codons[cIdx]
                    var bestCodon = origCodon
                    var bestScore = scoreFivePrimePrefix(baseBuffer: baseBuffer, wTable: wTable, codon: origCodon, upstreamUTR: upstream5UTR)
                    for cand in candidates where cand != origCodon {
                        setCodon(cIdx, to: cand)
                        let s = scoreFivePrimePrefix(baseBuffer: baseBuffer, wTable: wTable, codon: cand, upstreamUTR: upstream5UTR)
                        if s > bestScore + 1e-6 {
                            bestScore = s
                            bestCodon = cand
                        }
                    }
                    setCodon(cIdx, to: bestCodon)
                }
            }
        }

        // Pass 2: 迭代多约束局部重选（最多 16 轮，仅重选存在约束违例邻域或极端异常窗口）
        let maxPasses = 16
        for _ in 0..<maxPasses {
            let motifHits = findMotifHits(in: baseBuffer, motifs: motifs)
            let homopolymerPositions = findHomopolymers(in: baseBuffer, minLen: config.maxHomopolymerLength)
            let repeatPositions = findDirectRepeats(in: baseBuffer, repeatLen: config.maxDirectRepeatLength)
            let gcOutIndices = findOutOfRangeGCCodons(in: baseBuffer, config: config)

            var dirtyCodons = Set<Int>()
            for hit in motifHits {
                let cLo = max(0, hit.start0 / 3 - 1)
                let cHi = min(codons.count - 1, hit.end0 / 3 + 1)
                for c in cLo...cHi { dirtyCodons.insert(c) }
            }
            for hp in homopolymerPositions {
                let cLo = max(0, hp.start0 / 3 - 1)
                let cHi = min(codons.count - 1, hp.end0 / 3 + 1)
                for c in cLo...cHi { dirtyCodons.insert(c) }
            }
            for rp in repeatPositions {
                let cLo = max(0, rp.start0 / 3)
                let cHi = min(codons.count - 1, (rp.start0 + config.maxDirectRepeatLength - 1) / 3)
                for c in cLo...cHi { dirtyCodons.insert(c) }
            }
            for c in gcOutIndices {
                dirtyCodons.insert(c)
            }
            if config.optimizeFivePrimeStructure {
                let prefixSeq = String(baseBuffer.prefix(min(45, baseBuffer.count)))
                if calcRNA5PrimeHairpinDG(dnaSeq: prefixSeq, upstreamUTR: upstream5UTR) < -3.0 {
                    for c in 0..<fivePrimeCodonLimit { dirtyCodons.insert(c) }
                }
            }

            if dirtyCodons.isEmpty { break }

            // 构建全序列 repeat k-mer 计数表（O(n)）
            var kmerCounts = buildRepeatCounts(baseBuffer: baseBuffer, k: config.maxDirectRepeatLength)
            var prefixGC = buildPrefixGC(baseBuffer: baseBuffer)
            var madeChange = false

            for cIdx in dirtyCodons.sorted() {
                let aa = aaChars[cIdx]
                if cIdx == codons.count - 1 && aa == "*" && config.preserveOriginalTerminalStop { continue }
                guard let candidates = rankedSynonymous[aa], candidates.count > 1 else { continue }

                let origCodon = codons[cIdx]
                var bestCodon = origCodon
                var bestObj = localObjective(
                    codonIdx: cIdx,
                    codon: origCodon,
                    baseBuffer: baseBuffer,
                    motifs: motifs,
                    config: config,
                    wTable: wTable,
                    kmerCounts: kmerCounts,
                    prefixGC: prefixGC
                )

                for cand in candidates where cand != origCodon {
                    setCodon(cIdx, to: cand)
                    // 仅用局部更新后评估（注意 kmerCounts 与 prefixGC 更新轻量切片）
                    let obj = localObjective(
                        codonIdx: cIdx,
                        codon: cand,
                        baseBuffer: baseBuffer,
                        motifs: motifs,
                        config: config,
                        wTable: wTable,
                        kmerCounts: nil, // 在改动处直接动态检测局部 repeat 与局部 GC
                        prefixGC: nil
                    )
                    if obj > bestObj + 1e-5 {
                        bestObj = obj
                        bestCodon = cand
                    }
                }
                setCodon(cIdx, to: bestCodon)
                if bestCodon != origCodon {
                    madeChange = true
                    kmerCounts = buildRepeatCounts(baseBuffer: baseBuffer, k: config.maxDirectRepeatLength)
                    prefixGC = buildPrefixGC(baseBuffer: baseBuffer)
                }
            }

            if !madeChange { break }
        }

        // 硬性不变量校验：逐一确认每个密码子翻译后仍等于原始蛋白氨基酸
        for i in 0..<aaChars.count {
            let actualAA = CodonTranslator.standardTable[codons[i]]?.0
            if actualAA != aaChars[i], let fallback = rankedSynonymous[aaChars[i]]?.first {
                setCodon(i, to: fallback)
            }
        }

        let optimizedDNA = String(baseBuffer)
        let checks = buildConstraintChecks(optimizedDNA: optimizedDNA, config: config, motifs: motifs)
        let isReady = checks.allSatisfy(\.passed)

        let origCAI = originalDNA.map { calculateCAI($0, host: config.host, useHighExpressionWeights: config.useHighExpressionWeights) }
        let optCAI = calculateCAI(optimizedDNA, host: config.host, useHighExpressionWeights: config.useHighExpressionWeights)
        let informativeCodonCount = codons.filter { codon in
            guard let aa = CodonTranslator.standardTable[codon]?.0 else { return false }
            return aa != "*" && aa != "M" && aa != "W"
        }.count
        let caiDefined = informativeCodonCount > 0
        if !caiDefined && !codons.isEmpty {
            notices.append(L10n.tr(
                "序列仅含单密码子氨基酸 (Met/Trp) 或终止密码子，无同义密码子可计算 CAI（数值以 0.0 占位，界面与 FASTA 头标注为 N/A）。",
                "Sequence contains only single-codon amino acids (Met/Trp) or stop codons; CAI is undefined (numeric field uses 0.0 sentinel; UI/FASTA displays N/A)."
            ))
        }
        let origGC = originalDNA.map { BioSequence.gcContent($0) }
        let optGC = BioSequence.gcContent(optimizedDNA)
        let origDGDetail = originalDNA.map { calcRNA5PrimeHairpinDetail(dnaSeq: String($0.prefix(45)), upstreamUTR: upstream5UTR) }
        let origDG = origDGDetail?.dgKcalMol
        let optDGDetail = calcRNA5PrimeHairpinDetail(dnaSeq: String(optimizedDNA.prefix(45)), upstreamUTR: upstream5UTR)
        let optDG = optDGDetail.dgKcalMol
        for w in (origDGDetail?.warnings ?? []) + optDGDetail.warnings where !notices.contains(w) {
            notices.append(w)
        }

        var changedCodons: [Int] = []
        if let orig = originalDNA {
            let origChars = Array(orig)
            for i in 0..<aaChars.count {
                let c0 = String(origChars[(i * 3)..<(i * 3 + 3)])
                if c0 != codons[i] {
                    changedCodons.append(i + 1)
                }
            }
        }

        return OptimizationReport(
            host: config.host,
            isProteinInput: resolvedIsProtein,
            originalDNA: originalDNA,
            optimizedDNA: optimizedDNA,
            proteinSequence: proteinSeq,
            lengthBp: optimizedDNA.count,
            codonCount: codons.count,
            originalCAI: origCAI,
            optimizedCAI: optCAI,
            isCAIDefined: caiDefined,
            originalGCPercent: origGC,
            optimizedGCPercent: optGC,
            originalFivePrimeDG: origDG,
            optimizedFivePrimeDG: optDG,
            codonChangesCount: originalDNA == nil ? codons.count : changedCodons.count,
            changedCodonIndices: changedCodons,
            gcProfileBefore: originalDNA.map { slidingGCProfile($0, windowSize: config.gcWindowSizeBp, step: 5) } ?? [],
            gcProfileAfter: slidingGCProfile(optimizedDNA, windowSize: config.gcWindowSizeBp, step: 5),
            constraintChecks: checks,
            notices: notices,
            isSynthesisReady: isReady
        )
    }

    // MARK: - 约束求解辅助函数

    private static func resolveForbiddenMotifs(config: OptimizationConfig) -> [ResolvedMotif] {
        var out: [ResolvedMotif] = []
        var seen = Set<String>()
        for name in config.forbiddenEnzymeNames {
            let site: String
            if let enz = RestrictionEnzymeDatabase.shared.find(name: name) {
                site = enz.site.uppercased()
            } else {
                continue
            }
            let rc = reverseComplementIUPAC(site)
            let key = "\(name.lowercased()):\(site)"
            if !site.isEmpty && !seen.contains(key) {
                seen.insert(key)
                out.append(ResolvedMotif(name: name, forwardPattern: site, revCompPattern: rc, length: site.count))
            }
        }
        for raw in config.customForbiddenMotifs {
            let cleaned = raw.uppercased().filter { iupacMap[$0] != nil }
            guard cleaned.count >= 4 else { continue }
            let rc = reverseComplementIUPAC(cleaned)
            let key = "custom:\(cleaned)"
            if !seen.contains(key) {
                seen.insert(key)
                out.append(ResolvedMotif(name: cleaned, forwardPattern: cleaned, revCompPattern: rc, length: cleaned.count))
            }
        }
        return out
    }

    private static func reverseComplementIUPAC(_ seq: String) -> String {
        let comp: [Character: Character] = [
            "A": "T", "T": "A", "C": "G", "G": "C",
            "R": "Y", "Y": "R", "S": "S", "W": "W",
            "K": "M", "M": "K", "B": "V", "V": "B",
            "D": "H", "H": "D", "N": "N"
        ]
        return String(seq.reversed().map { comp[$0] ?? "N" })
    }

    private static func matchesIUPAC(_ slice: ArraySlice<Character>, pattern: [Character]) -> Bool {
        guard slice.count == pattern.count else { return false }
        var idx = slice.startIndex
        for p in pattern {
            let ch = slice[idx]
            guard let allowed = iupacMap[p], allowed.contains(ch) else { return false }
            idx = slice.index(after: idx)
        }
        return true
    }

    private static func findMotifHits(
        in chars: [Character],
        motifs: [ResolvedMotif],
        range: Range<Int>? = nil
    ) -> [(name: String, start0: Int, end0: Int)] {
        let n = chars.count
        var hits: [(name: String, start0: Int, end0: Int)] = []
        for m in motifs {
            let mLen = m.length
            guard mLen > 0, mLen <= n else { continue }
            let fPat = Array(m.forwardPattern)
            let rPat = Array(m.revCompPattern)
            let samePal = (fPat == rPat)
            let lo = max(0, (range?.lowerBound ?? 0))
            let hi = min(n - mLen, (range?.upperBound ?? n) - 1)
            guard lo <= hi else { continue }
            for i in lo...hi {
                let slice = chars[i..<(i + mLen)]
                if matchesIUPAC(slice, pattern: fPat) || (!samePal && matchesIUPAC(slice, pattern: rPat)) {
                    hits.append((m.name, i, i + mLen - 1))
                }
            }
        }
        return hits
    }

    private static func findHomopolymers(in chars: [Character], minLen: Int, range: Range<Int>? = nil) -> [(start0: Int, end0: Int)] {
        guard chars.count >= minLen else { return [] }
        let lo = max(0, range?.lowerBound ?? 0)
        let hi = min(chars.count, range?.upperBound ?? chars.count)
        guard hi - lo >= minLen else { return [] }
        var out: [(Int, Int)] = []
        var runStart = lo
        var runLen = 1
        for i in (lo + 1)..<hi {
            if chars[i] == chars[i - 1] {
                runLen += 1
            } else {
                if runLen >= minLen {
                    out.append((runStart, i - 1))
                }
                runStart = i
                runLen = 1
            }
        }
        if runLen >= minLen {
            out.append((runStart, hi - 1))
        }
        return out
    }

    private static func buildRepeatCounts(baseBuffer: [Character], k: Int) -> [String: Int] {
        guard baseBuffer.count >= k else { return [:] }
        var counts: [String: Int] = [:]
        counts.reserveCapacity(baseBuffer.count)
        for i in 0...(baseBuffer.count - k) {
            let s = String(baseBuffer[i..<(i + k)])
            counts[s, default: 0] += 1
        }
        return counts
    }

    private static func findDirectRepeats(in chars: [Character], repeatLen: Int) -> [(seq: String, start0: Int)] {
        guard chars.count >= repeatLen * 2 else { return [] }
        var firstPos: [String: Int] = [:]
        var out: [(String, Int)] = []
        for i in 0...(chars.count - repeatLen) {
            let sub = String(chars[i..<(i + repeatLen)])
            if firstPos[sub] != nil {
                out.append((sub, i))
            } else {
                firstPos[sub] = i
            }
        }
        return out
    }

    private static func buildPrefixGC(baseBuffer: [Character]) -> [Int] {
        var prefixGC = Array(repeating: 0, count: baseBuffer.count + 1)
        for i in 0..<baseBuffer.count {
            prefixGC[i + 1] = prefixGC[i] + ((baseBuffer[i] == "G" || baseBuffer[i] == "C") ? 1 : 0)
        }
        return prefixGC
    }

    private static func findOutOfRangeGCCodons(in chars: [Character], config: OptimizationConfig) -> [Int] {
        let w = min(chars.count, config.gcWindowSizeBp)
        guard w >= 12 else { return [] }
        let prefixGC = buildPrefixGC(baseBuffer: chars)
        var dirty = Set<Int>()
        // 与 evaluateConstraints 统一为 step=3 密码子同相 O(N) 前缀和滑动窗，消除跨相位不一致
        for s in stride(from: 0, through: chars.count - w, by: 3) {
            let gc = Double(prefixGC[s + w] - prefixGC[s]) / Double(w)
            if gc < config.minWindowGC || gc > config.maxWindowGC {
                let cStart = s / 3
                let cEnd = (s + w - 1) / 3
                for c in cStart...cEnd { dirty.insert(c) }
            }
        }
        return Array(dirty)
    }

    /// RNA Turner 2004 (Mathews et al., PNAS 2004 / NNDB) Zuker–Stiegler 最小自由能 (MFE) 动态规划
    /// 计算 5' mRNA（含上游 Kozak/RBS 5'-UTR 上下文，典型长度 ~51–53 nt）的完整二级结构 ΔG37 (kcal/mol)：
    /// - 完整支持 Watson–Crick (AU/UA/CG/GC) 与 G:U / U:G 摇摆配对 (Turner 2004 36 项堆叠表)
    /// - 支持发夹环 (loop >= 3, 终端错配与经典 GNRA/UNCG 四环奖励)、凸环 (bulge 1..6 nt，含 1-nt 跨越堆叠)、
    ///   内环 (internal loop 1..6 x 1..6, k1+k2 <= 10，含不对称与 AU/GU 闭口罚分及 GA/UU/GG 首错配奖励)、
    ///   多分支环 (multibranch loop: a=3.4, b=0.0, c=0.4 kcal/mol) 与多茎环外环 (external loop W[j])
    /// - 使用扁平 1D 数组存储，~51 nt 耗时 < 1 ms 且 100% 确定性
    public struct RNA5PrimeHairpinDetail: Sendable, Equatable {
        public let dgKcalMol: Double
        public let wasTruncated: Bool
        public let originalLength: Int
        public let effectiveLength: Int
        public let strippedNonAUCGCount: Int
        public let warnings: [String]
    }

    public static func calcRNA5PrimeHairpinDG(dnaSeq: String, upstreamUTR: String = "GCCACC") -> Double {
        calcRNA5PrimeHairpinDetail(dnaSeq: dnaSeq, upstreamUTR: upstreamUTR).dgKcalMol
    }

    public static func calcRNA5PrimeHairpinDetail(dnaSeq: String, upstreamUTR: String = "GCCACC") -> RNA5PrimeHairpinDetail {
        let rawNoWhitespace = (upstreamUTR + dnaSeq).uppercased().filter { !$0.isWhitespace }
        let combined = rawNoWhitespace.replacingOccurrences(of: "T", with: "U")
        let fullRNA = Array(combined.filter { $0 == "A" || $0 == "U" || $0 == "C" || $0 == "G" })
        let strippedCount = max(0, combined.count - fullRNA.count)
        let wasTruncated = fullRNA.count > 70
        // 对超长输入截断前 70 nt 以保持 O(n^3) 实时响应（正常 5'-UTR + 45 bp CDS 为 51–53 nt）
        let rna = wasTruncated ? Array(fullRNA.prefix(70)) : fullRNA
        var warnings: [String] = []
        if strippedCount > 0 {
            warnings.append(L10n.tr(
                "5' 端 RNA 折叠输入含 \(strippedCount) 个非 A/U/C/G 字符（已剔除后计算 ΔG37）。",
                "5' RNA folding input contained \(strippedCount) non-A/U/C/G character(s) that were stripped before ΔG37 calculation."
            ))
        }
        if wasTruncated {
            warnings.append(L10n.tr(
                "5' 端 RNA 折叠序列长度为 \(fullRNA.count) nt（>70 nt），已截断为前 70 nt 计算最小自由能 ΔG37。",
                "5' RNA folding sequence length is \(fullRNA.count) nt (>70 nt); truncated to the first 70 nt for ΔG37 calculation."
            ))
        }
        let dg = computeRNA5PrimeHairpinMFE(rna)
        return RNA5PrimeHairpinDetail(
            dgKcalMol: dg,
            wasTruncated: wasTruncated,
            originalLength: fullRNA.count,
            effectiveLength: rna.count,
            strippedNonAUCGCount: strippedCount,
            warnings: warnings
        )
    }

    private static func computeRNA5PrimeHairpinMFE(_ rna: [Character]) -> Double {
        let n = rna.count
        guard n >= 7 else { return 0.0 }

        // 碱基整数编码: A=0, C=1, G=2, U=3
        var b = [Int](repeating: 0, count: n)
        for i in 0..<n {
            switch rna[i] {
            case "A": b[i] = 0
            case "C": b[i] = 1
            case "G": b[i] = 2
            default:  b[i] = 3 // U
            }
        }

        // 配对类型编码: 0=不可配对, 1=AU, 2=UA, 3=CG, 4=GC, 5=GU, 6=UG
        @inline(__always)
        func pairType(_ x: Int, _ y: Int) -> Int {
            switch (x, y) {
            case (0, 3): return 1 // A-U
            case (3, 0): return 2 // U-A
            case (1, 2): return 3 // C-G
            case (2, 1): return 4 // G-C
            case (2, 3): return 5 // G-U
            case (3, 2): return 6 // U-G
            default:     return 0
            }
        }

        @inline(__always)
        func isAUGU(_ pt: Int) -> Bool {
            pt == 1 || pt == 2 || pt == 5 || pt == 6
        }

        // Turner 2004 (Mathews et al., PNAS 2004 Table 1) 6x6 RNA 37°C 最近邻堆叠 ΔG37 (kcal/mol)
        // 行 = 外对 pairType (1..6), 列 = 内对 pairType (1..6): 5'-outer5 inner5-3' / 3'-outer3 inner3-5'
        // 顺序: 1=AU, 2=UA, 3=CG, 4=GC, 5=GU, 6=UG
        let stackTable: [[Double]] = [
            [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            // Outer 1: A-U (5'-A X / 3'-U Y)
            [0.0, -0.93, -1.10, -2.24, -2.08, -0.55, -1.36],
            // Outer 2: U-A (5'-U X / 3'-A Y)
            [0.0, -1.33, -0.93, -2.35, -2.11, -1.00, -1.27],
            // Outer 3: C-G (5'-C X / 3'-G Y)
            [0.0, -2.11, -2.08, -3.26, -2.36, -1.41, -2.11],
            // Outer 4: G-C (5'-G X / 3'-C Y)
            [0.0, -2.35, -2.24, -3.42, -3.26, -1.53, -2.51],
            // Outer 5: G-U (5'-G X / 3'-U Y)
            [0.0, -1.27, -1.36, -2.51, -2.11, -0.50, +1.29],
            // Outer 6: U-G (5'-U X / 3'-G Y)
            [0.0, -1.00, -0.55, -1.53, -1.41, +0.30, -0.50]
        ]

        // Turner 2004 发夹环起始 ΔG37 (3..9 nt，>9 nt 按 1.75*RT*ln(n/9) 外推; 1.75*0.0019872*310.15 = 1.07855)
        let rt175 = 1.75 * 0.0019872 * 310.15
        let hpInitTable: [Double] = [0.0, 0.0, 0.0, 5.4, 5.6, 5.7, 5.4, 6.0, 5.5, 6.4]
        @inline(__always)
        func hairpinInit(_ len: Int) -> Double {
            if len <= 9 { return hpInitTable[len] }
            return 6.4 + rt175 * log(Double(len) / 9.0)
        }

        // Turner 2004 凸环起始 ΔG37 (1..6 nt; NNDB turner04)
        let bulgeInitTable: [Double] = [0.0, 3.8, 2.8, 3.2, 3.6, 4.0, 4.4]
        // Turner 2004 内环起始 ΔG37 (总未配对长度 2..6 nt; >6 nt 按 1.75*RT*ln(n/6) 外推)
        let ilInitTable: [Double] = [0.0, 0.0, 0.5, 1.6, 1.7, 1.8, 2.0]
        @inline(__always)
        func internalLoopInit(_ total: Int) -> Double {
            if total <= 6 { return ilInitTable[total] }
            return 2.0 + rt175 * log(Double(total) / 6.0)
        }

        // Turner 2004 经典稳定四环额外奖励 (GNRA / UNCG / CUYG)
        let specialTetraloops: [String: Double] = [
            "CGAAAG": -3.0, "CGAGAG": -3.0, "CGCAAG": -3.0, "CGUGAG": -3.0, "CUUCGG": -3.0,
            "GGAAAC": -3.0, "GGAGAC": -3.0, "GGCAAC": -3.0, "GGUGAC": -3.0, "GUUCGC": -2.5,
            "AGAAAU": -3.0, "UGAAAA": -3.0, "GCUUGC": -2.0, "CCUUGG": -2.0
        ]

        @inline(__always)
        func hairpinTerminalMismatch(_ pt: Int, _ m5: Int, _ m3: Int) -> Double {
            // Turner 2004 发夹末端错配叠加（含 GC vs AU/GU 闭口堆叠差 + GA/UU/GG 首错配奖励）
            var dg = isAUGU(pt) ? -0.20 : -0.70
            if (m5 == 2 && m3 == 0) || (m5 == 0 && m3 == 2) {
                dg -= 0.90 // G·A / A·G first mismatch bonus
            } else if m5 == 3 && m3 == 3 {
                dg -= 0.90 // U·U first mismatch bonus
            } else if m5 == 2 && m3 == 2 {
                dg -= 0.80 // G·G first mismatch bonus
            }
            return dg
        }

        @inline(__always)
        func internalFirstMismatchBonus(_ m5: Int, _ m3: Int) -> Double {
            if (m5 == 2 && m3 == 0) || (m5 == 0 && m3 == 2) { return -1.10 }
            if m5 == 3 && m3 == 3 { return -0.70 }
            if m5 == 2 && m3 == 2 { return -0.40 }
            return 0.0
        }

        // Turner 2004 / ViennaRNA rna_turner2004.par 多分支环线性参数 (无同轴堆叠)
        let mlClosing = 3.4
        let mlIntern = 0.4
        let termAUGUPenalty = 0.50

        let inf = 1e9
        let totalCells = n * n
        var V = [Double](repeating: inf, count: totalCells)
        var WM = [Double](repeating: inf, count: totalCells)
        var WM2 = [Double](repeating: inf, count: totalCells)

        // 自底向上按跨度 span = j - i 填充 V, WM2, WM
        for span in 4..<n {
            for i in 0..<(n - span) {
                let j = i + span
                let idx = i * n + j
                let pt = pairType(b[i], b[j])

                // 先计算多分支两支分解 WM2[i][j]（至少包含两个内部螺旋，跨度 >= 10）
                if span >= 10 {
                    var bestWM2 = inf
                    let kStart = i + 4
                    let kEnd = j - 5
                    if kStart <= kEnd {
                        for k in kStart...kEnd {
                            let vLeft = WM[i * n + k]
                            let vRight = WM[(k + 1) * n + j]
                            if vLeft < inf * 0.5 && vRight < inf * 0.5 {
                                let cand = vLeft + vRight
                                if cand < bestWM2 { bestWM2 = cand }
                            }
                        }
                    }
                    WM2[idx] = bestWM2
                }

                if pt != 0 {
                    var bestV = inf
                    let loopLen = j - i - 1

                    // 1. Hairpin loop closed by (i, j)
                    var hpDG = hairpinInit(loopLen)
                    if loopLen == 3 {
                        if isAUGU(pt) { hpDG += termAUGUPenalty }
                    } else {
                        hpDG += hairpinTerminalMismatch(pt, b[i + 1], b[j - 1])
                        if loopLen == 4 {
                            let key = String(rna[i...j])
                            if let bonus = specialTetraloops[key] {
                                hpDG += bonus
                            }
                        }
                        // Turner 2004 GGG-U 特殊发夹闭口奖励 (-2.2 kcal/mol)
                        if pt == 5 && i >= 2 && b[i - 1] == 2 && b[i - 2] == 2 {
                            hpDG -= 2.2
                        }
                    }
                    if hpDG < bestV { bestV = hpDG }

                    // 2. Stacked pair (i, j) enclosing (i+1, j-1)
                    if span >= 6 {
                        let subV = V[(i + 1) * n + (j - 1)]
                        if subV < inf * 0.5 {
                            let innerPT = pairType(b[i + 1], b[j - 1])
                            let cand = stackTable[pt][innerPT] + subV
                            if cand < bestV { bestV = cand }
                        }
                    }

                    // 3. Bulge loops (1..6 nt on 5' or 3' side)
                    let maxBulge = min(6, span - 5)
                    if maxBulge >= 1 {
                        for bSize in 1...maxBulge {
                            let bInit = bulgeInitTable[bSize]
                            // 5' bulge: (i, j) encloses (i + 1 + bSize, j - 1)
                            let niL = i + 1 + bSize
                            let njL = j - 1
                            if njL - niL >= 4 {
                                let subV = V[niL * n + njL]
                                if subV < inf * 0.5 {
                                    let innerPT = pairType(b[niL], b[njL])
                                    var cand = subV + bInit
                                    if bSize == 1 {
                                        cand += stackTable[pt][innerPT]
                                    } else {
                                        if isAUGU(pt) { cand += termAUGUPenalty }
                                        if isAUGU(innerPT) { cand += termAUGUPenalty }
                                    }
                                    if cand < bestV { bestV = cand }
                                }
                            }
                            // 3' bulge: (i, j) encloses (i + 1, j - 1 - bSize)
                            let niR = i + 1
                            let njR = j - 1 - bSize
                            if njR - niR >= 4 {
                                let subV = V[niR * n + njR]
                                if subV < inf * 0.5 {
                                    let innerPT = pairType(b[niR], b[njR])
                                    var cand = subV + bInit
                                    if bSize == 1 {
                                        cand += stackTable[pt][innerPT]
                                    } else {
                                        if isAUGU(pt) { cand += termAUGUPenalty }
                                        if isAUGU(innerPT) { cand += termAUGUPenalty }
                                    }
                                    if cand < bestV { bestV = cand }
                                }
                            }
                        }
                    }

                    // 4. Internal loops (1..6 x 1..6 with k1 + k2 <= 10)
                    if span >= 8 {
                        for k1 in 1...6 {
                            let ni = i + 1 + k1
                            if ni + 4 >= j - 1 { break }
                            let maxK2 = min(6, 10 - k1)
                            for k2 in 1...maxK2 {
                                let nj = j - 1 - k2
                                if nj - ni < 4 { break }
                                let subV = V[ni * n + nj]
                                if subV >= inf * 0.5 { continue }
                                let innerPT = pairType(b[ni], b[nj])
                                let tot = k1 + k2
                                var cand = subV + internalLoopInit(tot) + min(3.0, 0.6 * Double(abs(k1 - k2)))
                                if isAUGU(pt) { cand += 0.70 }
                                if isAUGU(innerPT) { cand += 0.70 }
                                if k1 == 1 && k2 == 1 {
                                    cand += internalFirstMismatchBonus(b[i + 1], b[j - 1])
                                } else if k1 >= 2 && k2 >= 2 {
                                    cand += internalFirstMismatchBonus(b[i + 1], b[j - 1])
                                    cand += internalFirstMismatchBonus(b[nj + 1], b[ni - 1])
                                }
                                if cand < bestV { bestV = cand }
                            }
                        }
                    }

                    // 5. Multibranch loop closed by (i, j)
                    if span >= 12 {
                        let innerM2 = WM2[(i + 1) * n + (j - 1)]
                        if innerM2 < inf * 0.5 {
                            let cand = mlClosing + mlIntern + (isAUGU(pt) ? termAUGUPenalty : 0.0) + innerM2
                            if cand < bestV { bestV = cand }
                        }
                    }

                    V[idx] = bestV
                }

                // 更新单/多分支片段 WM[i][j]
                var bestWM = WM2[idx]
                if V[idx] < inf * 0.5 {
                    let branchDG = V[idx] + mlIntern + (isAUGU(pt) ? termAUGUPenalty : 0.0)
                    if branchDG < bestWM { bestWM = branchDG }
                }
                let skipLeft = WM[(i + 1) * n + j]
                if skipLeft < bestWM { bestWM = skipLeft }
                let skipRight = WM[i * n + (j - 1)]
                if skipRight < bestWM { bestWM = skipRight }
                WM[idx] = bestWM
            }
        }

        // 外环 1D MFE 递推 W[0..<n]（自动汇总非嵌套多茎环结构）
        var W = [Double](repeating: 0.0, count: n)
        for j in 4..<n {
            var bestW = W[j - 1]
            for i in 0...(j - 4) {
                let vij = V[i * n + j]
                if vij < inf * 0.5 {
                    let pt = pairType(b[i], b[j])
                    let leftW = (i > 0) ? W[i - 1] : 0.0
                    let cand = leftW + vij + (isAUGU(pt) ? termAUGUPenalty : 0.0)
                    if cand < bestW { bestW = cand }
                }
            }
            W[j] = bestW
        }

        let mfe = min(0.0, W[n - 1])
        return (mfe * 100.0).rounded() / 100.0
    }

    /// 扫描生物调控隐患基序：隐匿剪接供体/受体、提前 Poly(A)、原核伪 SD、CpG/UpA 免疫二核苷酸密度与长反向重复
    public static func scanBiologicalMotifs(dna: String, host: CodonHostOrganism) -> [String] {
        let s = BioSequence.clean(dna)
        guard s.count >= 12 else { return [] }
        var findings: [String] = []
        if host == .eColi {
            if s.contains("AGGAGG") || s.contains("AAGGAG") {
                findings.append(L10n.t("检出内部原核伪 Shine-Dalgarno (AGGAGG/AAGGAG) 基序，可能导致异常内部起始翻译"))
            }
            if let re = try? NSRegularExpression(pattern: "TTGACA[ACGT]{15,19}TATAAT"),
               re.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil {
                findings.append(L10n.t("检出内部原核伪 σ70 启动子 (-35 TTGACA + 15–19 bp + -10 TATAAT) 基序"))
            }
        } else {
            if s.contains("AGGTAAGT") || s.contains("CAGGTAAG") || s.contains("CAGGTGAG") {
                findings.append(L10n.t("检出真核隐匿 5' 剪接供体基序 (AGGTAAGT/CAGGTAAG/CAGGTGAG)，存在异常剪接风险"))
            }
            if let reAcc = try? NSRegularExpression(pattern: "[CT]{6,}[ACGT]{0,2}[CT]AG"),
               reAcc.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil {
                findings.append(L10n.t("检出真核隐匿 3' 剪接受体基序 (多嘧啶区 + YAG)，存在异常剪接风险"))
            }
            if s.contains("AATAAA") || s.contains("ATTAAA") {
                findings.append(L10n.t("检出内部提前 Poly(A) 加尾信号 (AATAAA/ATTAAA)，可能导致 mRNA 截短"))
            }
            let chars = Array(s)
            var cpg = 0, upa = 0
            for i in 0..<(chars.count - 1) {
                if chars[i] == "C" && chars[i + 1] == "G" { cpg += 1 }
                if chars[i] == "T" && chars[i + 1] == "A" { upa += 1 }
            }
            let cpgRate = Double(cpg) * 100.0 / Double(chars.count)
            let upaRate = Double(upa) * 100.0 / Double(chars.count)
            if cpgRate > 8.0 {
                findings.append(L10n.tr("CpG 二核苷酸密度偏高 (\(String(format: "%.1f%%", cpgRate)))，可能诱发 ZAP/TLR9 固有免疫沉默", "Elevated CpG dinucleotide density (\(String(format: "%.1f%%", cpgRate))); potential ZAP/TLR9 innate immune silencing"))
            }
            if upaRate > 7.5 {
                findings.append(L10n.tr("UpA (TA) 二核苷酸密度偏高 (\(String(format: "%.1f%%", upaRate)))，可能增加 RNase L 降解敏感性", "Elevated UpA (TA) dinucleotide density (\(String(format: "%.1f%%", upaRate))); increased RNase L cleavage risk"))
            }
        }
        let n = s.count
        if n >= 24 {
            let irStem = 10
            var foundIR = false
            for i in 0...(n - 2 * irStem) where !foundIR {
                let stemStart = s.index(s.startIndex, offsetBy: i)
                let stemEnd = s.index(stemStart, offsetBy: irStem)
                let rcStem = BioSequence.reverseComplement(String(s[stemStart..<stemEnd]))
                let searchLo = i + irStem + 3
                let searchHi = min(n - irStem, i + irStem + 20)
                if searchLo <= searchHi {
                    for j in searchLo...searchHi {
                        let jStart = s.index(s.startIndex, offsetBy: j)
                        let jEnd = s.index(jStart, offsetBy: irStem)
                        if String(s[jStart..<jEnd]) == rcStem {
                            foundIR = true
                            break
                        }
                    }
                }
            }
            if foundIR {
                findings.append(L10n.t("检出 ≥10 bp 局部长反向重复 (Inverted Repeat)，存在基因合成失败或强发夹结构风险"))
            }
        }
        return findings
    }

    /// Kazusa 全基因组基础表 + 策展高表达偏好覆盖权重 (Curated HEG Heuristic Overrides)
    /// 注：非直接导入 CoCoPUTs 原始数据库，而是在各宿主 Kazusa 相对适应度表上叠加策展高表达偏好覆盖（区分大肠杆菌、酵母与后生动物）
    public static func highExpressionCodonWeights(for host: CodonHostOrganism) -> [String: Double] {
        var base = host.relativeAdaptivenessTable
        let overrides: [String: Double]
        switch host {
        case .eColi:
            overrides = [
                "CTG": 1.00, "CCG": 1.00, "ACC": 1.00, "CAG": 1.00, "GAA": 1.00, "AAA": 1.00,
                "GGT": 1.00, "GGC": 0.96, "CGT": 1.00, "CGC": 0.72, "GTT": 1.00, "GTA": 0.50,
                "ATC": 1.00, "ATT": 0.48, "TTC": 1.00, "TTT": 0.34, "TAC": 1.00, "TAT": 0.36,
                "AAC": 1.00, "AAT": 0.25, "GAC": 1.00, "GAT": 0.55, "CAC": 1.00, "CAT": 0.35,
                "TCT": 1.00, "TCC": 0.90, "AGC": 0.72, "GCG": 1.00, "GCT": 0.95, "GCC": 0.60,
                "TGC": 1.00, "TGT": 0.65, "ATG": 1.00, "TGG": 1.00, "TAA": 1.00
            ]
        case .yeast:
            overrides = [
                "TTG": 1.00, "GCT": 1.00, "GGT": 1.00, "AGA": 1.00, "GTT": 1.00, "GTC": 0.90,
                "ATT": 1.00, "ATC": 0.92, "TTC": 1.00, "TAC": 1.00, "AAC": 1.00, "GAC": 1.00,
                "GAA": 1.00, "AAG": 1.00, "CAA": 1.00, "CAC": 1.00, "CCA": 1.00, "TCT": 1.00,
                "TCC": 0.92, "ACT": 1.00, "ACC": 0.90, "TGT": 1.00, "ATG": 1.00, "TGG": 1.00, "TAA": 1.00
            ]
        default:
            overrides = [
                "CTG": 1.00, "GTG": 1.00, "GCC": 1.00, "GGC": 1.00, "CAG": 1.00, "GAG": 1.00,
                "AAG": 1.00, "ACC": 1.00, "CCC": 1.00, "TCC": 1.00, "AGC": 0.92, "ATC": 1.00,
                "TTC": 1.00, "TAC": 1.00, "AAC": 1.00, "GAC": 1.00, "CAC": 1.00, "TGC": 1.00,
                "CGC": 1.00, "CGG": 0.95, "AGA": 0.88, "AGG": 0.88, "ATG": 1.00, "TGG": 1.00, "TGA": 1.00
            ]
        }
        for (k, v) in overrides { base[k] = v }
        return base
    }

    private static func scoreFivePrimePrefix(baseBuffer: [Character], wTable: [String: Double], codon: String, upstreamUTR: String = "GCCACC") -> Double {
        let prefixSeq = String(baseBuffer.prefix(min(45, baseBuffer.count)))
        let dg = calcRNA5PrimeHairpinDG(dnaSeq: prefixSeq, upstreamUTR: upstreamUTR)
        let fit = wTable[codon] ?? 0.5
        // 目标是 RNA ΔG37 >= -3.0 kcal/mol，再以适应度破平
        let dgScore = min(0.0, dg) * 100.0
        return dgScore + fit * 1.5
    }

    private static func localObjective(
        codonIdx: Int,
        codon: String,
        baseBuffer: [Character],
        motifs: [ResolvedMotif],
        config: OptimizationConfig,
        wTable: [String: Double],
        kmerCounts: [String: Int]?,
        prefixGC: [Int]?
    ) -> Double {
        let n = baseBuffer.count
        let bStart = codonIdx * 3
        let bEnd = bStart + 2

        // 1. 禁区酶切位点与 Motif 局部窗口检查
        let maxMotifLen = max(8, motifs.map(\.length).max() ?? 8)
        let mWinLo = max(0, bStart - maxMotifLen)
        let mWinHi = min(n, bEnd + maxMotifLen + 1)
        let localMotifs = findMotifHits(in: baseBuffer, motifs: motifs, range: mWinLo..<mWinHi)
        var penalty = Double(localMotifs.count) * 10_000.0

        // 2. 连续同聚物检查
        let hpLo = max(0, bStart - config.maxHomopolymerLength - 2)
        let hpHi = min(n, bEnd + config.maxHomopolymerLength + 3)
        let localHPs = findHomopolymers(in: baseBuffer, minLen: config.maxHomopolymerLength, range: hpLo..<hpHi)
        for hp in localHPs {
            let excess = max(1, (hp.end0 - hp.start0 + 1) - config.maxHomopolymerLength + 1)
            penalty += Double(excess) * 1_500.0
        }

        // 3. 局部 50 bp GC 窗检查（严格对齐 3 的倍数相位，O(w) 局部滑动计数，消除 O(N^2) 全长重建）
        let w = min(n, config.gcWindowSizeBp)
        if w >= 12 {
            let rawMin = max(0, bEnd - w + 1)
            let winStartMin = ((rawMin + 2) / 3) * 3
            let winStartMax = min(n - w, bStart)
            if winStartMin <= winStartMax {
                let midTarget = 0.5 * (config.minWindowGC + config.maxWindowGC)
                var worstDev = 0.0
                var sumMidDist = 0.0
                var winCount = 0
                if let pGC = prefixGC {
                    for s in stride(from: winStartMin, through: winStartMax, by: 3) {
                        let gc = Double(pGC[s + w] - pGC[s]) / Double(w)
                        if gc < config.minWindowGC { worstDev = max(worstDev, config.minWindowGC - gc) }
                        else if gc > config.maxWindowGC { worstDev = max(worstDev, gc - config.maxWindowGC) }
                        sumMidDist += abs(gc - midTarget)
                        winCount += 1
                    }
                } else {
                    var curGC = 0
                    for p in winStartMin..<(winStartMin + w) {
                        if baseBuffer[p] == "G" || baseBuffer[p] == "C" { curGC += 1 }
                    }
                    var s = winStartMin
                    while s <= winStartMax {
                        let gc = Double(curGC) / Double(w)
                        if gc < config.minWindowGC { worstDev = max(worstDev, config.minWindowGC - gc) }
                        else if gc > config.maxWindowGC { worstDev = max(worstDev, gc - config.maxWindowGC) }
                        sumMidDist += abs(gc - midTarget)
                        winCount += 1
                        if s + 3 <= winStartMax {
                            for t in 0..<3 {
                                if baseBuffer[s + t] == "G" || baseBuffer[s + t] == "C" { curGC -= 1 }
                                if baseBuffer[s + w + t] == "G" || baseBuffer[s + w + t] == "C" { curGC += 1 }
                            }
                        }
                        s += 3
                    }
                }
                penalty += worstDev * 2_500.0
                if worstDev > 0 {
                    penalty += (sumMidDist / Double(max(1, winCount))) * 150.0
                }
            }
        }

        // 4. 局部直接重复序列检查（跨越此密码子的 k-mer 是否也在序列他处出现）
        let k = config.maxDirectRepeatLength
        if n >= k * 2 {
            let kLo = max(0, bStart - k + 1)
            let kHi = min(n - k, bEnd)
            if kLo <= kHi {
                let table = kmerCounts ?? buildRepeatCounts(baseBuffer: baseBuffer, k: k)
                for pos in kLo...kHi {
                    let sub = String(baseBuffer[pos..<(pos + k)])
                    if (table[sub] ?? 0) >= 2 {
                        penalty += 400.0
                    }
                }
            }
        }

        // 5. 前 45 bp RNA Turner 2004 二级结构护栏（含上游 Kozak/RBS 5'-UTR 上下文）
        if config.optimizeFivePrimeStructure && codonIdx < 15 {
            let prefixSeq = String(baseBuffer.prefix(min(45, n)))
            let utr = (config.host == .eColi) ? "AGGAGGTA" : "GCCACC"
            let dg = calcRNA5PrimeHairpinDG(dnaSeq: prefixSeq, upstreamUTR: utr)
            if dg < -3.0 {
                penalty += (-3.0 - dg) * 180.0
            }
        }

        // 5b. 局部生物调控隐患基序（隐匿剪接供体/提前 Poly(A)/原核伪 SD）软惩罚
        let bioLo = max(0, bStart - 8)
        let bioHi = min(n, bEnd + 9)
        let bioWin = String(baseBuffer[bioLo..<bioHi])
        if config.host == .eColi {
            if bioWin.contains("AGGAGG") || bioWin.contains("AAGGAG") { penalty += 600.0 }
        } else {
            if bioWin.contains("AATAAA") || bioWin.contains("ATTAAA") || bioWin.contains("AGGTAAGT") || bioWin.contains("CAGGTAAG") || bioWin.contains("CAGGTGAG") {
                penalty += 600.0
            }
        }

        // 6. 宿主 CAI 适应度奖励 & 极端稀有密码子软惩罚
        let fitness = wTable[codon] ?? 0.5
        let rarePenalty = (fitness < 0.12) ? 80.0 : 0.0
        return -penalty - rarePenalty + fitness * 12.0
    }

    private static func buildConstraintChecks(
        optimizedDNA: String,
        config: OptimizationConfig,
        motifs: [ResolvedMotif]
    ) -> [ConstraintCheckItem] {
        let chars = Array(optimizedDNA)
        var checks: [ConstraintCheckItem] = []

        // 1. 禁区酶切位点与 Motif
        let motifHits = findMotifHits(in: chars, motifs: motifs)
        let motifDetail = motifHits.isEmpty
            ? L10n.tr("未检出 \(config.forbiddenEnzymeNames.joined(separator: "/")) 等禁用酶切位点与禁忌序列", "Zero forbidden restriction sites (\(config.forbiddenEnzymeNames.joined(separator: "/"))) or blacklisted motifs")
            : L10n.tr("残留 \(motifHits.count) 处位点：", "\(motifHits.count) remaining site(s): ") + motifHits.prefix(4).map { "\($0.name)@\($0.start0 + 1)" }.joined(separator: ", ")
        checks.append(
            ConstraintCheckItem(
                id: "motifs",
                title: L10n.t("禁用酶切位点与禁忌 Motif 清零"),
                passed: motifHits.isEmpty,
                detail: motifDetail,
                violationPositions1Based: motifHits.map { $0.start0 + 1 }
            )
        )

        // 2. 连续同聚物
        let hps = findHomopolymers(in: chars, minLen: config.maxHomopolymerLength)
        let hpDetail = hps.isEmpty
            ? L10n.tr("全长无 ≥\(config.maxHomopolymerLength) bp 连续单碱基同聚物", "No homopolymer runs >= \(config.maxHomopolymerLength) bp")
            : L10n.tr("残留 \(hps.count) 处长同聚物：", "\(hps.count) long homopolymer(s): ") + hps.prefix(4).map { "@\($0.start0 + 1)(\($0.end0 - $0.start0 + 1)bp)" }.joined(separator: ", ")
        checks.append(
            ConstraintCheckItem(
                id: "homopolymer",
                title: L10n.tr("同聚物控制 (< \(config.maxHomopolymerLength) bp)", "Homopolymer Control (< \(config.maxHomopolymerLength) bp)"),
                passed: hps.isEmpty,
                detail: hpDetail,
                violationPositions1Based: hps.map { $0.start0 + 1 }
            )
        )

        // 3. 局部滑动窗 GC%
        let profile = slidingGCProfile(optimizedDNA, windowSize: config.gcWindowSizeBp, step: 3)
        let minPct = config.minWindowGC * 100.0
        let maxPct = config.maxWindowGC * 100.0
        let badWindows = profile.filter { $0.gcPercent < minPct || $0.gcPercent > maxPct }
        let obsMin = profile.map(\.gcPercent).min() ?? 0
        let obsMax = profile.map(\.gcPercent).max() ?? 0
        let gcDetail = badWindows.isEmpty
            ? String(format: L10n.tr("全部 %d bp 滑动窗 GC 处于 %.1f%%–%.1f%%（目标 %.0f%%–%.0f%%）", "All %d-bp sliding-window GC% within %.1f%%–%.1f%% (target %.0f%%–%.0f%%)"), config.gcWindowSizeBp, obsMin, obsMax, minPct, maxPct)
            : String(format: L10n.tr("%d 个滑动窗越界（实测 %.1f%%–%.1f%% vs 目标 %.0f%%–%.0f%%）", "%d window(s) out of bounds (observed %.1f%%–%.1f%% vs target %.0f%%–%.0f%%)"), badWindows.count, obsMin, obsMax, minPct, maxPct)
        checks.append(
            ConstraintCheckItem(
                id: "window_gc",
                title: L10n.tr("局部 \(config.gcWindowSizeBp) bp 滑动窗 GC (\(Int(minPct))%–\(Int(maxPct))%)", "Local \(config.gcWindowSizeBp)-bp Window GC (\(Int(minPct))%–\(Int(maxPct))%)"),
                passed: badWindows.isEmpty,
                detail: gcDetail,
                violationPositions1Based: badWindows.map(\.centerBp)
            )
        )

        // 4. 直接重复序列
        let repeats = findDirectRepeats(in: chars, repeatLen: config.maxDirectRepeatLength)
        let repDetail = repeats.isEmpty
            ? L10n.tr("未发现长度 ≥\(config.maxDirectRepeatLength) bp 的内部直接重复片段", "No internal direct repeats >= \(config.maxDirectRepeatLength) bp")
            : L10n.tr("发现 \(repeats.count) 处 ≥\(config.maxDirectRepeatLength) bp 直接重复：", "\(repeats.count) direct repeat(s) >= \(config.maxDirectRepeatLength) bp: ") + repeats.prefix(3).map { "\($0.seq)@\($0.start0 + 1)" }.joined(separator: ", ")
        checks.append(
            ConstraintCheckItem(
                id: "repeats",
                title: L10n.tr("内部重复序列 (< \(config.maxDirectRepeatLength) bp)", "Direct Repeats (< \(config.maxDirectRepeatLength) bp)"),
                passed: repeats.isEmpty,
                detail: repDetail,
                violationPositions1Based: repeats.map { $0.start0 + 1 }
            )
        )

        // 5. 5' 端前 45 bp RNA Turner 2004 二级结构（含 5'-UTR 上下文与 G:U 摇摆配对）
        let upstream5UTR = (config.host == .eColi) ? "AGGAGGTA" : "GCCACC"
        let fivePrimeDG = calcRNA5PrimeHairpinDG(dnaSeq: String(optimizedDNA.prefix(45)), upstreamUTR: upstream5UTR)
        let structPassed = !config.optimizeFivePrimeStructure || fivePrimeDG >= -3.0
        checks.append(
            ConstraintCheckItem(
                id: "five_prime_hairpin",
                title: L10n.t("5' 起始区前 45 bp 发夹稳定性"),
                passed: structPassed,
                detail: String(format: L10n.tr("5' 端前 45 bp RNA 发夹 ΔG37 = %.2f kcal/mol（建议 ≥ -3.0 kcal/mol）", "5' first 45-bp RNA hairpin ΔG37 = %.2f kcal/mol (>= -3.0 kcal/mol recommended)"), fivePrimeDG),
                violationPositions1Based: structPassed ? [] : [1]
            )
        )

        // 6. 生物调控隐患基序扫描（隐匿剪接供体/受体、提前 Poly(A)、原核伪 SD/σ70、长反向重复）
        let bioHazards = scanBiologicalMotifs(dna: optimizedDNA, host: config.host)
        checks.append(
            ConstraintCheckItem(
                id: "biological_motifs",
                title: L10n.t("生物调控隐患基序审查"),
                passed: bioHazards.isEmpty,
                detail: bioHazards.isEmpty ? L10n.t("未检出隐匿剪接位点、提前 Poly(A)、伪 SD 或长反向重复") : bioHazards.joined(separator: "；"),
                violationPositions1Based: bioHazards.isEmpty ? [] : [1]
            )
        )

        return checks
    }
}
