import SwiftUI
import AppKit
import UniformTypeIdentifiers
import CloneStudioCore

// MARK: - 00. 全局统一三层连续圆角与静态黑白高对比调色板
public enum StudioRadius {
    /// Level 1：主浮层面板、模块卡片 (`StudioCard`)
    public static let card: CGFloat = 16
    /// Level 2：卡片内部嵌套容器、序列编辑器与侧边栏选中行 (`SequenceEditorBox`, `SidebarNavRow`)
    public static let inner: CGFloat = 10
    /// Level 3：全局交互控件统一圆角（按钮、下拉菜单、分段控件、搜索框与按钮组）
    public static let control: CGFloat = 8
}

public enum StudioPalette {
    /// 右栏主工作区背景（完整对齐 macOS 系统设置：浅色 #F6F6F6 / 深色 #1E1E1E）
    public static func workspaceBg(isLight: Bool) -> Color {
        Color(nsColor: isLight ? .underPageBackgroundColor : .windowBackgroundColor)
    }

    /// 卡片纯静表面（浅色系统纯白控件底 / 深色系统分组抬升底）
    public static func cardBg(isLight: Bool) -> Color {
        Color(nsColor: isLight ? .controlBackgroundColor : .underPageBackgroundColor)
    }

    /// 卡片细描边（对齐系统 Separator 语意色）
    public static func cardBorder(isLight: Bool) -> Color {
        Color(nsColor: .separatorColor).opacity(isLight ? 0.85 : 0.72)
    }

    /// 卡片内控件背景
    public static func controlBg(isLight: Bool) -> Color {
        isLight ? Color(nsColor: .controlBackgroundColor) : Color.white.opacity(0.08)
    }

    /// 禁用态 / 次级浅底
    public static func controlSubtleBg(isLight: Bool) -> Color {
        Color(nsColor: .quaternarySystemFill)
    }

    /// 控件清晰描边
    public static func controlBorder(isLight: Bool) -> Color {
        Color(nsColor: .separatorColor)
    }

    /// 分段器外轨背景
    public static func trackBg(isLight: Bool) -> Color {
        Color(nsColor: .tertiarySystemFill)
    }

    /// 1px 分割线
    public static func hairline(isLight: Bool) -> Color {
        Color(nsColor: .separatorColor)
    }
}

// MARK: - 00A. 轻量级外观快照（通过 SwiftUI Environment 传播，彻底避免数百个基础控件订阅全局 AppState 导致的无关重绘风暴）
public struct StudioAppearanceSnapshot: Equatable, Sendable {
    public let isLightAppearance: Bool
    public let accentColor: Color
    public let followSystemLiquidGlass: Bool
    public let effectiveLiquidGlassStrength: Double
    public let enableAmbientGlassGlow: Bool
    public let appLanguage: AppLanguage

    @MainActor
    public init(from appState: AppState) {
        self.isLightAppearance = appState.isLightAppearance
        self.accentColor = appState.accentTheme.color
        self.followSystemLiquidGlass = appState.followSystemLiquidGlass
        self.effectiveLiquidGlassStrength = appState.effectiveLiquidGlassStrength
        self.enableAmbientGlassGlow = appState.enableAmbientGlassGlow
        self.appLanguage = appState.appLanguage
    }

    public init(
        isLightAppearance: Bool = true,
        accentColor: Color = .blue,
        followSystemLiquidGlass: Bool = true,
        effectiveLiquidGlassStrength: Double = 0.50,
        enableAmbientGlassGlow: Bool = false,
        appLanguage: AppLanguage = .zhHans
    ) {
        self.isLightAppearance = isLightAppearance
        self.accentColor = accentColor
        self.followSystemLiquidGlass = followSystemLiquidGlass
        self.effectiveLiquidGlassStrength = effectiveLiquidGlassStrength
        self.enableAmbientGlassGlow = enableAmbientGlassGlow
        self.appLanguage = appLanguage
    }
}

private struct StudioAppearanceEnvironmentKey: EnvironmentKey {
    static let defaultValue = StudioAppearanceSnapshot()
}

private struct StudioSidebarVisibleEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

private struct StudioDetailWidthEnvironmentKey: EnvironmentKey {
    static let defaultValue: CGFloat = 920
}

public extension EnvironmentValues {
    var studioAppearance: StudioAppearanceSnapshot {
        get { self[StudioAppearanceEnvironmentKey.self] }
        set { self[StudioAppearanceEnvironmentKey.self] = newValue }
    }

    var studioIsSidebarVisible: Bool {
        get { self[StudioSidebarVisibleEnvironmentKey.self] }
        set { self[StudioSidebarVisibleEnvironmentKey.self] = newValue }
    }

    var studioDetailWidth: CGFloat {
        get { self[StudioDetailWidthEnvironmentKey.self] }
        set { self[StudioDetailWidthEnvironmentKey.self] = newValue }
    }
}

public enum StudioScrollEdgeStyle {
    case soft
    case hard
    case automatic
}

private struct StudioActiveWindowOpacityModifier: ViewModifier {
    @Environment(\.appearsActive) private var appearsActive
    let inactiveOpacity: Double

    func body(content: Content) -> some View {
        content.opacity(appearsActive ? 1.0 : inactiveOpacity)
    }
}

// MARK: - 00B. macOS 27 原生 Liquid Glass 与 HDR 高动态范围光学辅助
public enum StudioGlassSupport {
    /// HDR 整体增益：0 = 完全 SDR，1 = 旧版强度。默认 0.30，一处调节全局生效
    public static let hdrGain: Double = 0.30

    /// 支持 HDR 扩展动态范围的颜色暴露调节（基于轻量级外观快照，零全局订阅开销）
    public static func hdrColor(_ base: Color, exposure: Double = 0.28, appearance: StudioAppearanceSnapshot) -> Color {
        guard appearance.enableAmbientGlassGlow, exposure > 0.001 else { return base }
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return base.exposureAdjust(exposure * hdrGain)
        }
        #endif
        return base
    }

    /// 支持 HDR 扩展动态范围的颜色暴露调节（开启 HDR 高光时提升高光余量，关闭时回归标准 SDR）
    public static func hdrColor(_ base: Color, exposure: Double = 0.28, appState: AppState) -> Color {
        guard appState.enableAmbientGlassGlow, exposure > 0.001 else { return base }
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return base.exposureAdjust(exposure * hdrGain)
        }
        #endif
        return base
    }

    /// 针对亮色/暗色工作区卡片优化的 HDR 玻璃高光描边（基于轻量级外观快照）
    public static func specularRimColor(
        isLight: Bool,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        appearance: StudioAppearanceSnapshot
    ) -> Color {
        if disabled {
            return isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.08)
        }
        if prominent || selected {
            if let tint, selected && !prominent {
                return hdrColor(tint, exposure: 0.36, appearance: appearance).opacity(isLight ? 0.52 : 0.62)
            }
            return hdrColor(.white, exposure: 0.45, appearance: appearance).opacity(isLight ? 0.44 : 0.32)
        }
        if let tint {
            return tint.opacity(isLight ? 0.24 : 0.36)
        }
        return Color.white.opacity(isLight ? 0.55 : 0.22)
    }

    /// 针对亮色/暗色工作区卡片优化的 HDR 玻璃高光描边（确保纯白/纯黑静卡上玻璃轮廓依然锐利通透）
    public static func specularRimColor(
        isLight: Bool,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        appState: AppState
    ) -> Color {
        if disabled {
            return isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.08)
        }
        if prominent || selected {
            if let tint, selected && !prominent {
                return hdrColor(tint, exposure: 0.36, appState: appState).opacity(isLight ? 0.52 : 0.62)
            }
            return hdrColor(.white, exposure: 0.45, appState: appState).opacity(isLight ? 0.44 : 0.32)
        }
        if let tint {
            return tint.opacity(isLight ? 0.24 : 0.36)
        }
        return Color.white.opacity(isLight ? 0.55 : 0.22)
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    public static func buttonGlass(
        appearance: StudioAppearanceSnapshot,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        interactive: Bool = true
    ) -> Glass {
        glassWithStrength(
            appearance.effectiveLiquidGlassStrength,
            appearance: appearance,
            tint: tint,
            prominent: prominent,
            selected: selected,
            disabled: disabled,
            interactive: interactive
        )
    }

    @available(macOS 26.0, *)
    public static func glassWithStrength(
        _ rawStrength: Double,
        appearance: StudioAppearanceSnapshot,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        interactive: Bool = true
    ) -> Glass {
        let s = min(1.0, max(0.0, rawStrength))
        let resolvedTint = tint ?? appearance.accentColor
        let isLight = appearance.isLightAppearance
        let surfaceTintBase: Color = isLight
            ? Color.white
            : Color(red: 0.18, green: 0.19, blue: 0.22)

        let baseGlass: Glass
        if s < 0.22 {
            if s > 0.04 {
                let ratio = (s - 0.04) / 0.18
                baseGlass = .clear.tint(surfaceTintBase.opacity(ratio * (isLight ? 0.14 : 0.18)))
            } else {
                baseGlass = .clear
            }
        } else if s < 0.62 {
            let ratio = (s - 0.22) / 0.40
            if ratio > 0.15 {
                let tintCol = surfaceTintBase.opacity(ratio * (isLight ? 0.18 : 0.22))
                baseGlass = .regular.tint(tintCol)
            } else {
                baseGlass = .regular
            }
        } else {
            let ratio = (s - 0.62) / 0.38
            let tintOpacity = (isLight ? 0.22 : 0.26) + ratio * (isLight ? 0.34 : 0.36)
            baseGlass = .regular.tint(surfaceTintBase.opacity(tintOpacity))
        }

        let configured: Glass
        if disabled {
            configured = .regular
        } else if prominent || selected {
            let promBoost = 0.72 + s * 0.08
            configured = .regular.tint(
                hdrColor(resolvedTint, exposure: 0.38, appearance: appearance)
                    .opacity(isLight ? min(0.80, promBoost + 0.04) : min(0.76, promBoost))
            )
        } else {
            configured = baseGlass
        }
        return (interactive && !disabled) ? configured.interactive() : configured
    }

    /// 构建遵循连续 Liquid Glass 强度 (`effectiveLiquidGlassStrength` 0.0~1.0)、系统设置同步及 HDR 浸染规则的原生 SwiftUI `Glass`
    @available(macOS 26.0, *)
    public static func buttonGlass(
        appState: AppState,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        interactive: Bool = true
    ) -> Glass {
        glassWithStrength(
            appState.effectiveLiquidGlassStrength,
            appState: appState,
            tint: tint,
            prominent: prominent,
            selected: selected,
            disabled: disabled,
            interactive: interactive
        )
    }

    @available(macOS 26.0, *)
    public static func glassWithStrength(
        _ rawStrength: Double,
        appState: AppState,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        interactive: Bool = true
    ) -> Glass {
        let s = min(1.0, max(0.0, rawStrength))
        let resolvedTint = tint ?? appState.accentTheme.color
        let isLight = appState.isLightAppearance
        let surfaceTintBase: Color = isLight
            ? Color.white
            : Color(red: 0.18, green: 0.19, blue: 0.22)

        let baseGlass: Glass
        if s < 0.22 {
            // 清透区间 (Clear)：高透光学折射，随强度微幅叠加柔和玻璃釉色
            if s > 0.04 {
                let ratio = (s - 0.04) / 0.18
                baseGlass = .clear.tint(surfaceTintBase.opacity(ratio * (isLight ? 0.14 : 0.18)))
            } else {
                baseGlass = .clear
            }
        } else if s < 0.62 {
            // 标准区间 (Regular)：平衡折射与磨砂对比
            let ratio = (s - 0.22) / 0.40
            if ratio > 0.15 {
                let tintCol = surfaceTintBase.opacity(ratio * (isLight ? 0.18 : 0.22))
                baseGlass = .regular.tint(tintCol)
            } else {
                baseGlass = .regular
            }
        } else {
            // 浸染区间 (Tinted)：随强度提升增强雾度浸染，近似系统设置右端效果
            let ratio = (s - 0.62) / 0.38
            let tintOpacity = (isLight ? 0.22 : 0.26) + ratio * (isLight ? 0.34 : 0.36)
            baseGlass = .regular.tint(surfaceTintBase.opacity(tintOpacity))
        }

        let configured: Glass
        if disabled {
            configured = .regular
        } else if prominent || selected {
            let promBoost = 0.72 + s * 0.08
            configured = .regular.tint(
                hdrColor(resolvedTint, exposure: 0.38, appState: appState)
                    .opacity(isLight ? min(0.80, promBoost + 0.04) : min(0.76, promBoost))
            )
        } else {
            // 非高亮的次级按钮保持通透中性玻璃底面，避免背景色与前景文字/图标同色淹没
            configured = baseGlass
        }
        return (interactive && !disabled) ? configured.interactive() : configured
    }
    #endif

    public static func dynamicRange(for appearance: StudioAppearanceSnapshot) -> Image.DynamicRange {
        appearance.enableAmbientGlassGlow ? .constrainedHigh : .standard
    }

    public static func dynamicRange(for appState: AppState) -> Image.DynamicRange {
        appState.enableAmbientGlassGlow ? .constrainedHigh : .standard
    }
}

/// macOS 14/15 磨砂玻璃按钮回退样式（macOS 26+ 自动使用原生 Liquid Glass，内置桌面指针悬停反馈）
private struct StudioLegacyMaterialButtonStyle: ButtonStyle {
    let appearance: StudioAppearanceSnapshot
    let tint: Color?
    let isProminent: Bool
    let isSelected: Bool
    let isDisabled: Bool
    let isCircle: Bool
    let controlSize: ControlSize
    let fillWidth: Bool
    var showMenuIndicator: Bool = false

    @State private var isHovered: Bool = false

    private var controlHeight: CGFloat {
        switch controlSize {
        case .mini: return 18
        case .small: return 20
        case .large: return 28
        case .extraLarge: return 34
        default: return 24
        }
    }

