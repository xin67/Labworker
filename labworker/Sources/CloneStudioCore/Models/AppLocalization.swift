import Foundation
import SwiftUI

/// 应用界面语言（简体中文 / 学术英文）
public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case zhHans = "zh-Hans"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .zhHans: return "简体中文"
        case .english: return "English"
        }
    }

    public var locale: Locale {
        Locale(identifier: rawValue)
    }

    public var isEnglish: Bool {
        self == .english
    }
}

private struct AppLanguageEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppLanguage = .zhHans
}

public extension EnvironmentValues {
    var appLanguage: AppLanguage {
        get { self[AppLanguageEnvironmentKey.self] }
        set { self[AppLanguageEnvironmentKey.self] = newValue }
    }
}

/// 全局双语本地化调度中心（线程安全，基于 `Resources/en_translations.json` 学术英文字典与动态模式规则）
public enum L10n {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var _currentLanguage: AppLanguage = .zhHans
    nonisolated(unsafe) private static var _cachedExactMap: [String: String]? = nil
    nonisolated(unsafe) private static var _dynamicCache: [String: String?] = [:]

    private struct DynamicRule: @unchecked Sendable {
        let regex: NSRegularExpression
        let transform: @Sendable ([String]) -> String
    }

    private static let compiledDynamicRules: [DynamicRule] = {
        let specs: [(String, @Sendable ([String]) -> String)] = [
            (#"^显示全部功能 \((\d+)\)$"#, { "Show All Modules (\($0[1]))" }),
            (#"^全部 \((\d+)\)$"#, { "All (\($0[1]))" }),
            (#"^(\d+)\s*孔板$"#, { "\($0[1])-Well Plate" }),
            (#"^(\d+)\s*孔$"#, { "\($0[1])-Well" }),
            (#"^共\s*(\d+)\s*项$"#, { "\($0[1]) items" }),
            (#"^(\d+)\s*项$"#, { "\($0[1]) items" }),
            (#"^共\s*(\d+)\s*步改造记录$"#, { "\($0[1]) construct steps" }),
            (#"^(\d+)\s*步$"#, { "\($0[1]) steps" }),
            (#"^(\d+)\s*列$"#, { "\($0[1]) cols" }),
            (#"^(\d+)\s*条$"#, { "\($0[1]) items" }),
            (#"^(\d+)\s*泳道 · (.+)$"#, { "\($0[1]) Lanes · \($0[2])" }),
            (#"^第\s*(\d+)\s*段$"#, { "Fragment \($0[1])" }),
            (#"^在 Finder 中定位:\s*(.+)$"#, { "Reveal in Finder: \($0[1])" }),
            (#"^跟随系统（当前：(.+)）$"#, {
                let colorName = L10n.lookupEnglishExact($0[1]) ?? $0[1]
                return "Match System (\(colorName))"
            }),
            (#"^手动：(.+)$"#, {
                let colorName = L10n.lookupEnglishExact($0[1]) ?? $0[1]
                return "Custom: \(colorName)"
            }),
            (#"^跟随系统 · (.+)$"#, { "System · \($0[1])" }),
            (#"^跳转到「(.+)」工作台$"#, {
                let nav = L10n.lookupEnglishExact($0[1]) ?? $0[1]
                return "Open \(nav)"
            }),
            (#"^选择 SnapGene \(\.dna\) 质粒文件$"#, { _ in "Select SnapGene (.dna) Plasmid File" })
        ]
        return specs.compactMap { pattern, transform in
            guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
            return DynamicRule(regex: regex, transform: transform)
        }
    }()

    public static var currentLanguage: AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return _currentLanguage
    }

    public static func setLanguage(_ language: AppLanguage) {
        lock.lock()
        _currentLanguage = language
        lock.unlock()
    }

    public static var isEnglish: Bool {
        currentLanguage == .english
    }

    /// 懒加载学术英文映射词典
    private static var exactMap: [String: String] {
        lock.lock()
        if let cached = _cachedExactMap {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var loaded: [String: String] = [:]
        if let url = CloneStudioResourceLocator.url(forResource: "en_translations", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            loaded = dict
        }

        lock.lock()
        if _cachedExactMap == nil {
            _cachedExactMap = loaded
        }
        let result = _cachedExactMap ?? loaded
        lock.unlock()
        return result
    }

    public static var loadedTranslationCount: Int {
        exactMap.count
    }

    public static var allExactTranslations: [String: String] {
        exactMap
    }

    public static func lookupEnglishExact(_ zh: String) -> String? {
        exactMap[zh]
    }

    /// 将静态中文文案按当前语言切换为学术英文；简体中文模式下零开销直接返回原文
    public static func t(_ zh: String) -> String {
        guard isEnglish, !zh.isEmpty else { return zh }
        if let hit = exactMap[zh] {
            return hit
        }
        lock.lock()
        if let cached = _dynamicCache[zh] {
            lock.unlock()
            return cached ?? zh
        }
        lock.unlock()

        let dyn = translateDynamic(zh)
        lock.lock()
        if _dynamicCache.count >= 1024 {
            _dynamicCache.removeAll(keepingCapacity: true)
        }
        _dynamicCache[zh] = dyn
        lock.unlock()
        return dyn ?? zh
    }

    /// 针对带插值或动态组装的中英双语直出辅助函数
    public static func tr(_ zh: @autoclosure () -> String, _ en: @autoclosure () -> String) -> String {
        isEnglish ? en() : zh()
    }

    /// 针对经组件透传的常见动态拼接文案（如孔板规格、计数徽章、片段数、工具提示前缀）执行兜底映射（预编译正则，零重复编译开销）
    private static func translateDynamic(_ zh: String) -> String? {
        let range = NSRange(zh.startIndex..., in: zh)
        for rule in compiledDynamicRules {
            guard let match = rule.regex.firstMatch(in: zh, range: range) else { continue }
            var groups: [String] = []
            groups.reserveCapacity(match.numberOfRanges)
            for idx in 0..<match.numberOfRanges {
                if let r = Range(match.range(at: idx), in: zh) {
                    groups.append(String(zh[r]))
                } else {
                    groups.append("")
                }
            }
            return rule.transform(groups)
        }
        return nil
    }
}