    private var horizontalPadding: CGFloat {
        switch controlSize {
        case .mini: return 7
        case .small: return 8
        case .large: return isCircle ? 0 : 11
        case .extraLarge: return 14
        default: return 10
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let isLight = appearance.isLightAppearance
        let isActiveHighlight = (isProminent || isSelected) && !isDisabled
        let resolvedTint = tint ?? appearance.accentColor
        let borderColor = StudioGlassSupport.specularRimColor(
            isLight: isLight,
            tint: isActiveHighlight ? resolvedTint : nil,
            prominent: isActiveHighlight,
            selected: false,
            disabled: isDisabled,
            appearance: appearance
        )
        let fgColor: Color = {
            if isDisabled {
                return .secondary.opacity(0.60)
            } else if isActiveHighlight {
                return .white
            } else {
                return tint ?? .primary
            }
        }()
        let shape = isCircle ? AnyShape(Circle()) : AnyShape(Capsule(style: .continuous))

        return HStack(spacing: isCircle ? 0 : (controlSize == .large ? 4.5 : 4)) {
            configuration.label
            if showMenuIndicator {
                Image(systemName: "chevron.down")
                    .font(.system(size: controlSize == .small ? 8 : 8.5, weight: .bold))
                    .opacity(0.7)
            }
        }
        .font(.system(size: controlSize == .small ? 11 : 12, weight: isActiveHighlight ? .semibold : .medium))
        .foregroundStyle(fgColor)
        .padding(.horizontal, isCircle ? 0 : horizontalPadding)
        .frame(minWidth: isCircle ? controlHeight : nil, maxWidth: fillWidth ? .infinity : nil)
        .frame(height: controlHeight)
        .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
        .background {
            if isActiveHighlight {
                shape.fill(resolvedTint.opacity(isLight ? (isHovered ? 0.94 : 0.88) : (isHovered ? 0.88 : 0.80)))
            } else {
                ZStack {
                    shape.fill(.regularMaterial)
                    if isHovered && !isDisabled {
                        shape.fill(Color.primary.opacity(isLight ? 0.045 : 0.085))
                    }
                }
            }
        }
        .overlay {
            shape.stroke(borderColor, lineWidth: 0.75)
        }
        .contentShape(shape)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

#if compiler(>=6.2)
/// 当用户手动脱离“跟随系统设置”调整 Liquid Glass 滑块时，或用于修复 macOS 27 `Menu` 忽略 `.buttonStyle(.glass)` 时的原生 Glass ButtonStyle
@available(macOS 26.0, *)
private struct StudioManualGlassButtonStyle: ButtonStyle {
    let appearance: StudioAppearanceSnapshot
    let tint: Color?
    let isProminent: Bool
    let isSelected: Bool
    let isDisabled: Bool
    let isCircle: Bool
    let controlSize: ControlSize
    let fillWidth: Bool
    var usePureSystemGlass: Bool = false
    var showMenuIndicator: Bool = false

    private var controlHeight: CGFloat {
        switch controlSize {
        case .mini: return 18
        case .small: return 20
        case .large: return 28
        case .extraLarge: return 34
        default: return 24
        }
    }

    private var horizontalPadding: CGFloat {
        switch controlSize {
        case .mini: return 7
        case .small: return 8
        case .large: return isCircle ? 0 : 11
        case .extraLarge: return 14
        default: return 10
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let isLight = appearance.isLightAppearance
        let isActiveHighlight = (isProminent || isSelected) && !isDisabled
        let resolvedTint = tint ?? appearance.accentColor
        let borderColor = StudioGlassSupport.specularRimColor(
            isLight: isLight,
            tint: isActiveHighlight ? resolvedTint : nil,
            prominent: isActiveHighlight,
            selected: false,
            disabled: isDisabled,
            appearance: appearance
        )
        let fgColor: Color = {
            if isDisabled {
                return .secondary.opacity(0.60)
            } else if isActiveHighlight {
                return .white
            } else {
                return tint ?? .primary
            }
        }()
        let shape = isCircle ? AnyShape(Circle()) : AnyShape(Capsule(style: .continuous))
        let glass: Glass = {
            if usePureSystemGlass {
                return isDisabled ? .regular : .regular.interactive()
            }
            return StudioGlassSupport.buttonGlass(
                appearance: appearance,
                tint: isActiveHighlight ? resolvedTint : nil,
                prominent: isActiveHighlight,
                selected: isActiveHighlight,
                disabled: isDisabled,
                interactive: !isDisabled
            )
        }()
        return HStack(spacing: isCircle ? 0 : (controlSize == .large ? 4.5 : 4)) {
            configuration.label
            if showMenuIndicator {
                Image(systemName: "chevron.down")
                    .font(.system(size: controlSize == .small ? 8 : 8.5, weight: .bold))
                    .opacity(0.7)
            }
        }
        .font(.system(size: controlSize == .small ? 11 : 12, weight: isActiveHighlight ? .semibold : .medium))
        .foregroundStyle(fgColor)
        .padding(.horizontal, isCircle ? 0 : horizontalPadding)
        .frame(minWidth: isCircle ? controlHeight : nil, maxWidth: fillWidth ? .infinity : nil)
        .frame(height: controlHeight)
        .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
        .glassEffect(glass, in: shape)
        .overlay {
            if !usePureSystemGlass {
                shape.stroke(borderColor, lineWidth: 0.75)
            }
        }
        .contentShape(shape)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
#endif

private struct StudioJoinedSegmentButtonStyle: ButtonStyle {
    let isLight: Bool
    let isDisabled: Bool
    @State private var isHovered: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Capsule(style: .continuous)
                    .fill(
                        configuration.isPressed
                            ? Color.primary.opacity(isLight ? 0.11 : 0.18)
                            : (isHovered && !isDisabled ? Color.primary.opacity(isLight ? 0.06 : 0.11) : Color.clear)
                    )
                    .padding(2)
            )
            .scaleEffect(configuration.isPressed ? 0.965 : 1.0)
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

/// 跨 macOS 14/15/26+ 兼容的玻璃组容器（macOS 26+ 使用原生 `GlassEffectContainer`，低版本直接透传布局）
public struct StudioGlassContainerCompat<Content: View>: View {
    public let spacing: CGFloat
    public let content: Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

private struct StudioNativeOrManualGlassButtonModifier: ViewModifier {
    @Environment(\.studioAppearance) private var appearance
    let tint: Color?
    let isProminent: Bool
    let isSelected: Bool
    let isDisabled: Bool
    let isCircle: Bool
    let controlSize: ControlSize
    let fillWidth: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if appearance.followSystemLiquidGlass {
                let isActiveHighlight = (isProminent || isSelected) && !isDisabled
                Group {
                    if isActiveHighlight {
                        content
                            .buttonStyle(.glassProminent)
                            .tint(tint ?? appearance.accentColor)
                    } else {
                        // 非高亮按钮统一保持通透中性 `.glass`，禁止传彩色 `.tint` 淹没前景色
                        content
                            .buttonStyle(.glass)
                            .tint(nil)
                    }
                }
                .controlSize(controlSize)
                .buttonBorderShape(isCircle ? .circle : .capsule)
                .disabled(isDisabled)
                .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
            } else {
                content
                    .buttonStyle(
                        StudioManualGlassButtonStyle(
                            appearance: appearance,
                            tint: tint,
                            isProminent: isProminent,
                            isSelected: isSelected,
                            isDisabled: isDisabled,
                            isCircle: isCircle,
                            controlSize: controlSize,
                            fillWidth: fillWidth
                        )
                    )
                    .disabled(isDisabled)
                    .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
            }
        } else {
            legacyBody(content: content)
        }
        #else
        legacyBody(content: content)
        #endif
    }

    @ViewBuilder
    private func legacyBody(content: Content) -> some View {
        let isAccentActive = (isProminent || isSelected) && !isDisabled
        let effectiveTint = isAccentActive ? (tint ?? appearance.accentColor) : (tint == .red ? Color.red : nil)
        if isAccentActive {
            content
                .buttonStyle(.borderedProminent)
                .controlSize(controlSize)
                .buttonBorderShape(isCircle ? .circle : .capsule)
                .tint(effectiveTint)
                .disabled(isDisabled)
                .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        } else {
            content
                .buttonStyle(.bordered)
                .controlSize(controlSize)
                .buttonBorderShape(isCircle ? .circle : .capsule)
                .tint(effectiveTint)
                .disabled(isDisabled)
                .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        }
    }
}

private struct StudioNativeOrManualGlassMenuModifier: ViewModifier {
    @Environment(\.studioAppearance) private var appearance
    let tint: Color?
    let isDisabled: Bool
    let isCircle: Bool
    let controlSize: ControlSize
    let hideIndicator: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                // macOS 27 `Menu` 会忽略 `.buttonStyle(.glass)` 并回退为不透明灰底，改用 `.menuStyle(.button)` + 原生 `.glassEffect` ButtonStyle 确保材质与命中区域一致
                .menuStyle(.button)
                .buttonStyle(
                    StudioManualGlassButtonStyle(
                        appearance: appearance,
                        tint: tint,
                        isProminent: false,
                        isSelected: false,
                        isDisabled: isDisabled,
                        isCircle: isCircle,
                        controlSize: controlSize,
                        fillWidth: false,
                        usePureSystemGlass: appearance.followSystemLiquidGlass,
                        showMenuIndicator: !hideIndicator
                    )
                )
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(isDisabled)
                .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        } else {
            legacyMenuBody(content: content)
        }
        #else
        legacyMenuBody(content: content)
        #endif
    }

    private func legacyMenuBody(content: Content) -> some View {
        content
            .menuStyle(.button)
            .buttonStyle(
                StudioLegacyMaterialButtonStyle(
                    appearance: appearance,
                    tint: tint,
                    isProminent: false,
                    isSelected: false,
                    isDisabled: isDisabled,
                    isCircle: isCircle,
                    controlSize: controlSize,
                    fillWidth: false,
                    showMenuIndicator: !hideIndicator
                )
            )
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(isDisabled)
            .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
    }
}

private struct StudioJoinedGlassCapsuleModifier: ViewModifier {
    @Environment(\.studioAppearance) private var appearance
    let tint: Color?
    let selected: Bool
    let strokeWidth: CGFloat

    func body(content: Content) -> some View {
        let isLight = appearance.isLightAppearance
        let rimColor = StudioGlassSupport.specularRimColor(
            isLight: isLight,
            tint: tint,
            selected: selected,
            appearance: appearance
        )
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 0) {
                content
                    .glassEffect(
                        StudioGlassSupport.buttonGlass(
                            appearance: appearance,
                            tint: tint,
                            selected: selected,
                            interactive: true
                        ),
                        in: Capsule(style: .continuous)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(rimColor, lineWidth: strokeWidth)
                            .allowsHitTesting(false)
                    )
            }
            .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        } else {
            legacyCapsule(content: content, rimColor: rimColor)
        }
        #else
        legacyCapsule(content: content, rimColor: rimColor)
        #endif
    }

    private func legacyCapsule(content: Content, rimColor: Color) -> some View {
        content
            .background(
                Capsule(style: .continuous)
                    .fill(.regularMaterial)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(rimColor, lineWidth: strokeWidth)
                    .allowsHitTesting(false)
            )
            .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
    }
}

public extension View {
    /// 仅当提供非空前景色时显式着色；留空时由系统 `.glassProminent` 自动匹配明暗与激活对比度
    @ViewBuilder
    func studioOptionalForeground(_ color: Color?) -> some View {
        if let color {
            foregroundStyle(color)
        } else {
            self
        }
    }

    /// 仅当提供非空辅助标签时附加 VoiceOver 无障碍描述（专用于纯图标按钮，避免覆盖图文按钮的默认读屏标签）
    @ViewBuilder
    func studioOptionalAccessibilityLabel(_ label: String?) -> some View {
        if let label, !label.isEmpty {
            accessibilityLabel(label)
        } else {
            self
        }
    }

    /// 统一采用 macOS 26+ 原生 `.buttonStyle(.glass / .glassProminent)`；macOS 14/15 自动降级为 `.regularMaterial` 胶囊按钮
    func studioGlassButton(
        tint: Color? = nil,
        isProminent: Bool = false,
        isSelected: Bool = false,
        isDisabled: Bool = false,
        isCircle: Bool = false,
        controlSize: ControlSize = .regular,
        fillWidth: Bool = false
    ) -> some View {
        modifier(
            StudioNativeOrManualGlassButtonModifier(
                tint: tint,
                isProminent: isProminent,
                isSelected: isSelected,
                isDisabled: isDisabled,
                isCircle: isCircle,
                controlSize: controlSize,
                fillWidth: fillWidth
            )
        )
    }

    /// 统一采用 macOS 26+ 原生 `.glassEffect` 驱动下拉菜单；macOS 14/15 自动回退磨砂材质
    func studioGlassMenu(
        tint: Color? = nil,
        isDisabled: Bool = false,
        isCircle: Bool = false,
        controlSize: ControlSize = .regular,
        hideIndicator: Bool = false
    ) -> some View {
        modifier(
            StudioNativeOrManualGlassMenuModifier(
                tint: tint,
                isDisabled: isDisabled,
                isCircle: isCircle,
                controlSize: controlSize,
                hideIndicator: hideIndicator
            )
        )
    }

    /// 连体胶囊组件（工具栏合并按钮、质粒文件控件等）统一的玻璃容器包裹
    func studioJoinedGlassCapsule(
        tint: Color? = nil,
        selected: Bool = false,
        strokeWidth: CGFloat = 0.75
    ) -> some View {
        modifier(
            StudioJoinedGlassCapsuleModifier(
                tint: tint,
                selected: selected,
                strokeWidth: strokeWidth
            )
        )
    }

    /// 跨版本玻璃表面修饰符：macOS 26+ 使用原生 `.glassEffect`，macOS 14/15 回退 `.regularMaterial`
    @ViewBuilder
    func studioGlassSurfaceCompat<S: Shape>(
        appState: AppState,
        tint: Color? = nil,
        prominent: Bool = false,
        selected: Bool = false,
        disabled: Bool = false,
        interactive: Bool = true,
        rawStrengthOverride: Double? = nil,
        in shape: S
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if let override = rawStrengthOverride {
                self.glassEffect(
                    StudioGlassSupport.glassWithStrength(
                        override,
                        appState: appState,
                        tint: tint,
                        prominent: prominent,
                        selected: selected,
                        disabled: disabled,
                        interactive: interactive
                    ),
                    in: shape
                )
            } else {
                self.glassEffect(
                    StudioGlassSupport.buttonGlass(
                        appState: appState,
                        tint: tint,
                        prominent: prominent,
                        selected: selected,
                        disabled: disabled,
                        interactive: interactive
                    ),
                    in: shape
                )
            }
        } else {
            self.background {
                if (prominent || selected), !disabled {
                    shape.fill((tint ?? appState.accentTheme.color).opacity(appState.isLightAppearance ? 0.85 : 0.78))
                } else {
                    shape.fill(.regularMaterial)
                }
            }
        }
        #else
        self.background {
            if (prominent || selected), !disabled {
                shape.fill((tint ?? appState.accentTheme.color).opacity(appState.isLightAppearance ? 0.85 : 0.78))
            } else {
                shape.fill(.regularMaterial)
            }
        }
        #endif
    }

    /// 跨版本官方滚动边缘渐进模糊：macOS 26+ 调用 `.scrollEdgeEffectStyle(_:for:)`，macOS 14/15 无副作用回退
    @ViewBuilder
    func studioScrollEdgeEffectCompat(
        _ style: StudioScrollEdgeStyle = .soft,
        for edges: Edge.Set = .top
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            switch style {
            case .soft:
                self.scrollEdgeEffectStyle(.soft, for: edges)
            case .hard:
                self.scrollEdgeEffectStyle(.hard, for: edges)
            case .automatic:
                self.scrollEdgeEffectStyle(.automatic, for: edges)
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// 随窗口激活状态（`appearsActive`）自动衰减不透明度，对齐 macOS 原生侧边栏/工具栏失焦表现
    func studioActiveWindowOpacity(_ inactiveOpacity: Double = 0.65) -> some View {
        modifier(StudioActiveWindowOpacityModifier(inactiveOpacity: inactiveOpacity))
    }

    /// 跨版本顶部吸顶模糊顶栏：macOS 26+ 使用 `.scrollEdgeEffectStyle(.soft)` + `.safeAreaBar`，macOS 14/15 回退 `.safeAreaInset`
    @ViewBuilder
    func studioSafeAreaTopBarCompat<BarContent: View>(
        @ViewBuilder bar: @escaping () -> BarContent
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self
                .scrollEdgeEffectStyle(.soft, for: .top)
                .safeAreaBar(edge: .top, spacing: 0) {
                    bar()
                }
        } else {
            self.safeAreaInset(edge: .top, spacing: 0) {
                bar()
                    .background(.bar)
                    .overlay(alignment: .bottom) {
                        Divider().opacity(0.6)
                    }
            }
        }
        #else
        self.safeAreaInset(edge: .top, spacing: 0) {
            bar()
                .background(.bar)
                .overlay(alignment: .bottom) {
                    Divider().opacity(0.6)
                }
        }
        #endif
    }

    /// 跨版本几何尺寸监听：macOS 15+ 使用 `.onGeometryChange`，macOS 14 使用 `GeometryReader` 回退
    @ViewBuilder
    func studioOnGeometryChangeCompat<T: Equatable & Sendable>(
        for type: T.Type,
        of transform: @escaping @Sendable (GeometryProxy) -> T,
        action: @escaping (T) -> Void
    ) -> some View {
        if #available(macOS 15.0, *) {
            self.onGeometryChange(for: type, of: transform, action: action)
        } else {
            self.background {
                GeometryReader { proxy in
                    let val = transform(proxy)
                    Color.clear
                        .onAppear { action(val) }
                        .onChange(of: val) { _, newVal in action(newVal) }
                }
            }
        }
    }
}

// MARK: - 00C. 防误聚焦玻璃搜索输入框（未点击时绝不自动获得焦点，彻底杜绝未点击光标闪烁）
public struct StudioNoAutoFocusSearchField: NSViewRepresentable {
    public let placeholder: String
    @Binding public var text: String
    @Binding public var focusTrigger: Int

    public init(
        placeholder: String,
        text: Binding<String>,
        focusTrigger: Binding<Int>
    ) {
        self.placeholder = placeholder
        self._text = text
        self._focusTrigger = focusTrigger
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    public func makeNSView(context: Context) -> PassiveFocusSearchNSTextField {
        let field = PassiveFocusSearchNSTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.backgroundColor = .clear
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.lineBreakMode = .byTruncatingTail
        field.maximumNumberOfLines = 1
        field.font = .systemFont(ofSize: 13)
        field.textColor = .labelColor
        let localizedPlaceholder = L10n.t(placeholder)
        field.placeholderAttributedString = NSAttributedString(
            string: localizedPlaceholder,
            attributes: [
                .foregroundColor: NSColor.secondaryLabelColor,
                .font: NSFont.systemFont(ofSize: 13)
            ]
        )
        field.stringValue = text
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.onExternalFocusReset = { [weak coordinator = context.coordinator] in
            coordinator?.installOutsideClickMonitor()
        }
        context.coordinator.textField = field
        context.coordinator.lastFocusTrigger = focusTrigger
        return field
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, nsView: PassiveFocusSearchNSTextField, context: Context) -> CGSize? {
        let fitting = nsView.fittingSize
        return CGSize(width: proposal.width ?? fitting.width, height: fitting.height)
    }

    public func updateNSView(_ nsView: PassiveFocusSearchNSTextField, context: Context) {
        context.coordinator.parent = self
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        let localizedPlaceholder = L10n.t(placeholder)
        if nsView.placeholderString != localizedPlaceholder {
            nsView.placeholderAttributedString = NSAttributedString(
                string: localizedPlaceholder,
                attributes: [
                    .foregroundColor: NSColor.secondaryLabelColor,
                    .font: NSFont.systemFont(ofSize: 13)
                ]
            )
        }
        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            context.coordinator.activateFocus(on: nsView)
        }
    }

    public final class PassiveFocusSearchNSTextField: NSTextField {
        var allowUserFocus: Bool = false
        var onExternalFocusReset: (() -> Void)?

        public override var acceptsFirstResponder: Bool {
            allowUserFocus
        }

        public override func mouseDown(with event: NSEvent) {
            allowUserFocus = true
            window?.makeFirstResponder(self)
            onExternalFocusReset?()
            super.mouseDown(with: event)
        }
    }

    public final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: StudioNoAutoFocusSearchField
        weak var textField: PassiveFocusSearchNSTextField?
        var lastFocusTrigger: Int = 0
        nonisolated(unsafe) private var mouseMonitor: Any?

        init(parent: StudioNoAutoFocusSearchField) {
            self.parent = parent
        }

        deinit {
            if let monitor = mouseMonitor {
                NSEvent.removeMonitor(monitor)
                mouseMonitor = nil
            }
        }

        @MainActor
        func activateFocus(on field: PassiveFocusSearchNSTextField) {
            field.allowUserFocus = true
            DispatchQueue.main.async { [weak self, weak field] in
                guard let field, let window = field.window else { return }
                window.makeFirstResponder(field)
                self?.installOutsideClickMonitor()
            }
        }

        @MainActor
        func installOutsideClickMonitor() {
            guard mouseMonitor == nil else { return }
            mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                guard let self,
                      let field = self.textField,
                      let window = field.window,
                      event.window === window else {
                    return event
                }
                let hitHost = field.superview ?? field
                let pt = hitHost.convert(event.locationInWindow, from: nil)
                let expanded = hitHost.bounds.insetBy(dx: -36, dy: -8)
                if !expanded.contains(pt) {
                    field.allowUserFocus = false
                    window.makeFirstResponder(nil)
                    self.removeOutsideClickMonitor()
                }
                return event
            }
        }

        @MainActor
        private func removeOutsideClickMonitor() {
            if let monitor = mouseMonitor {
                NSEvent.removeMonitor(monitor)
                mouseMonitor = nil
            }
        }

        public func controlTextDidBeginEditing(_ obj: Notification) {
            MainActor.assumeIsolated {
                installOutsideClickMonitor()
            }
        }

        public func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            let val = field.stringValue
            MainActor.assumeIsolated {
                if parent.text != val {
                    parent.text = val
                }
            }
        }

        public func controlTextDidEndEditing(_ obj: Notification) {
            MainActor.assumeIsolated {
                textField?.allowUserFocus = false
                removeOutsideClickMonitor()
            }
        }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                return MainActor.assumeIsolated {
                    if !parent.text.isEmpty {
                        parent.text = ""
                        textField?.stringValue = ""
                    } else {
                        textField?.allowUserFocus = false
                        textField?.window?.makeFirstResponder(nil)
                        removeOutsideClickMonitor()
                    }
                    return true
                }
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                return MainActor.assumeIsolated {
                    textField?.allowUserFocus = false
                    textField?.window?.makeFirstResponder(nil)
                    removeOutsideClickMonitor()
                    return true
                }
            }
            return false
        }
    }
}

// MARK: - 0. 原生 macOS 毛玻璃高斯模糊视图 (NSVisualEffectView 封装，供窗口级侧边栏背板使用)
public struct VisualEffectBlurView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var state: NSVisualEffectView.State
    
    public init(
        material: NSVisualEffectView.Material = .sidebar,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }
    
    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = true
        return view
    }
    
    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material { nsView.material = material }
        if nsView.blendingMode != blendingMode { nsView.blendingMode = blendingMode }
        if nsView.state != state { nsView.state = state }
    }
}

// MARK: - 0B. 层次化分段胶囊按钮组与全宽/双列胶囊按钮

/// 单个胶囊内嵌按钮项（用于 `StudioSegmentedPillGroup` 内部，自带竖向分割线）
public struct StudioPillGroupItem: Identifiable {
    public let id: String
    public let title: String
    public let icon: String?
    public let tint: Color?
    public let isDisabled: Bool
    public let help: String?
    public let action: () -> Void
    
    public init(
        id: String? = nil,
        title: String,
        icon: String? = nil,
        tint: Color? = nil,
        isDisabled: Bool = false,
        help: String? = nil,
        action: @escaping () -> Void
    ) {
        self.id = id ?? title
        self.title = title
        self.icon = icon
        self.tint = tint
        self.isDisabled = isDisabled
        self.help = help
        self.action = action
    }
}

/// 原生 Liquid Glass 胶囊组合按钮组（macOS 26+ 使用 `GlassEffectContainer` + 胶囊玻璃材质并完整保留图文标签）
public struct StudioSegmentedPillGroup: View {
    @Environment(\.studioAppearance) private var appearance
    public let items: [StudioPillGroupItem]
    public var expandEqually: Bool = false
    
    public init(items: [StudioPillGroupItem], expandEqually: Bool = false) {
        self.items = items
        self.expandEqually = expandEqually
    }
    
    @ViewBuilder
    private func itemLabel(_ item: StudioPillGroupItem) -> some View {
        let displayTitle = L10n.t(item.title)
        if let icon = item.icon, !icon.isEmpty, !displayTitle.isEmpty {
            Label(displayTitle, systemImage: icon)
                .labelStyle(.titleAndIcon)
        } else if let icon = item.icon, !icon.isEmpty {
            Image(systemName: icon)
                .accessibilityLabel(L10n.t(item.help ?? "操作"))
        } else {
            Text(displayTitle)
        }
    }
    
    public var body: some View {
        let _ = appearance.appLanguage
        let isLight = appearance.isLightAppearance
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(StudioPalette.hairline(isLight: isLight))
                        .frame(width: 1, height: 14)
                }
                let isDestructive = (item.tint == .red)
                Button(role: isDestructive ? .destructive : nil, action: item.action) {
                    itemLabel(item)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(
                            item.isDisabled
                                ? Color.secondary.opacity(0.60)
                                : (isDestructive ? Color.red : Color.primary)
                        )
                        .padding(.horizontal, item.title.isEmpty ? 10 : 12)
                        .frame(height: 28)
                        .frame(maxWidth: expandEqually ? .infinity : nil)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StudioJoinedSegmentButtonStyle(isLight: isLight, isDisabled: item.isDisabled))
                .disabled(item.isDisabled)
                .help(L10n.t(item.help ?? item.title))
            }
        }
        .fixedSize(horizontal: !expandEqually, vertical: false)
        .studioJoinedGlassCapsule()
    }
}

/// 独立胶囊按钮（直接由 macOS 27 原生 `.buttonStyle(.glass / .glassProminent)` 驱动）
public struct StudioActionPillButton: View {
    @Environment(\.appLanguage) private var appLanguage
    public let title: String
    public var icon: String? = nil
    public var tint: Color? = nil
    public var isProminent: Bool = false
    public var compact: Bool = false
    public var fillWidth: Bool = false
    public var isDisabled: Bool = false
    public var help: String? = nil
    public let action: () -> Void
    
    public init(
        title: String,
        icon: String? = nil,
        tint: Color? = nil,
        isProminent: Bool = false,
        compact: Bool = false,
        fillWidth: Bool = false,
        isDisabled: Bool = false,
        help: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.isProminent = isProminent
        self.compact = compact
        self.fillWidth = fillWidth
        self.isDisabled = isDisabled
        self.help = help
        self.action = action
    }
    
    public var body: some View {
        let _ = appLanguage
        let displayTitle = L10n.t(title)
        let isIconOnly = displayTitle.isEmpty && (icon?.isEmpty == false)
        let isDestructive = (tint == .red)
        let fgColor: Color? = isDisabled
            ? .secondary.opacity(0.60)
            : (isProminent ? nil : (isDestructive ? .red : .primary))
        let btn = Button(role: isDestructive ? .destructive : nil, action: action) {
            Group {
                if let icon = icon, !icon.isEmpty, !displayTitle.isEmpty {
                    Label(displayTitle, systemImage: icon)
                        .font(.system(size: compact ? 11 : 12, weight: isProminent ? .semibold : .medium))
                        .lineLimit(1)
                        .fixedSize(horizontal: !fillWidth, vertical: false)
                } else if let icon = icon, !icon.isEmpty {
                    Image(systemName: icon)
                        .font(.system(size: compact ? 10.5 : 12, weight: .semibold))
                } else {
                    Text(displayTitle)
                        .font(.system(size: compact ? 11 : 12, weight: isProminent ? .semibold : .medium))
                        .lineLimit(1)
                        .fixedSize(horizontal: !fillWidth, vertical: false)
                }
            }
            .studioOptionalForeground(fgColor)
            .frame(maxWidth: fillWidth ? .infinity : nil)
        }
        .fixedSize(horizontal: !fillWidth, vertical: false)
        .studioGlassButton(
            tint: isProminent ? tint : (isDestructive ? .red : nil),
            isProminent: isProminent,
            isDisabled: isDisabled,
            isCircle: isIconOnly,
            controlSize: compact ? .regular : .large,
            fillWidth: fillWidth
        )
        .studioOptionalAccessibilityLabel(isIconOnly ? L10n.t(help ?? title) : nil)
        
        if let helpText = help, !helpText.isEmpty {
            btn.help(L10n.t(helpText))
        } else {
            btn
        }
    }
}

/// 紧凑内联胶囊按钮（`.controlSize(.regular)` 24pt 标准原生尺寸，专用于密集列表行与卡片副操作）
public struct StudioCompactPillButton: View {
    @Environment(\.appLanguage) private var appLanguage
    public let title: String
    public var icon: String? = nil
    public var dotColor: Color? = nil
    public var tint: Color? = nil
    public var isProminent: Bool = false
    public var isSelected: Bool = false
    public var isDisabled: Bool = false
    public var help: String? = nil
    public let action: () -> Void

    public init(
        title: String,
        icon: String? = nil,
        dotColor: Color? = nil,
        tint: Color? = nil,
        isProminent: Bool = false,
        isSelected: Bool = false,
        isDisabled: Bool = false,
        help: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.dotColor = dotColor
        self.tint = tint
        self.isProminent = isProminent
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.help = help
        self.action = action
    }

    public var body: some View {
        let _ = appLanguage
        let displayTitle = L10n.t(title)
        let isIconOnly = displayTitle.isEmpty && (icon?.isEmpty == false) && dotColor == nil
        let isActiveHighlight = (isProminent || isSelected) && !isDisabled
        let isDestructive = (tint == .red)
        let fgColor: Color? = isDisabled
            ? .secondary.opacity(0.60)
            : (isActiveHighlight ? nil : (isDestructive ? .red : .primary))
        let btn = Button(role: isDestructive ? .destructive : nil, action: action) {
            HStack(spacing: isIconOnly ? 0 : 4) {
                if let dot = dotColor {
                    Circle()
                        .fill(isActiveHighlight ? Color.white : dot)
                        .frame(width: 6, height: 6)
                }
                if let icon = icon, !icon.isEmpty {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                if !displayTitle.isEmpty {
                    Text(displayTitle)
                        .font(.system(size: 11, weight: isActiveHighlight ? .semibold : .medium))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .studioOptionalForeground(fgColor)
        }
        .fixedSize(horizontal: true, vertical: false)
        .studioGlassButton(
            tint: isActiveHighlight ? tint : (isDestructive ? .red : nil),
            isProminent: isProminent,
            isSelected: isSelected,
            isDisabled: isDisabled,
            isCircle: isIconOnly,
            controlSize: .regular
        )
        .studioOptionalAccessibilityLabel(isIconOnly ? L10n.t(help ?? title) : nil)

        if let helpText = help, !helpText.isEmpty {
            btn.help(L10n.t(helpText))
        } else {
            btn
        }
    }
}

/// 统一胶囊下拉菜单按钮（经 `.studioGlassMenu` 使用 `.menuStyle(.button)` + `.glassEffect` 渲染原生 Liquid Glass）
public struct StudioMenuPillButton<MenuContent: View>: View {
    @Environment(\.studioAppearance) private var appearance
    public let title: String
    public var icon: String? = nil
    public var tint: Color? = nil
    public var compact: Bool = false
    public var isDisabled: Bool = false
    public var help: String? = nil
    public let menuContent: MenuContent

    public init(
        title: String,
        icon: String? = nil,
        tint: Color? = nil,
        compact: Bool = false,
        isDisabled: Bool = false,
        help: String? = nil,
        @ViewBuilder content: () -> MenuContent
    ) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.compact = compact
        self.isDisabled = isDisabled
        self.help = help
        self.menuContent = content()
    }

    public var body: some View {
        let _ = appearance.appLanguage
        let displayTitle = L10n.t(title)
        let isDestructive = (tint == .red)
        let menu = Menu {
            menuContent
        } label: {
            HStack(spacing: compact ? 4 : 5) {
                if let icon = icon, !icon.isEmpty {
                    Image(systemName: icon)
                        .font(.system(size: compact ? 10.5 : 11.5, weight: .semibold))
                }
                if !displayTitle.isEmpty {
                    Text(displayTitle)
                        .font(.system(size: compact ? 11 : 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 220, alignment: .leading)
                }
            }
            .foregroundStyle(isDisabled ? Color.secondary.opacity(0.60) : (isDestructive ? Color.red : Color.primary))
        }
        .studioGlassMenu(
            tint: isDestructive ? .red : nil,
            isDisabled: isDisabled,
            isCircle: displayTitle.isEmpty,
            controlSize: compact ? .regular : .large,
            hideIndicator: displayTitle.isEmpty
        )

        if let helpText = help, !helpText.isEmpty {
            menu.help(L10n.t(helpText))
        } else {
            menu
        }
    }
}

public struct StudioMenuPickerOption<Value: Hashable>: Identifiable {
    public let id: Value
    public let value: Value
    public let title: String

    public init(value: Value, title: String) {
        self.id = value
        self.value = value
        self.title = title
    }
}

/// 原生弹出式下拉选择器（直接复用 SwiftUI 官方 `Picker` + `.pickerStyle(.menu)`）
public struct StudioMenuPicker<Value: Hashable>: View {
    @Environment(\.appLanguage) private var appLanguage
    @Binding public var selection: Value
    public let options: [StudioMenuPickerOption<Value>]
    public var prefix: String? = nil
    public var icon: String? = nil
    public var tint: Color? = nil
    public var compact: Bool = false
    public var help: String? = nil

    public init(
        selection: Binding<Value>,
        options: [StudioMenuPickerOption<Value>],
        prefix: String? = nil,
        icon: String? = nil,
        tint: Color? = nil,
        compact: Bool = false,
        help: String? = nil
    ) {
        self._selection = selection
        self.options = options
        self.prefix = prefix
        self.icon = icon
        self.tint = tint
        self.compact = compact
        self.help = help
    }

    public var body: some View {
        let _ = appLanguage
        let activeTitle = L10n.t(options.first(where: { $0.value == selection })?.title ?? "")
        let label = (prefix != nil && !prefix!.isEmpty) ? "\(L10n.t(prefix!)): \(activeTitle)" : activeTitle
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            StudioMenuPillButton(
                title: label,
                icon: icon,
                tint: nil,
                compact: compact,
                help: help
            ) {
                ForEach(options) { opt in
                    Button {
                        selection = opt.value
                    } label: {
                        if selection == opt.value {
                            Label(L10n.t(opt.title), systemImage: "checkmark")
                        } else {
                            Text(L10n.t(opt.title))
                        }
                    }
                }
            }
        } else {
            legacyPickerBody
        }
        #else
        legacyPickerBody
        #endif
    }

    @ViewBuilder
    private var legacyPickerBody: some View {
        let pickerView = Picker("", selection: $selection) {
            ForEach(options) { opt in
                Text(L10n.t(opt.title))
                    .font(.system(size: compact ? 11 : 12, weight: .medium))
                    .tag(opt.value)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .tint(.primary)
        .controlSize(compact ? .small : .regular)
        .fixedSize(horizontal: true, vertical: false)

        if let helpText = help, !helpText.isEmpty {
            pickerView.help(L10n.t(helpText))
        } else {
            pickerView
        }
    }
}

/// 统一卡片内部子容器 / 数据行样式（严格 Level 3 连续圆角 StudioRadius.inner = 10 + 静态高对比边框）
private struct StudioInnerBoxModifier: ViewModifier {
    @Environment(\.studioAppearance) private var appearance
    let tint: Color?
    let isHighlighted: Bool
    let paddingH: CGFloat
    let paddingV: CGFloat

    func body(content: Content) -> some View {
        let isLight = appearance.isLightAppearance
        let resolvedTint = tint ?? appearance.accentColor
        let bg: Color = {
            if isHighlighted {
                return resolvedTint.opacity(isLight ? 0.10 : 0.18)
            } else if let t = tint {
                return t.opacity(isLight ? 0.06 : 0.12)
            } else {
                return StudioPalette.controlSubtleBg(isLight: isLight)
            }
        }()
        let border: Color = {
            if isHighlighted {
                return resolvedTint.opacity(0.42)
            } else if let t = tint {
                return t.opacity(0.24)
            } else {
                return StudioPalette.cardBorder(isLight: isLight)
            }
        }()
        content
            .padding(.horizontal, paddingH)
            .padding(.vertical, paddingV)
            .background(
                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
    }
}

public extension View {
    func studioInnerBox(
        tint: Color? = nil,
        isHighlighted: Bool = false,
        paddingH: CGFloat = 10,
        paddingV: CGFloat = 7
    ) -> some View {
        modifier(
            StudioInnerBoxModifier(
                tint: tint,
                isHighlighted: isHighlighted,
                paddingH: paddingH,
                paddingV: paddingV
            )
        )
    }
}

// MARK: - 1. 顶部 Finder 自适应溢出工具栏与系统设置风格模糊吸顶容器

public struct StudioToolbarMenuItem: Identifiable {
    public let id: String
    public let title: String
    public let icon: String?
    public let isDisabled: Bool
    public let action: () -> Void
    
    public init(
        id: String? = nil,
        title: String,
        icon: String? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.id = id ?? title
        self.title = title
        self.icon = icon
        self.isDisabled = isDisabled
        self.action = action
    }
}

public struct StudioToolbarPickerOption: Identifiable {
    public let id: String
    public let title: String
    public let tint: Color
    public let isSelected: Bool
    public let action: () -> Void
    
    public init(
        id: String? = nil,
        title: String,
        tint: Color = .blue,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.id = id ?? title
        self.title = title
        self.tint = tint
        self.isSelected = isSelected
        self.action = action
    }
}

public struct StudioToolbarItem: Identifiable {
    public enum Payload {
        case action(
            groupKey: String?,
            title: String,
            icon: String,
            tint: Color?,
            isProminent: Bool,
            isDisabled: Bool,
            help: String?,
            menuItems: [StudioToolbarMenuItem]?,
            action: () -> Void
        )
        case plasmidToggle(isOn: Binding<Bool>, isAvailable: Bool)
        case plasmidFile(
            roleTitle: String,
            tint: Color,
            info: SnapGeneFileInfo?,
            onLoadURL: (URL) -> Void,
            onPreview: () -> Void
        )
        case picker(label: String, options: [StudioToolbarPickerOption])
    }
    
    public let id: String
    public let payload: Payload
    
    public init(id: String, payload: Payload) {
        self.id = id
        self.payload = payload
    }
    
    public static func action(
        id: String? = nil,
        groupKey: String? = "main",
        title: String,
        icon: String,
        tint: Color? = nil,
        isProminent: Bool = false,
        isDisabled: Bool = false,
        help: String? = nil,
        menuItems: [StudioToolbarMenuItem]? = nil,
        action: @escaping () -> Void = {}
    ) -> StudioToolbarItem {
        let resolvedID = id ?? (title.isEmpty ? "icon_\(icon)" : "\(title)_\(icon)")
        return StudioToolbarItem(
            id: resolvedID,
            payload: .action(
                groupKey: isProminent ? nil : groupKey,
                title: title,
                icon: icon,
                tint: tint,
                isProminent: isProminent,
                isDisabled: isDisabled,
                help: help,
                menuItems: menuItems,
                action: action
            )
        )
    }
    
    public static func plasmidToggle(
        id: String = "plasmid_toggle",
        isOn: Binding<Bool>,
        isAvailable: Bool
    ) -> StudioToolbarItem {
        StudioToolbarItem(id: id, payload: .plasmidToggle(isOn: isOn, isAvailable: isAvailable))
    }
    
    public static func plasmidFile(
        id: String? = nil,
        roleTitle: String,
        tint: Color = .blue,
        info: SnapGeneFileInfo?,
        onLoadURL: @escaping (URL) -> Void,
        onPreview: @escaping () -> Void
    ) -> StudioToolbarItem {
        StudioToolbarItem(
            id: id ?? "plasmid_file_\(roleTitle)",
            payload: .plasmidFile(
                roleTitle: roleTitle,
                tint: tint,
                info: info,
                onLoadURL: onLoadURL,
                onPreview: onPreview
            )
        )
    }
    
    public static func picker(
        id: String,
        label: String,
        options: [StudioToolbarPickerOption]
    ) -> StudioToolbarItem {
        StudioToolbarItem(id: id, payload: .picker(label: label, options: options))
    }
    
    var isTextAction: Bool {
        if case let .action(_, title, _, _, _, _, _, _, _) = payload {
            return !title.isEmpty
        }
        return false
    }
    
    var isIconOnlyAction: Bool {
        if case let .action(_, title, _, _, _, _, _, _, _) = payload {
            return title.isEmpty
        }
        return false
    }
    
    var actionGroupKey: String? {
        if case let .action(groupKey, _, _, _, isProminent, _, _, _, _) = payload, !isProminent {
            return groupKey
        }
        return nil
    }
    
    var fallbackWidth: CGFloat {
        switch payload {
        case let .action(_, title, _, _, _, _, _, _, _):
            return title.isEmpty ? 30 : 76
        case .plasmidToggle:
            return 64
        case let .plasmidFile(roleTitle, _, info, _, _):
            return info != nil ? 160 : max(82, CGFloat(roleTitle.count * 14 + 46))
        case let .picker(_, options):
            let sum = options.reduce(CGFloat(0)) { $0 + max(44, CGFloat($1.title.count * 12 + 22)) }
            return max(92, sum + 6)
        }
    }
}

/// Finder 风格统一尺寸 + 窗口缩窄自动折叠至 `»` 菜单的顶部工具栏
public struct StudioOverflowToolbar: View {
    @Environment(\.studioAppearance) private var appearance
    @Environment(\.studioDetailWidth) private var detailWidth
    @Environment(\.studioIsSidebarVisible) private var isSidebarVisible
    @ObservedObject private var poolManager = PlasmidPoolManager.shared
    public let items: [StudioToolbarItem]
    
    @State private var measuredWidths: [String: CGFloat] = [:]
    
    private var availableWidth: CGFloat {
        max(140, detailWidth - (isSidebarVisible ? 240 : 320))
    }
    
    public init(items: [StudioToolbarItem]) {
        self.items = items
    }
    
    private var isLight: Bool {
        appearance.isLightAppearance
    }
    
    private func joinsGroup(_ prev: StudioToolbarItem, _ curr: StudioToolbarItem) -> Bool {
        // Apple HIG (Toolbars): 仅合并连续的纯图标非破坏性操作；带文字标签的按钮与破坏性按钮保持独立控件
        guard prev.isIconOnlyAction, curr.isIconOnlyAction else { return false }
        if case let .action(_, _, _, t1, _, _, _, _, _) = prev.payload, t1 == .red { return false }
        if case let .action(_, _, _, t2, _, _, _, _, _) = curr.payload, t2 == .red { return false }
        guard let k1 = prev.actionGroupKey, let k2 = curr.actionGroupKey else { return false }
        return k1 == k2
    }

    private func widthOf(_ item: StudioToolbarItem) -> CGFloat {
        if let measured = measuredWidths[item.id] {
            return measured
        }
        return item.isIconOnlyAction ? 28 : item.fallbackWidth
    }
    
    /// 过滤当前不可用的条件性工具项（如尚未生成/载入质粒图谱时自动隐藏「图谱」切换按钮）
    private var activeItems: [StudioToolbarItem] {
        items.filter { item in
            if case let .plasmidToggle(_, isAvailable) = item.payload {
                return isAvailable
            }
            return true
        }
    }

    private func totalWidth(for count: Int, in list: [StudioToolbarItem]) -> CGFloat {
        guard count > 0 else { return 0 }
        var total: CGFloat = 0
        for idx in 0..<count {
            let item = list[idx]
            total += widthOf(item)
            if idx > 0 {
                total += joinsGroup(list[idx - 1], item) ? 1.0 : 8.0
            }
        }
        return total
    }
    
    private func visibleCount(for list: [StudioToolbarItem]) -> Int {
        guard !list.isEmpty, availableWidth > 1 else { return 0 }
        if totalWidth(for: list.count, in: list) <= availableWidth + 0.5 {
            return list.count
        }
        for count in stride(from: list.count - 1, through: 1, by: -1) {
            if totalWidth(for: count, in: list) + 38.0 <= availableWidth + 0.5 {
                return count
            }
        }
        return 0
    }
    
    private func buildRuns(for slice: ArraySlice<StudioToolbarItem>) -> [[StudioToolbarItem]] {
        var runs: [[StudioToolbarItem]] = []
        for item in slice {
            if var lastRun = runs.last, let prev = lastRun.last, joinsGroup(prev, item) {
                lastRun.append(item)
                runs[runs.count - 1] = lastRun
            } else {
                runs.append([item])
            }
        }
        return runs
    }
    
    public var body: some View {
        let list = activeItems
        let visCount = visibleCount(for: list)
        let visibleSlice = list.prefix(visCount)
        let overflowSlice = list.dropFirst(visCount)
        let runs = buildRuns(for: visibleSlice)
        
        StudioGlassContainerCompat(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(Array(runs.enumerated()), id: \.offset) { _, run in
                    renderRun(run)
                }
                
                if !overflowSlice.isEmpty {
                    overflowMenu(items: Array(overflowSlice))
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .background {
            measurementOverlay(for: list)
        }
        .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        .onChange(of: appearance.appLanguage) { _, _ in
            measuredWidths.removeAll()
        }
    }
    
    @ViewBuilder
    private func measurementOverlay(for list: [StudioToolbarItem]) -> some View {
        HStack(spacing: 4) {
            ForEach(list) { item in
                intrinsicItemView(item)
                    .id("\(item.id)_\(appearance.appLanguage.rawValue)")
                    .fixedSize(horizontal: true, vertical: false)
                    .studioOnGeometryChangeCompat(for: CGFloat.self) { proxy in
                        ceil(proxy.size.width)
                    } action: { w in
                        guard w > 1 else { return }
                        if abs((measuredWidths[item.id] ?? 0) - w) > 0.5 {
                            measuredWidths[item.id] = w
                        }
                    }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    
    @ViewBuilder
    private func intrinsicItemView(_ item: StudioToolbarItem) -> some View {
        switch item.payload {
        case let .action(_, title, icon, tint, isProminent, _, _, menuItems, _):
            let isIconOnly = title.isEmpty
            let hasMenu = (menuItems?.isEmpty == false)
            if hasMenu {
                Menu {
                    EmptyView()
                } label: {
                    actionLabel(title: title, icon: icon, hasMenu: false, fgColor: tint ?? .primary)
                }
                .studioGlassMenu(
                    tint: tint,
                    isDisabled: false,
                    isCircle: isIconOnly,
                    controlSize: .large,
                    hideIndicator: isIconOnly
                )
            } else {
                Button(action: {}) {
                    actionLabel(title: title, icon: icon, hasMenu: false, fgColor: isProminent ? nil : (tint ?? .primary))
                }
                .studioGlassButton(
                    tint: tint,
                    isProminent: isProminent,
                    isDisabled: false,
                    isCircle: isIconOnly,
                    controlSize: .large
                )
            }
        case let .plasmidToggle(isOn, isAvailable):
            PlasmidPreviewToggle(isOn: isOn, isAvailable: isAvailable)
        case let .plasmidFile(roleTitle, tint, info, onLoadURL, onPreview):
            PlasmidFileToolbarGroup(
                roleTitle: roleTitle,
                tint: tint,
                info: info,
                onLoadURL: onLoadURL,
                onPreview: onPreview
            )
        case let .picker(_, options):
            toolbarPickerView(options: options)
        }
    }
    
    @ViewBuilder
    private func renderRun(_ run: [StudioToolbarItem]) -> some View {
        if run.count == 1, let item = run.first {
            renderSingleItem(item)
        } else {
            HStack(spacing: 0) {
                ForEach(Array(run.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle()
                            .fill(StudioPalette.hairline(isLight: isLight))
                            .frame(width: 1, height: 14)
                    }
                    renderGroupedActionItem(item)
                }
            }
            .studioJoinedGlassCapsule()
        }
    }
    
    @ViewBuilder
    private func renderSingleItem(_ item: StudioToolbarItem) -> some View {
        switch item.payload {
        case let .action(_, title, icon, tint, isProminent, isDisabled, help, menuItems, action):
            let isIconOnly = title.isEmpty
            let isDestructive = (tint == .red)
            let fgColor: Color? = isDisabled
                ? .secondary.opacity(0.60)
                : (isProminent ? nil : (isDestructive ? .red : .primary))
            let hasMenu = (menuItems?.isEmpty == false)
            
            if let menuItems, !menuItems.isEmpty {
                Menu {
                    ForEach(menuItems) { sub in
                        Button(action: sub.action) {
                            if let subIcon = sub.icon {
                                Label(L10n.t(sub.title), systemImage: subIcon)
                            } else {
                                Text(L10n.t(sub.title))
                            }
                        }
                        .disabled(sub.isDisabled)
                    }
                } label: {
                    actionLabel(title: title, icon: icon, hasMenu: false, fgColor: fgColor)
                }
                .studioGlassMenu(
                    tint: isDestructive ? .red : nil,
                    isDisabled: isDisabled,
                    isCircle: isIconOnly,
                    controlSize: .large,
                    hideIndicator: isIconOnly
                )
                .studioOptionalAccessibilityLabel(isIconOnly ? L10n.t(help ?? "操作") : nil)
                .help(L10n.t(help ?? title))
            } else {
                Button(role: isDestructive ? .destructive : nil, action: action) {
                    actionLabel(title: title, icon: icon, hasMenu: hasMenu, fgColor: fgColor)
                }
                .studioGlassButton(
                    tint: isProminent ? tint : (isDestructive ? .red : nil),
                    isProminent: isProminent,
                    isDisabled: isDisabled,
                    isCircle: isIconOnly,
                    controlSize: .large
                )
                .studioOptionalAccessibilityLabel(isIconOnly ? L10n.t(help ?? "操作") : nil)
                .help(L10n.t(help ?? title))
            }
            
        case let .plasmidToggle(isOn, isAvailable):
            PlasmidPreviewToggle(isOn: isOn, isAvailable: isAvailable)
            
        case let .plasmidFile(roleTitle, tint, info, onLoadURL, onPreview):
            PlasmidFileToolbarGroup(
                roleTitle: roleTitle,
                tint: tint,
                info: info,
                onLoadURL: onLoadURL,
                onPreview: onPreview
            )
            
        case let .picker(_, options):
            toolbarPickerView(options: options)
        }
    }
    
    @ViewBuilder
    private func renderGroupedActionItem(_ item: StudioToolbarItem) -> some View {
        if case let .action(_, title, icon, tint, _, isDisabled, help, menuItems, action) = item.payload {
            let isDestructive = (tint == .red)
            let fgColor: Color = isDisabled
                ? .secondary.opacity(0.60)
                : (isDestructive ? .red : .primary)
            let hasMenu = (menuItems?.isEmpty == false)
            let padH: CGFloat = title.isEmpty ? 10 : 11
            
            if let menuItems, !menuItems.isEmpty {
                Menu {
                    ForEach(menuItems) { sub in
                        Button(action: sub.action) {
                            if let subIcon = sub.icon {
                                Label(L10n.t(sub.title), systemImage: subIcon)
                            } else {
                                Text(L10n.t(sub.title))
                            }
                        }
                        .disabled(sub.isDisabled)
                    }
                } label: {
                    actionLabel(title: title, icon: icon, hasMenu: hasMenu, fgColor: fgColor)
                        .padding(.horizontal, padH)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(isDisabled)
                .studioOptionalAccessibilityLabel(title.isEmpty ? L10n.t(help ?? "操作") : nil)
                .help(L10n.t(help ?? title))
            } else {
                Button(role: isDestructive ? .destructive : nil, action: action) {
                    actionLabel(title: title, icon: icon, hasMenu: false, fgColor: fgColor)
                        .padding(.horizontal, padH)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StudioJoinedSegmentButtonStyle(isLight: isLight, isDisabled: isDisabled))
                .disabled(isDisabled)
                .studioOptionalAccessibilityLabel(title.isEmpty ? L10n.t(help ?? "操作") : nil)
                .help(L10n.t(help ?? title))
            }
        }
    }
    
    @ViewBuilder
    private func actionLabel(
        title: String,
        icon: String,
        hasMenu: Bool,
        fgColor: Color?
    ) -> some View {
        let displayTitle = L10n.t(title)
        HStack(spacing: displayTitle.isEmpty ? 0 : 4.5) {
            if !icon.isEmpty {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            if !displayTitle.isEmpty {
                Text(displayTitle)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            if hasMenu {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .opacity(0.7)
            }
        }
        .studioOptionalForeground(fgColor)
    }
    
    @ViewBuilder
    private func toolbarPickerView(options: [StudioToolbarPickerOption]) -> some View {
        let selectedID = options.first(where: \.isSelected)?.id ?? options.first?.id ?? ""
        StudioGlassSegmentedBar(
            selection: Binding(
                get: { selectedID },
                set: { newID in
                    options.first(where: { $0.id == newID })?.action()
                }
            ),
            options: options.map { opt in
                StudioSegmentedOption(value: opt.id, title: opt.title, tint: opt.tint)
            },
            controlSize: .large
        )
    }
    
    @ViewBuilder
    private func overflowMenu(items hiddenItems: [StudioToolbarItem]) -> some View {
        Menu {
            ForEach(hiddenItems) { item in
                overflowMenuItemView(item)
            }
        } label: {
            Image(systemName: "chevron.right.2")
                .font(.system(size: 11.5, weight: .semibold))
        }
        .studioGlassMenu(
            isCircle: true,
            controlSize: .large,
            hideIndicator: true
        )
        .accessibilityLabel(L10n.t("展开其余工具按钮"))
        .help(L10n.t("展开其余工具按钮"))
    }
    
    @ViewBuilder
    private func overflowMenuItemView(_ item: StudioToolbarItem) -> some View {
        switch item.payload {
        case let .action(_, title, icon, _, _, isDisabled, help, menuItems, action):
            let displayTitle = L10n.t(title.isEmpty ? (help ?? "操作") : title)
            if let menuItems, !menuItems.isEmpty {
                Menu {
                    ForEach(menuItems) { sub in
                        Button(action: sub.action) {
                            if let subIcon = sub.icon {
                                Label(L10n.t(sub.title), systemImage: subIcon)
                            } else {
                                Text(L10n.t(sub.title))
                            }
                        }
                        .disabled(sub.isDisabled)
                    }
                } label: {
                    Label(displayTitle, systemImage: icon)
                }
                .disabled(isDisabled)
            } else {
                Button(action: action) {
                    Label(displayTitle, systemImage: icon)
                }
                .disabled(isDisabled)
            }
            
        case let .plasmidToggle(isOn, _):
            Button {
                isOn.wrappedValue.toggle()
            } label: {
                Label(
                    isOn.wrappedValue ? L10n.t("隐藏质粒图谱") : L10n.t("显示质粒图谱"),
                    systemImage: isOn.wrappedValue ? "circle.circle.fill" : "circle.circle"
                )
            }
            
        case let .plasmidFile(roleTitle, _, info, onLoadURL, onPreview):
            let locRole = L10n.t(roleTitle)
            Menu {
                Button {
                    FinderFileDropHelper.presentOpenPanel { url in
                        AppState.shared.showPlasmidPreview = true
                        onLoadURL(url)
                        Task {
                            await PlasmidPoolManager.shared.importFilesOrFolders(urls: [url], silent: true)
                        }
                    }
                } label: {
                    Label(
                        info != nil
                            ? L10n.tr("更换\(locRole) (\(info!.fileName))", "Replace \(locRole) (\(info!.fileName))")
                            : L10n.tr("从 Finder 选择\(locRole)...", "Select \(locRole) in Finder..."),
                        systemImage: "folder.badge.plus"
                    )
                }
                
                if !poolManager.items.isEmpty {
                    Menu(L10n.tr("从质粒池选择\(locRole)", "Select \(locRole) from Plasmid Pool")) {
                        ForEach(poolManager.items) { poolItem in
                            Button("\(poolItem.name) (\(poolItem.dnaInfo.length) bp)") {
                                AppState.shared.showPlasmidPreview = true
                                let url = URL(fileURLWithPath: poolItem.dnaInfo.filePath)
                                onLoadURL(url)
                            }
                        }
                        Divider()
                        Button(L10n.t("打开质粒池...")) {
                            AppState.shared.selectedNav = .plasmidPool
                        }
                    }
                }
                
                if let loaded = info {
                    Divider()
                    Button(action: onPreview) {
                        Label(L10n.tr("预览\(locRole)质粒图谱", "Preview \(locRole) Plasmid Map"), systemImage: "eye.fill")
                    }
                    Button {
                        FinderFileDropHelper.revealInFinder(path: loaded.filePath)
                    } label: {
                        Label(L10n.t("在 Finder 中定位"), systemImage: "folder")
                    }
                }
            } label: {
                Label(
                    info != nil
                        ? "\(locRole): \(info!.fileName.replacingOccurrences(of: ".dna", with: ""))"
                        : L10n.tr("载入\(locRole) (.dna)", "Load \(locRole) (.dna)"),
                    systemImage: info != nil ? "checkmark.circle.fill" : "folder.badge.plus"
                )
            }
            
        case let .picker(label, options):
            let locLabel = L10n.t(label)
            let activeTitle = L10n.t(options.first(where: \.isSelected)?.title ?? label)
            Menu {
                ForEach(options) { opt in
                    Button(action: opt.action) {
                        if opt.isSelected {
                            Label(L10n.t(opt.title), systemImage: "checkmark")
                        } else {
                            Text(L10n.t(opt.title))
                        }
                    }
                }
            } label: {
                Label("\(locLabel): \(activeTitle)", systemImage: "line.3.horizontal.decrease.circle")
            }
        }
    }
}

/// 全局标准页面滚动容器：macOS 27 原生 `.safeAreaBar` + `.scrollEdgeEffectStyle(.soft)` 渐进式模糊吸顶顶栏（参考系统设置）
public struct StudioPageLayout<TrailingContent: View, BodyContent: View>: View {
    @Environment(\.studioAppearance) private var appearance
    public let title: String
    public let trailingContent: TrailingContent
    public let bodyContent: BodyContent
    
    public init(
        title: String,
        @ViewBuilder trailing: () -> TrailingContent,
        @ViewBuilder content: () -> BodyContent
    ) {
        self.title = title
        self.trailingContent = trailing()
        self.bodyContent = content()
    }
    
    public var body: some View {
        let isLight = appearance.isLightAppearance
        let baseBg = StudioPalette.workspaceBg(isLight: isLight)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                bodyContent
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 18)
        }
        .studioScrollEdgeEffectCompat(.soft, for: .top)
        .background(baseBg)
        .navigationTitle(L10n.t(title))
        .toolbar {
            if TrailingContent.self != EmptyView.self {
                studioToolbarItem
            }
        }
        .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
    }
    
    @ToolbarContentBuilder
    private var studioToolbarItem: some ToolbarContent {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .primaryAction) {
                trailingContent
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .primaryAction) {
                trailingContent
            }
        }
        #else
        ToolbarItem(placement: .primaryAction) {
            trailingContent
        }
        #endif
    }
}

extension StudioPageLayout where TrailingContent == EmptyView {
    public init(
        title: String,
        @ViewBuilder content: () -> BodyContent
    ) {
        self.init(title: title, trailing: { EmptyView() }, content: content)
    }
}

extension StudioPageLayout where TrailingContent == StudioOverflowToolbar {
    public init(
        title: String,
        toolbar: [StudioToolbarItem],
        @ViewBuilder content: () -> BodyContent
    ) {
        self.init(
            title: title,
            trailing: { StudioOverflowToolbar(items: toolbar) },
            content: content
        )
    }
}

public struct StudioPageHeader<TrailingContent: View>: View {
    @Environment(\.appLanguage) private var appLanguage
    public let title: String
    public let trailingContent: TrailingContent
    
    public init(
        title: String,
        @ViewBuilder trailing: () -> TrailingContent
    ) {
        self.title = title
        self.trailingContent = trailing()
    }
    
    public var body: some View {
        let _ = appLanguage
        HStack(alignment: .center, spacing: 12) {
            Text(L10n.t(title))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .layoutPriority(1)
            
            Spacer(minLength: 8)
            
            trailingContent
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
    }
}

extension StudioPageHeader where TrailingContent == EmptyView {
    public init(title: String) {
        self.init(title: title) {
            EmptyView()
        }
    }
}

// MARK: - 2. 现代卡片容器 (静态黑白高对比纯静卡片 + 清晰分区标题 + 1px 细分割线)
public struct StudioCard<HeaderTrailing: View, Content: View>: View {
    @Environment(\.studioAppearance) private var appearance
    public let title: String
    public let headerTrailing: HeaderTrailing
    public let content: Content
    
    public init(
        title: String,
        @ViewBuilder headerTrailing: () -> HeaderTrailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.headerTrailing = headerTrailing()
        self.content = content()
    }
    
    public var body: some View {
        let isLight = appearance.isLightAppearance
        let cardShape = RoundedRectangle(cornerRadius: StudioRadius.card, style: .continuous)
        VStack(alignment: .leading, spacing: 11) {
            if !title.isEmpty {
                let displayTitle = L10n.t(title)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(displayTitle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        
                        Spacer(minLength: 6)
                        
                        HStack(spacing: 8) {
                            headerTrailing
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 7) {
                        Text(displayTitle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        HStack(spacing: 8) {
                            headerTrailing
                        }
                    }
                }
                
                Divider()
                    .opacity(0.55)
            }
            
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            cardShape
                .fill(StudioPalette.cardBg(isLight: isLight))
                .shadow(color: isLight ? Color.black.opacity(0.035) : .clear, radius: 2, x: 0, y: 1)
        )
        .overlay(
            cardShape
                .stroke(StudioPalette.cardBorder(isLight: isLight), lineWidth: 1)
        )
    }
}

extension StudioCard where HeaderTrailing == EmptyView {
    public init(
        title: String,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            headerTrailing: { EmptyView() },
            content: content
        )
    }
}

// MARK: - 3. 分段胶囊选择器 (macOS 27 原生 Liquid Glass 分段滑块控制器)
public struct StudioSegmentedOption<T: Hashable>: Identifiable {
    public var id: T { value }
    public let value: T
    public let title: String
    public let tint: Color
    public let hasCustomTint: Bool
    
    public init(value: T, title: String, tint: Color? = nil) {
        self.value = value
        self.title = title
        self.tint = tint ?? .blue
        self.hasCustomTint = (tint != nil)
    }
}

/// 原生 Liquid Glass 胶囊分段控件（macOS 26+ 使用 `GlassEffectContainer` + 液态玻璃胶囊滑块，macOS 14/15 回退原生 `Picker(.segmented)`）
public struct StudioGlassSegmentedBar<T: Hashable>: View {
    @Environment(\.studioAppearance) private var appearance
    @Binding public var selection: T
    public let options: [StudioSegmentedOption<T>]
    public var controlSize: ControlSize = .large
    public var fillWidth: Bool = false

    @Namespace private var thumbNamespace
    @State private var hoveredID: T? = nil

    public init(
        selection: Binding<T>,
        options: [StudioSegmentedOption<T>],
        controlSize: ControlSize = .large,
        fillWidth: Bool = false
    ) {
        self._selection = selection
        self.options = options
        self.controlSize = controlSize
        self.fillWidth = fillWidth
    }

    private var innerHeight: CGFloat {
        switch controlSize {
        case .mini: return 18
        case .small: return 20
        case .regular: return 22
        default: return 24
        }
    }

    private var fontSize: CGFloat {
        switch controlSize {
        case .mini, .small: return 10.5
        case .regular: return 11
        default: return 12
        }
    }

    private var horizontalPadding: CGFloat {
        switch controlSize {
        case .mini, .small: return 9
        case .regular: return 10
        default: return 12
        }
    }

    public var body: some View {
        let _ = appearance.appLanguage
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            liquidGlassBody
        } else {
            legacyPickerBody
        }
        #else
        legacyPickerBody
        #endif
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    @ViewBuilder
    private var liquidGlassBody: some View {
        let isLight = appearance.isLightAppearance
        let activeIndex = options.firstIndex(where: { $0.value == selection })

        GlassEffectContainer(spacing: 2) {
            HStack(spacing: 2) {
                ForEach(Array(options.enumerated()), id: \.element.id) { idx, opt in
                    if idx > 0 {
                        let hideDivider = (activeIndex == idx || activeIndex == idx - 1)
                        Rectangle()
                            .fill(StudioPalette.hairline(isLight: isLight))
                            .frame(width: 1, height: max(10, innerHeight - 10))
                            .opacity(hideDivider ? 0 : 0.72)
                    }

                    let isSelected = (selection == opt.value)
                    let isHovered = (hoveredID == opt.value)
                    let activeAccent = opt.hasCustomTint ? opt.tint : appearance.accentColor

                    Button {
                        withAnimation(.snappy(duration: 0.22, extraBounce: 0.04)) {
                            selection = opt.value
                        }
                    } label: {
                        Text(L10n.t(opt.title))
                            .font(.system(size: fontSize, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .foregroundStyle(
                                isSelected
                                    ? Color.white
                                    : (isHovered ? Color.primary : Color.primary.opacity(0.86))
                            )
                            .padding(.horizontal, horizontalPadding)
                            .frame(height: innerHeight)
                            .frame(maxWidth: fillWidth ? .infinity : nil)
                            .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(Color.clear)
                                .glassEffect(
                                    StudioGlassSupport.buttonGlass(
                                        appearance: appearance,
                                        tint: activeAccent,
                                        prominent: true,
                                        selected: true,
                                        interactive: true
                                    ),
                                    in: Capsule(style: .continuous)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(
                                            StudioGlassSupport.specularRimColor(
                                                isLight: isLight,
                                                tint: activeAccent,
                                                prominent: true,
                                                selected: true,
                                                appearance: appearance
                                            ),
                                            lineWidth: 0.75
                                        )
                                        .allowsHitTesting(false)
                                )
                                .matchedGeometryEffect(id: "StudioGlassSegmentedThumb", in: thumbNamespace)
                        } else if isHovered {
                            Capsule(style: .continuous)
                                .fill(Color.primary.opacity(isLight ? 0.06 : 0.10))
                        }
                    }
                    .onHover { hovering in
                        if hovering {
                            hoveredID = opt.value
                        } else if hoveredID == opt.value {
                            hoveredID = nil
                        }
                    }
                }
            }
            .padding(2)
            .fixedSize(horizontal: !fillWidth, vertical: true)
            .studioJoinedGlassCapsule()
        }
    }
    #endif

    private var legacyPickerBody: some View {
        Picker("", selection: $selection) {
            ForEach(options) { opt in
                Text(L10n.t(opt.title))
                    .font(.system(size: fontSize, weight: .medium))
                    .tag(opt.value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(controlSize == .large ? .regular : controlSize)
        .fixedSize(horizontal: !fillWidth, vertical: true)
    }
}

public struct StudioSegmentedPicker<T: Hashable>: View {
    @Environment(\.appLanguage) private var appLanguage
    @Binding public var selection: T
    public let options: [StudioSegmentedOption<T>]
    
    public init(selection: Binding<T>, options: [StudioSegmentedOption<T>]) {
        self._selection = selection
        self.options = options
    }
    
    public var body: some View {
        let _ = appLanguage
        ViewThatFits(in: .horizontal) {
            StudioGlassSegmentedBar(
                selection: $selection,
                options: options,
                controlSize: .large
            )
            
            StudioFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(options) { opt in
                    let isSelected = (selection == opt.value)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            selection = opt.value
                        }
                    } label: {
                        Text(L10n.t(opt.title))
                    }
                    .studioGlassButton(
                        tint: opt.hasCustomTint ? opt.tint : nil,
                        isProminent: isSelected,
                        isSelected: isSelected,
                        controlSize: .regular
                    )
                }
            }
        }
    }
}

// MARK: - 4. 物种切换分段控制器 (macOS 27 Liquid Glass 分段条)
public struct SpeciesSwitchBar: View {
    @Environment(\.appLanguage) private var appLanguage
    @Binding public var species: TargetSpecies
    public var onChanged: (() -> Void)? = nil
    
    public init(species: Binding<TargetSpecies>, onChanged: (() -> Void)? = nil) {
        self._species = species
        self.onChanged = onChanged
    }
    
    public var body: some View {
        let _ = appLanguage
        StudioGlassSegmentedBar(
            selection: $species,
            options: TargetSpecies.allCases.map { spec in
                StudioSegmentedOption(
                    value: spec,
                    title: spec == .human ? L10n.tr("人源 (hg38)", "Human (hg38)") : L10n.tr("鼠源 (mm39)", "Mouse (mm39)")
                )
            },
            controlSize: .large
        )
        .onChange(of: species) { _, _ in
            onChanged?()
        }
    }
}

// MARK: - 5. 参数微徽章 (静态黑白高对比版)
public struct StudioMetricBadge: View {
    @Environment(\.studioAppearance) private var appearance
    public let label: String
    public let value: String
    public let color: Color
    
    public init(label: String, value: String, color: Color = .blue) {
        self.label = label
        self.value = value
        self.color = color
    }
    
    public var body: some View {
        let _ = appearance.appLanguage
        let isLight = appearance.isLightAppearance
        HStack(spacing: 4) {
            if !label.isEmpty {
                Text(L10n.t(label))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.secondary)
            }
            Text(L10n.t(value))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(color)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(isLight ? 0.11 : 0.18))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(color.opacity(0.28), lineWidth: 1)
        )
        .fixedSize(horizontal: true, vertical: false)
    }
}

// MARK: - 6. 序列编辑器 (13pt 等宽大字号 + 内嵌粘贴/导入连体胶囊按钮)
public struct SequenceEditorBox: View {
    @Environment(\.studioAppearance) private var appearance
    @Binding public var text: String
    public let placeholder: String
    public var minHeight: CGFloat = 84
    public var cleanAsDNA: Bool = true
    public var onDropDNAFile: ((URL) -> Void)? = nil
    
    @State private var isDropTargeted: Bool = false
    
    public init(
        text: Binding<String>,
        placeholder: String,
        minHeight: CGFloat = 84,
        cleanAsDNA: Bool = true,
        onDropDNAFile: ((URL) -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.minHeight = minHeight
        self.cleanAsDNA = cleanAsDNA
        self.onDropDNAFile = onDropDNAFile
    }
    
    public var body: some View {
        let isLight = appearance.isLightAppearance
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(.system(size: 13, weight: .regular))
                .monospacedDigit()
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: minHeight)
                .background(isLight ? Color.black.opacity(0.028) : Color.black.opacity(0.32))
                .clipShape(RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                        .stroke(
                            isDropTargeted ? Color.accentColor : StudioPalette.controlBorder(isLight: isLight),
                            style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1, dash: isDropTargeted ? [5, 3] : [])
                        )
                )
            
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                HStack(spacing: 8) {
                    Text(L10n.t(placeholder))
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary.opacity(0.60))
                        .lineLimit(1)
                        .allowsHitTesting(false)
                    
                    Spacer()
                    
                    StudioSegmentedPillGroup(items: [
                        StudioPillGroupItem(title: "粘贴", icon: "doc.on.clipboard") {
                            if let str = NSPasteboard.general.string(forType: .string) {
                                if cleanAsDNA {
                                    let cleaned = BioSequence.clean(str)
                                    if !cleaned.isEmpty {
                                        text = cleaned
                                    }
                                } else {
                                    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !trimmed.isEmpty {
                                        text = trimmed
                                    }
                                }
                            }
                        },
                        StudioPillGroupItem(title: "导入", icon: "folder") {
                            FinderFileDropHelper.presentOpenPanel { url in
                                if let customHandler = onDropDNAFile, url.pathExtension.lowercased() == "dna" {
                                    customHandler(url)
                                } else {
                                    Task { @MainActor in
                                        await FinderFileDropHelper.loadSequence(from: url) { extractedSeq, fileName in
                                            self.text = extractedSeq
                                            let bpCount = BioSequence.clean(extractedSeq).count
                                            AppState.shared.showToast(L10n.tr(
                                                "已导入 \(fileName) (\(bpCount) bp)",
                                                "Imported \(fileName) (\(bpCount) bp)"
                                            ))
                                        }
                                    }
                                }
                            }
                        }
                    ])
                }
                .padding(.leading, 13)
                .padding(.trailing, 10)
                .padding(.vertical, 8)
            }
            
            if isDropTargeted {
                HStack(spacing: 6) {
                    Image(systemName: "folder.fill.badge.plus")
                        .foregroundColor(.accentColor)
                    Text(L10n.t("松开导入序列或 .dna 质粒"))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(NSColor.windowBackgroundColor).opacity(0.95))
                .clipShape(Capsule(style: .continuous))
                .padding(8)
                .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            FinderFileDropHelper.extractFirstFileURL(from: providers) { url in
                if let customHandler = onDropDNAFile, url.pathExtension.lowercased() == "dna" {
                    customHandler(url)
                } else {
                    Task { @MainActor in
                        await FinderFileDropHelper.loadSequence(from: url) { extractedSeq, fileName in
                            self.text = extractedSeq
                            let bpCount = BioSequence.clean(extractedSeq).count
                            AppState.shared.showToast(L10n.tr(
                                "已导入 \(fileName) (\(bpCount) bp)",
                                "Imported \(fileName) (\(bpCount) bp)"
                            ))
                        }
                    }
                }
            }
        }
    }
}

/// 采用 macOS 默认系统字体的固定步距对齐字符网格（用于引物二级结构 ASCII 配对图与 Sanger 逐位点比对矩阵，保持列对齐而不使用 `design: .monospaced`）
public struct StudioAlignedCharGridView: View {
    public let text: String
    public var fontSize: CGFloat = 11
    public var foregroundColor: Color = .primary.opacity(0.92)
    public var padding: CGFloat = 7

    public init(
        text: String,
        fontSize: CGFloat = 11,
        foregroundColor: Color = .primary.opacity(0.92),
        padding: CGFloat = 7
    ) {
        self.text = text
        self.fontSize = fontSize
        self.foregroundColor = foregroundColor
        self.padding = padding
    }

    public var body: some View {
        let lines = text.components(separatedBy: "\n")
        let maxCols = max(1, lines.map(\.count).max() ?? 1)
        let cellW = ceil(fontSize * 0.65)
        let lineH = ceil(fontSize * 1.38)
        let totalW = CGFloat(maxCols) * cellW + padding * 2
        let totalH = CGFloat(max(1, lines.count)) * lineH + padding * 2

        Canvas { ctx, _ in
            for (rowIdx, line) in lines.enumerated() {
                let y = padding + (CGFloat(rowIdx) + 0.5) * lineH
                for (colIdx, ch) in line.enumerated() where ch != " " {
                    let x = padding + (CGFloat(colIdx) + 0.5) * cellW
                    let resolved = ctx.resolve(
                        Text(String(ch))
                            .font(.system(size: fontSize))
                            .foregroundStyle(foregroundColor)
                    )
                    ctx.draw(resolved, at: CGPoint(x: x, y: y), anchor: .center)
                }
            }
        }
        .frame(width: totalW, height: totalH)
    }
}

// MARK: - 7. 纯声明式流式自动换行布局 (StudioFlowLayout) 与精确双列响应式布局 (AdaptiveTwoColumnWorkspace)

/// 原生 SwiftUI `Layout` 协议实现的自适应流式自动换行容器：当窗口或父卡片变窄时自动将内部徽章/胶囊按钮折行，彻底消除横向溢出与截断
public struct StudioFlowLayout: Layout {
    public var horizontalSpacing: CGFloat
    public var verticalSpacing: CGFloat
    
    public init(horizontalSpacing: CGFloat = 6, verticalSpacing: CGFloat = 6) {
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }
    
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = computeLayout(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        return result.totalSize
    }
    
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = computeLayout(maxWidth: bounds.width > 0 ? bounds.width : (proposal.width ?? .infinity), subviews: subviews)
        for (index, subview) in subviews.enumerated() where index < result.frames.count {
            let frame = result.frames[index]
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }
    
    private struct FlowResult {
        var frames: [CGRect]
        var totalSize: CGSize
    }
    
    private func computeLayout(maxWidth: CGFloat, subviews: Subviews) -> FlowResult {
        guard !subviews.isEmpty else {
            return FlowResult(frames: [], totalSize: .zero)
        }
        let effectiveMaxW = maxWidth.isFinite && maxWidth > 20 ? maxWidth : 10000
        var frames: [CGRect] = []
        frames.reserveCapacity(subviews.count)
        
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0
        var rowStartIndex: Int = 0
        
        for subview in subviews {
            let idealSize = subview.sizeThatFits(.unspecified)
            let itemW = min(idealSize.width, effectiveMaxW)
            let itemSize = itemW < idealSize.width
                ? subview.sizeThatFits(ProposedViewSize(width: effectiveMaxW, height: nil))
                : idealSize
            
            if currentX > 0 && (currentX + itemSize.width > effectiveMaxW + 0.5) {
                for idx in rowStartIndex..<frames.count {
                    frames[idx].origin.y = currentY + (rowHeight - frames[idx].height) * 0.5
                }
                rowStartIndex = frames.count
                maxRowWidth = max(maxRowWidth, currentX - horizontalSpacing)
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            
            let rect = CGRect(x: currentX, y: currentY, width: min(itemSize.width, effectiveMaxW), height: itemSize.height)
            frames.append(rect)
            
            currentX += rect.width + horizontalSpacing
            rowHeight = max(rowHeight, rect.height)
        }
        
        for idx in rowStartIndex..<frames.count {
            frames[idx].origin.y = currentY + (rowHeight - frames[idx].height) * 0.5
        }
        
        maxRowWidth = max(maxRowWidth, max(0, currentX - horizontalSpacing))
        let finalWidth = maxWidth.isFinite ? min(maxRowWidth, maxWidth) : maxRowWidth
        let finalHeight = currentY + rowHeight
        return FlowResult(frames: frames, totalSize: CGSize(width: finalWidth, height: finalHeight))
    }
}

/// 原生 SwiftUI `Layout` 协议实现的精确双列/单列响应式工作台：向左右两栏直接施加精确列宽提案，彻底杜绝子视图 `.fixedSize()` 撑破外层卡片
public struct StudioResponsiveSplitLayout: Layout {
    public var breakpoint: CGFloat
    public var spacing: CGFloat
    public var leftRatio: CGFloat
    
    public init(breakpoint: CGFloat = 820, spacing: CGFloat = 14, leftRatio: CGFloat = 0.50) {
        self.breakpoint = breakpoint
        self.spacing = spacing
        self.leftRatio = leftRatio
    }
    
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let totalW = proposal.width ?? 960
        
        if subviews.count >= 2 && totalW >= breakpoint {
            let avail = max(200, totalW - spacing)
            let leftW = floor(avail * leftRatio)
            let rightW = avail - leftW
            let leftSize = subviews[0].sizeThatFits(ProposedViewSize(width: leftW, height: nil))
            var rightTotalH: CGFloat = 0
            for idx in 1..<subviews.count {
                if idx > 1 { rightTotalH += spacing }
                let sz = subviews[idx].sizeThatFits(ProposedViewSize(width: rightW, height: nil))
                rightTotalH += sz.height
            }
            return CGSize(width: totalW, height: max(leftSize.height, rightTotalH))
        } else {
            var totalH: CGFloat = 0
            for (idx, subview) in subviews.enumerated() {
                if idx > 0 { totalH += spacing }
                let sz = subview.sizeThatFits(ProposedViewSize(width: totalW, height: nil))
                totalH += sz.height
            }
            return CGSize(width: totalW, height: totalH)
        }
    }
    
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let totalW = bounds.width > 0 ? bounds.width : (proposal.width ?? 960)
        
        if subviews.count >= 2 && totalW >= breakpoint {
            let avail = max(200, totalW - spacing)
            let leftW = floor(avail * leftRatio)
            let rightW = avail - leftW
            let leftSize = subviews[0].sizeThatFits(ProposedViewSize(width: leftW, height: nil))
            
            subviews[0].place(
                at: CGPoint(x: bounds.minX, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: leftW, height: leftSize.height)
            )
            var curRightY = bounds.minY
            for idx in 1..<subviews.count {
                let sz = subviews[idx].sizeThatFits(ProposedViewSize(width: rightW, height: nil))
                subviews[idx].place(
                    at: CGPoint(x: bounds.minX + leftW + spacing, y: curRightY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: rightW, height: sz.height)
                )
                curRightY += sz.height + spacing
            }
        } else {
            var curY = bounds.minY
            for subview in subviews {
                let sz = subview.sizeThatFits(ProposedViewSize(width: totalW, height: nil))
                subview.place(
                    at: CGPoint(x: bounds.minX, y: curY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: totalW, height: sz.height)
                )
                curY += sz.height + spacing
            }
        }
    }
}

public struct AdaptiveTwoColumnWorkspace<Left: View, Right: View>: View {
    public let minDualColumnWidth: CGFloat
    public let hasRight: Bool
    public let left: Left
    public let right: Right
    @ObservedObject private var appState = AppState.shared
    
    public init(
        breakpoint: CGFloat = 780,
        hasRight: Bool = true,
        @ViewBuilder left: () -> Left,
        @ViewBuilder right: () -> Right
    ) {
        self.minDualColumnWidth = breakpoint
        self.hasRight = hasRight
        self.left = left()
        self.right = right()
    }
    
    public init(
        breakpoint: CGFloat = 780,
        @ViewBuilder left: () -> Left
    ) where Right == EmptyView {
        self.minDualColumnWidth = breakpoint
        self.hasRight = false
        self.left = left()
        self.right = EmptyView()
    }
    
    public var body: some View {
        Group {
            if hasRight {
                if appState.isPreviewExpanded {
                    right
                        .frame(maxWidth: .infinity)
                } else {
                    StudioResponsiveSplitLayout(breakpoint: minDualColumnWidth, spacing: 14, leftRatio: 0.50) {
                        VStack(alignment: .leading, spacing: 14) {
                            left
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            right
                        }
                    }
                }
            } else {
                left
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 8. 质粒预览开关 (直用 macOS 27 原生 `.buttonStyle(.glass / .glassProminent)` HDR)
public struct PlasmidPreviewToggle: View {
    @Environment(\.studioAppearance) private var appearance
    @Binding public var isOn: Bool
    public let isAvailable: Bool
    
    public init(isOn: Binding<Bool>, isAvailable: Bool = true) {
        self._isOn = isOn
        self.isAvailable = isAvailable
    }
    
    public var body: some View {
        let _ = appearance.appLanguage
        let active = (isOn && isAvailable)
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: active ? "circle.circle.fill" : "circle.circle")
                    .font(.system(size: 11.5, weight: .semibold))
                Text(L10n.t("图谱"))
                    .font(.system(size: 12, weight: active ? .semibold : .medium))
                    .fixedSize(horizontal: true, vertical: false)
            }
            .studioOptionalForeground(active ? nil : (isAvailable ? .primary : .secondary))
        }
        .studioGlassButton(
            tint: active ? .cyan : nil,
            isProminent: active,
            isSelected: active,
            isCircle: false,
            controlSize: .large
        )
        .opacity(isAvailable ? 1.0 : 0.78)
        .help(L10n.t("切换质粒图谱预览抽屉"))
    }
}

// MARK: - 9. 模块分区清除按钮 (圆形原生 Liquid Glass HDR)
public struct StudioSectionClearButton: View {
    @Environment(\.appLanguage) private var appLanguage
    public let title: String
    public let isDisabled: Bool
    public let action: () -> Void
    
    public init(
        title: String = "清除",
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isDisabled = isDisabled
        self.action = action
    }
    
    public init(
        label: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = label
        self.isDisabled = isDisabled
        self.action = action
    }
    
    private var isResetIcon: Bool {
        title.contains("重置") || title.localizedCaseInsensitiveContains("reset")
    }
    
    public var body: some View {
        let _ = appLanguage
        Button(role: isResetIcon ? nil : .destructive, action: action) {
            Image(systemName: isResetIcon ? "arrow.counterclockwise" : "trash")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isDisabled ? Color.secondary.opacity(0.60) : (isResetIcon ? Color.primary : Color.red))
        }
        .studioGlassButton(
            tint: isResetIcon ? nil : .red,
            isDisabled: isDisabled,
            isCircle: true,
            controlSize: .large
        )
        .accessibilityLabel(L10n.t(title))
        .help(L10n.t(title))
    }
}

// MARK: - 10. Finder 快捷交互组件 (原生 Liquid Glass 圆形/胶囊按钮)
public struct FinderRevealButton: View {
    @Environment(\.appLanguage) private var appLanguage
    public let filePath: String
    public var label: String = "Finder"
    
    public init(filePath: String, label: String = "Finder") {
        self.filePath = filePath
        self.label = label
    }
    
    public var body: some View {
        let _ = appLanguage
        let iconOnly = label.isEmpty || label == "Finder"
        Button {
            FinderFileDropHelper.revealInFinder(path: filePath)
        } label: {
            if iconOnly {
                Image(systemName: "folder")
                    .font(.system(size: 11.5, weight: .semibold))
            } else {
                Label(L10n.t(label), systemImage: "folder")
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .studioGlassButton(
            isCircle: iconOnly,
            controlSize: .large
        )
        .studioOptionalAccessibilityLabel(iconOnly ? L10n.t("在 Finder 中定位") : nil)
        .help(L10n.tr("在 Finder 中定位: \(filePath)", "Reveal in Finder: \(filePath)"))
    }
}

// MARK: - 10B. 高辨识度主操作按钮 (直用 macOS 27 原生 `.buttonStyle(.glassProminent)` HDR)
public struct StudioPrimaryActionButton: View {
    @Environment(\.appLanguage) private var appLanguage
    public let title: String
    public var icon: String = "sparkles"
    public var tint: Color = .blue
    public var isLoading: Bool = false
    public var isDisabled: Bool = false
    public var fillWidth: Bool = false
    public var minWidth: CGFloat? = 148
    public let action: () -> Void
    
    public init(
        title: String,
        icon: String = "sparkles",
        tint: Color = .blue,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        fillWidth: Bool = false,
        minWidth: CGFloat? = 148,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.fillWidth = fillWidth
        self.minWidth = minWidth
        self.action = action
    }
    
    public var body: some View {
        let _ = appLanguage
        let inactive = isDisabled || isLoading
        Button(action: action) {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else if !icon.isEmpty {
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .bold))
                }
                Text(L10n.t(title))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, fillWidth ? 0 : 6)
            .frame(minWidth: fillWidth ? nil : minWidth, maxWidth: fillWidth ? .infinity : nil)
        }
        .fixedSize(horizontal: !fillWidth, vertical: false)
        .studioGlassButton(
            tint: tint,
            isProminent: true,
            isDisabled: inactive,
            controlSize: .large,
            fillWidth: fillWidth
        )
    }
}

/// 全局工作台居左紧凑主操作栏（Plan A：主按钮内容自适应宽度 + 次级中性玻璃按钮并排，窄屏自动折行，禁止全宽长条横幅）
public struct StudioActionBar<Content: View>: View {
    @Environment(\.appLanguage) private var appLanguage
    public let statusText: String?
    public let content: Content
    
    public init(
        statusText: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.statusText = statusText
        self.content = content()
    }
    
    public var body: some View {
        let _ = appLanguage
        StudioFlowLayout(horizontalSpacing: 10, verticalSpacing: 8) {
            content
            if let statusText, !statusText.isEmpty {
                Text(L10n.t(statusText))
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
    }
}

/// 顶栏合并式质粒文件控件（统一 macOS 27 `GlassEffectContainer` + `.glassEffect` 连体胶囊 + HDR）
public struct PlasmidFileToolbarGroup: View {
    @Environment(\.studioAppearance) private var appearance
    @ObservedObject private var poolManager = PlasmidPoolManager.shared
    public let roleTitle: String
    public let tint: Color
    public let info: SnapGeneFileInfo?
    public let onLoadURL: (URL) -> Void
    public let onPreview: () -> Void
    
    @State private var isDropTargeted: Bool = false
    
    public init(
        roleTitle: String,
        tint: Color = .blue,
        info: SnapGeneFileInfo?,
        onLoadURL: @escaping (URL) -> Void,
        onPreview: @escaping () -> Void
    ) {
        self.roleTitle = roleTitle
        self.tint = tint
        self.info = info
        self.onLoadURL = onLoadURL
        self.onPreview = onPreview
    }
    
    @ViewBuilder
    private var openFileButton: some View {
        let locRole = L10n.t(roleTitle)
        Button(action: {
            FinderFileDropHelper.presentOpenPanel { url in
                AppState.shared.showPlasmidPreview = true
                onLoadURL(url)
                Task {
                    await PlasmidPoolManager.shared.importFilesOrFolders(urls: [url], silent: true)
                }
            }
        }) {
            HStack(spacing: 4) {
                Image(systemName: info != nil ? "checkmark.circle.fill" : "folder.badge.plus")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(info != nil ? StudioGlassSupport.hdrColor(tint, exposure: 0.25, appearance: appearance) : .primary)
                Text(info != nil ? info!.fileName.replacingOccurrences(of: ".dna", with: "") : locRole)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(StudioJoinedSegmentButtonStyle(isLight: appearance.isLightAppearance, isDisabled: false))
        .help(
            info != nil
                ? L10n.tr("更换\(locRole)文件 (当前: \(info!.fileName))", "Replace \(locRole) file (Current: \(info!.fileName))")
                : L10n.tr("从 Finder 选择或拖入\(locRole) .dna 文件", "Select or drop \(locRole) .dna file from Finder")
        )
    }
    
    @ViewBuilder
    private var poolMenu: some View {
        let locRole = L10n.t(roleTitle)
        Menu {
            Text(L10n.tr("从质粒池选择\(locRole)", "Select \(locRole) from Plasmid Pool"))
            Divider()
            ForEach(poolManager.items) { item in
                Button("\(item.name) (\(item.dnaInfo.length) bp)") {
                    AppState.shared.showPlasmidPreview = true
                    let url = URL(fileURLWithPath: item.dnaInfo.filePath)
                    onLoadURL(url)
                }
            }
            Divider()
            Button(L10n.t("打开质粒池...")) {
                AppState.shared.selectedNav = .plasmidPool
            }
        } label: {
            Image(systemName: "tray.full.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(L10n.tr("从质粒池选择\(locRole)", "Select \(locRole) from Plasmid Pool"))
    }
    
    public var body: some View {
        let _ = appearance.appLanguage
        let locRole = L10n.t(roleTitle)
        let isLight = appearance.isLightAppearance
        HStack(spacing: 0) {
            openFileButton

            if !poolManager.items.isEmpty {
                Rectangle()
                    .fill(StudioPalette.hairline(isLight: isLight))
                    .frame(width: 1, height: 14)
                poolMenu
            }

            if let loaded = info {
                Rectangle()
                    .fill(StudioPalette.hairline(isLight: isLight))
                    .frame(width: 1, height: 14)

                Button(action: onPreview) {
                    Image(systemName: "eye.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StudioJoinedSegmentButtonStyle(isLight: isLight, isDisabled: false))
                .help(L10n.tr("预览\(locRole)质粒图谱", "Preview \(locRole) Plasmid Map"))

                Rectangle()
                    .fill(StudioPalette.hairline(isLight: isLight))
                    .frame(width: 1, height: 14)

                Button(action: {
                    FinderFileDropHelper.revealInFinder(path: loaded.filePath)
                }) {
                    Image(systemName: "folder")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StudioJoinedSegmentButtonStyle(isLight: isLight, isDisabled: false))
                .help(L10n.tr("在 Finder 中定位: \(loaded.filePath)", "Reveal in Finder: \(loaded.filePath)"))
            }
        }
        .studioJoinedGlassCapsule(
            tint: isDropTargeted ? tint : nil,
            selected: isDropTargeted,
            strokeWidth: isDropTargeted ? 1.5 : 0.75
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            FinderFileDropHelper.extractFirstFileURL(from: providers) { url in
                AppState.shared.showPlasmidPreview = true
                onLoadURL(url)
                Task {
                    await PlasmidPoolManager.shared.importFilesOrFolders(urls: [url], silent: true)
                }
            }
        }
    }
}

/// 常用分子克隆接头与 Kozak 序列预设常量（单片段与多片段共享）
public enum StandardLinkerPreset {
    public static let ggggs15Bp = "GGTGGAGGCGGTTCA"
    public static let gs6Bp = "GGATCC"
    public static let kozak6Bp = "GCCACC"
}

/// macOS Finder 文件选择、拖放解析与定位工具
public enum FinderFileDropHelper {
    @MainActor
    public static func revealInFinder(path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let url = URL(fileURLWithPath: trimmed)
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            let parent = url.deletingLastPathComponent()
            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: parent.path)
        }
    }
    
    /// 统一的 SnapGene (.dna) 质粒文件选择器（合并各视图重复的 selectDNAFile 实现）
    @MainActor
    public static func selectDNAFile(
        message: String = "选择 SnapGene (.dna) 质粒文件",
        prompt: String = "打开质粒",
        completion: @escaping (URL) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "dna") ?? .data]
        panel.message = L10n.t(message)
        panel.prompt = L10n.t(prompt)
        panel.begin { response in
            if response == .OK, let url = panel.url {
                completion(url)
            }
        }
    }
    
    @MainActor
    public static func presentOpenPanel(
        allowSequenceTextFiles: Bool = true,
        onSelected: @escaping (URL) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.title = L10n.t("从 Finder 选择实验文件 (.dna / .ab1 / .tif / .pdb / .csv / .fasta)")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        var types: [UTType] = [.tiff, .png, .jpeg, .commaSeparatedText]
        if let dnaType = UTType(filenameExtension: "dna") {
            types.append(dnaType)
        }
        if allowSequenceTextFiles {
            for ext in ["ab1", "abi", "fa", "fasta", "gb", "gbk", "seq", "txt", "pdb", "cif", "ent", "csv", "tsv", "tif", "tiff"] {
                if let t = UTType(filenameExtension: ext) {
                    types.append(t)
                }
            }
            types.append(.plainText)
            types.append(.data)
        }
        panel.allowedContentTypes = types.isEmpty ? [.data] : types
        if panel.runModal() == .OK, let url = panel.url {
            onSelected(url)
        }
    }
    
    public static func extractFirstFileURL(
        from providers: [NSItemProvider],
        onExtracted: @escaping @MainActor (URL) -> Void
    ) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) || $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let finalURL = url else { return }
            Task { @MainActor in
                onExtracted(finalURL)
            }
        }
        return true
    }
    
    public static func extractAllFileURLs(
        from providers: [NSItemProvider],
        onExtracted: @escaping @MainActor ([URL]) -> Void
    ) -> Bool {
        let matching = providers.filter { $0.canLoadObject(ofClass: URL.self) || $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !matching.isEmpty else { return false }
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []
        for provider in matching {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                defer { group.leave() }
                if let u = url {
                    lock.lock()
                    urls.append(u)
                    lock.unlock()
                }
            }
        }
        group.notify(queue: .main) {
            Task { @MainActor in
                onExtracted(urls)
            }
        }
        return true
    }
    
    @MainActor
    public static func loadSequence(
        from url: URL,
        onLoaded: @escaping (String, String) -> Void
    ) async {
        let ext = url.pathExtension.lowercased()
        let fileName = url.lastPathComponent
        if ext == "dna" {
            if let info = try? await SnapGeneService.shared.parseDNAFile(at: url) {
                onLoaded(info.sequence, fileName)
                return
            }
        }
        if let rawText = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .ascii)) {
            let lines = rawText.components(separatedBy: .newlines)
            let seqLines = lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(">") }
            let cleaned = BioSequence.clean(seqLines.joined())
            if !cleaned.isEmpty {
                onLoaded(cleaned, fileName)
            }
        }
    }
    
    /// 通用文本文件保存面板（统一收口各实验台 CSV / TSV / SVG 导出逻辑，支持导出后回调 URL 以写出 .run.json 溯源伴随文件）
    @MainActor
    public static func saveTextToFile(
        content: String,
        defaultFileName: String,
        contentType: UTType = .commaSeparatedText,
        toastPrefix: String = "已导出文件",
        onSavedURL: ((URL) -> Void)? = nil
    ) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultFileName
        panel.allowedContentTypes = [contentType, .plainText]
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                onSavedURL?(url)
                AppState.shared.showToast("\(L10n.t(toastPrefix)): \(url.lastPathComponent)")
            } catch {
                AppState.shared.showToast(L10n.tr(
                    "导出失败: \(error.localizedDescription)",
                    "Export failed: \(error.localizedDescription)"
                ))
            }
        }
    }
    
    /// 借鉴 DockFlowLab 的单文件自包含离线中文 HTML 科学实验汇报单构建器（包含可复现参数、可信度与科学边界说明、数据表与 AnalysisRun 溯源签名）
    public static func buildOfflineHTMLReport(
        title: String,
        subtitle: String,
        credibilityBadge: String,
        warnings: [String],
        metrics: [(label: String, value: String)],
        tableHeaders: [String],
        tableRows: [[String]],
        extraPreBlockTitle: String? = nil,
        extraPreBlockContent: String? = nil,
        provenanceFooter: String? = nil
    ) -> String {
        let nowStr = ISO8601DateFormatter().string(from: Date())
        let rawVer = AnalysisRun.resolveAppVersion()
        let reportAppVersion = (rawVer == "dev") ? "20261216" : rawVer
        let metricsHTML = metrics.map { item in
            """
            <div class="metric-card">
              <div class="metric-label">\(item.label)</div>
              <div class="metric-val">\(item.value)</div>
            </div>
            """
        }.joined(separator: "\n")
        
        let warnHTML = warnings.map { w in
            "<li>\(w)</li>"
        }.joined(separator: "\n")
        
        let thHTML = tableHeaders.map { "<th>\($0)</th>" }.joined()
        let trHTML = tableRows.map { row in
            "<tr>" + row.map { "<td>\($0)</td>" }.joined() + "</tr>"
        }.joined(separator: "\n")
        
        let preSection: String = {
            guard let t = extraPreBlockTitle, let c = extraPreBlockContent, !c.isEmpty else { return "" }
            return """
            <h2>\(t)</h2>
            <pre class="code-box">\(c)</pre>
            """
        }()
        
        let provLine: String = {
            guard let pf = provenanceFooter, !pf.isEmpty else { return "" }
            return "<div class=\"prov-line\">\(pf)</div>"
        }()
        
        let htmlLang = L10n.isEnglish ? "en" : "zh-CN"
        let reportTitleSuffix = L10n.tr("Labworker 离线实验报告", "Labworker Offline Scientific Report")
        let generatedLabel = L10n.tr("生成时间", "Generated")
        let sec1Title = L10n.tr("1. 核心实验与构象指标汇总", "1. Key Experimental & Structural Metrics")
        let sec2Title = L10n.tr("2. 结构/数据体检与科学可信度说明（所有降级可见）", "2. Data Diagnostics & Scientific Credibility Notes")
        let sec3Title = L10n.tr("3. 定量与构象明细数据表", "3. Quantitative & Conformation Details")
        let footerText = L10n.tr("Generated locally by Labworker macOS Native Workbench · 数据100%留在本机", "Generated locally by Labworker macOS Native Workbench · 100% Local Processing")

        return """
        <!DOCTYPE html>
        <html lang="\(htmlLang)">
        <head>
          <meta charset="UTF-8">
          <title>\(title) — \(reportTitleSuffix)</title>
          <style>
            body { font-family: -apple-system, BlinkMacSystemFont, system-ui, sans-serif; margin: 32px auto; max-width: 980px; color: #1d1d1f; background: #f5f6f8; line-height: 1.55; padding: 0 20px; }
            .report-box { background: #ffffff; border-radius: 14px; padding: 28px 32px; box-shadow: 0 4px 18px rgba(0,0,0,0.06); }
            h1 { font-size: 22px; margin: 0 0 6px 0; color: #0f172a; }
            .sub { font-size: 13px; color: #64748b; margin-bottom: 18px; }
            .badge { display: inline-block; background: #e0f2fe; color: #0369a1; font-weight: 600; font-size: 12px; padding: 4px 10px; border-radius: 999px; margin-bottom: 16px; }
            h2 { font-size: 15px; margin: 22px 0 10px 0; color: #1e293b; border-bottom: 1px solid #e2e8f0; padding-bottom: 6px; }
            .metrics-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 10px; margin-bottom: 18px; }
            .metric-card { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 10px 12px; }
            .metric-label { font-size: 11px; color: #64748b; }
            .metric-val { font-size: 14px; font-weight: 700; color: #0f172a; font-variant-numeric: tabular-nums; margin-top: 2px; }
            .warn-box { background: #fffbeb; border: 1px solid #fde68a; border-radius: 8px; padding: 10px 16px; font-size: 12.5px; color: #92400e; }
            table { width: 100%; border-collapse: collapse; font-size: 12.5px; margin-top: 8px; }
            th, td { text-align: left; padding: 8px 10px; border-bottom: 1px solid #e2e8f0; font-variant-numeric: tabular-nums; }
            th { background: #f1f5f9; color: #334155; font-weight: 600; }
            .code-box { font-family: -apple-system, BlinkMacSystemFont, system-ui, sans-serif; background: #0f172a; color: #e2e8f0; padding: 14px; border-radius: 8px; font-size: 12px; overflow-x: auto; }
            .prov-line { margin-top: 18px; padding-top: 10px; border-top: 1px dashed #cbd5e1; font-size: 11.5px; color: #475569; }
            .footer { margin-top: 8px; font-size: 11.5px; color: #94a3b8; text-align: right; }
          </style>
        </head>
        <body>
          <div class="report-box">
            <h1>\(title)</h1>
            <div class="sub">\(subtitle) · \(generatedLabel): \(nowStr) · Labworker \(reportAppVersion) (Offline Scientific Report)</div>
            <div class="badge">\(credibilityBadge)</div>
            <h2>\(sec1Title)</h2>
            <div class="metrics-grid">
              \(metricsHTML)
            </div>
            <h2>\(sec2Title)</h2>
            <ul class="warn-box">
              \(warnHTML)
            </ul>
            <h2>\(sec3Title)</h2>
            <table>
              <thead><tr>\(thHTML)</tr></thead>
              <tbody>\(trHTML)</tbody>
            </table>
            \(preSection)
            \(provLine)
            <div class="footer">\(footerText)</div>
          </div>
        </body>
        </html>
        """
    }
    
    @MainActor
    public static func saveHTMLReport(
        htmlContent: String,
        defaultFileName: String,
        onSavedURL: ((URL) -> Void)? = nil
    ) {
        saveTextToFile(
            content: htmlContent,
            defaultFileName: defaultFileName,
            contentType: .html,
            toastPrefix: "已导出离线 HTML 报告",
            onSavedURL: onSavedURL
        )
    }
}

/// 统一 Apple HIG 风格空状态占位视图（对齐 `ContentUnavailableView` 层级：居中 SF Symbol + 标题 + 说明 + 操作区，100% 系统默认字体）
public struct StudioEmptyStateView<Actions: View>: View {
    @Environment(\.studioAppearance) private var appearance
    public let icon: String
    public let title: String
    public let subtitle: String?
    public let tint: Color
    public let dashedBorder: Bool
    public let actions: Actions

    public init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        tint: Color = .secondary,
        dashedBorder: Bool = false,
        @ViewBuilder actions: () -> Actions
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.tint = tint
        self.dashedBorder = dashedBorder
        self.actions = actions()
    }

    public var body: some View {
        let _ = appearance.appLanguage
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(tint.opacity(0.85))

            VStack(spacing: 4) {
                Text(L10n.t(title))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                if let subtitle, !subtitle.isEmpty {
                    Text(L10n.t(subtitle))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
            }

            actions
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 26)
        .background {
            if dashedBorder {
                RoundedRectangle(cornerRadius: StudioRadius.inner, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
                    .foregroundColor(.secondary.opacity(0.25))
            }
        }
    }
}

extension StudioEmptyStateView where Actions == EmptyView {
    public init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        tint: Color = .secondary,
        dashedBorder: Bool = false
    ) {
        self.init(icon: icon, title: title, subtitle: subtitle, tint: tint, dashedBorder: dashedBorder) {
            EmptyView()
        }
    }
}

/// 独立窗口宿主视图包装器：确保通过 `NSHostingView` 弹出的独立窗口也能实时响应系统界面语言切换
public struct StudioLocalizedWindowHost<Content: View>: View {
    @ObservedObject private var appState = AppState.shared
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        content()
            .environment(\.appLanguage, appState.appLanguage)
            .environment(\.locale, appState.appLanguage.locale)
            .environment(\.studioAppearance, StudioAppearanceSnapshot(from: appState))
    }
}
