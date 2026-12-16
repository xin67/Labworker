import CloneStudioCore
import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// 非侵入式主窗口配置器（参考 BiliMac 实现）：保留 macOS 原生标题栏、统一工具栏与官方模糊材质，仅消除冷启动自动抢焦光标闪烁
private struct MainWindowBehaviorConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        WindowConfigNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? WindowConfigNSView)?.configureWindowIfNeeded()
    }

    private final class WindowConfigNSView: NSView {
        private weak var configuredWindow: NSWindow?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configureWindowIfNeeded()
        }

        func configureWindowIfNeeded() {
            guard let window = self.window else { return }
            guard configuredWindow !== window else { return }
            configuredWindow = window
            window.backgroundColor = .windowBackgroundColor
            window.autorecalculatesKeyViewLoop = false
            if window.firstResponder is NSText || window.firstResponder is NSTextField {
                window.makeFirstResponder(nil)
            }
        }
    }
}

extension Notification.Name {
    static let studioToggleSidebar = Notification.Name("com.clonestudio.toggleSidebar")
    static let studioFocusSidebarSearch = Notification.Name("com.clonestudio.focusSidebarSearch")
}

/// 主窗口视图（参考 BiliMac：官方 NavigationSplitView + 原生 List(selection:) 侧边栏 + 官方 unified toolbar 与 scrollEdgeEffectStyle 页面模糊）
public struct ContentView: View {
    @ObservedObject private var appState = AppState.shared
    @ObservedObject private var plasmidPool = PlasmidPoolManager.shared
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var isWindowDropTargeted: Bool = false
    @State private var searchFocusTrigger: Int = 0
    @State private var detailWidth: CGFloat = 920

    public init() {}

    private var sidebarSelectionBinding: Binding<NavItem?> {
        Binding(
            get: { appState.selectedNav },
            set: { newValue in
                if let newValue, appState.selectedNav != newValue {
                    appState.selectedNav = newValue
                }
            }
        )
    }

    public var body: some View {
        let appearance = StudioAppearanceSnapshot(from: appState)
        let isSidebarVisible = (columnVisibility != .detailOnly)

        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent(appearance: appearance)
                .navigationSplitViewColumnWidth(min: 196, ideal: 224, max: 280)
        } detail: {
            detailStage(appearance: appearance)
        }
        .frame(minWidth: 760, minHeight: 480)
        .background(MainWindowBehaviorConfigurator())
        .environment(\.studioAppearance, appearance)
        .environment(\.studioIsSidebarVisible, isSidebarVisible)
        .environment(\.studioDetailWidth, detailWidth)
        .tint(appState.accentTheme.color)
        .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        .onReceive(NotificationCenter.default.publisher(for: .studioToggleSidebar)) { _ in
            withAnimation(.snappy(duration: 0.22)) {
                columnVisibility = (columnVisibility == .detailOnly) ? .all : .detailOnly
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .studioFocusSidebarSearch)) { _ in
            if columnVisibility == .detailOnly {
                withAnimation(.snappy(duration: 0.22)) {
                    columnVisibility = .all
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                searchFocusTrigger &+= 1
            }
        }
        .onChange(of: appState.appearanceMode) { _, newMode in
            CloneStudioApp.syncAppKitAppearance(mode: newMode, forceIconRefresh: false)
        }
        .onChange(of: appState.showStatusBarIcon) { _, isVisible in
            CloneStudioAppDelegate.shared?.syncStatusBarVisibility(isVisible: isVisible)
        }
        .onChange(of: appState.appLanguage) { _, _ in
            CloneStudioAppDelegate.shared?.syncStatusBarTooltip()
        }
    }

    // MARK: - 官方原生侧边栏（List(selection:) + 可折叠 Section + 顶部安全区搜索栏 + 官方渐进滚动边缘模糊）
    @ViewBuilder
    private func sidebarContent(appearance: StudioAppearanceSnapshot) -> some View {
        let query = appState.sidebarSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let isSearching = !query.isEmpty

        List(selection: sidebarSelectionBinding) {
            ForEach(SidebarSectionKind.allCases) { section in
                let visibleItems = visibleNavItems(in: section, query: query)
                if !visibleItems.isEmpty {
                    Section(
                        isExpanded: isSearching
                            ? .constant(true)
                            : sectionExpansionBinding(for: section)
                    ) {
                        ForEach(visibleItems) { item in
                            sidebarRow(for: item)
                                .tag(item)
                        }
                    } header: {
                        Text(section.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .studioScrollEdgeEffectCompat(.soft, for: .top)
        .safeAreaInset(edge: .top, spacing: 0) {
            sidebarSearchHeader(appearance: appearance)
        }
    }

    private func visibleNavItems(in section: SidebarSectionKind, query: String) -> [NavItem] {
        let isSearching = !query.isEmpty
        return NavItem.allCases.filter { item in
            item.section == section && (isSearching ? item.matchesSearch(query) : appState.isNavItemVisible(item))
        }
    }

    private func sectionExpansionBinding(for section: SidebarSectionKind) -> Binding<Bool> {
        Binding(
            get: { appState.isSidebarSectionExpanded(section) },
            set: { newValue in
                if appState.isSidebarSectionExpanded(section) != newValue {
                    appState.toggleSidebarSection(section)
                }
            }
        )
    }

    private func sidebarBadgeText(for item: NavItem) -> String? {
        switch item {
        case .plasmidPool:
            return plasmidPool.items.isEmpty ? nil : "\(plasmidPool.items.count)"
        case .orderCenter:
            return appState.primersCart.isEmpty ? nil : "\(appState.primersCart.count)"
        default:
            return nil
        }
    }

    @ViewBuilder
    private func sidebarRow(for item: NavItem) -> some View {
        let isSelected = (appState.selectedNav == item)
        HStack(spacing: 8) {
            Label {
                Text(item.title)
                    .font(.system(size: 13.5))
                    .lineLimit(1)
                    .truncationMode(.tail)
            } icon: {
                Image(systemName: item.systemImage)
            }

            Spacer(minLength: 4)

            if let badge = sidebarBadgeText(for: item) {
                Text(badge)
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1.5)
                    .background(Color.primary.opacity(isSelected ? 0.16 : 0.10), in: Capsule())
                    .fixedSize()
                    .layoutPriority(1)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private func sidebarSearchHeader(appearance: StudioAppearanceSnapshot) -> some View {
        let isLight = appearance.isLightAppearance
        return StudioGlassContainerCompat(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)

                    StudioNoAutoFocusSearchField(
                        placeholder: L10n.t("搜索"),
                        text: $appState.sidebarSearchText,
                        focusTrigger: $searchFocusTrigger
                    )

                    if !appState.sidebarSearchText.isEmpty {
                        Button(action: {
                            appState.sidebarSearchText = ""
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(L10n.t("清空搜索"))
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .frame(maxWidth: .infinity)
                .contentShape(Capsule(style: .continuous))
                .onTapGesture {
                    searchFocusTrigger &+= 1
                }
                .background(
                    Color.primary.opacity(isLight ? 0.06 : 0.09),
                    in: Capsule(style: .continuous)
                )

                Button(action: {
                    CloneStudioApp.presentOpenDNAFilesPanel()
                }) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .studioGlassButton(
                    tint: nil,
                    isCircle: true,
                    controlSize: .regular
                )
                .accessibilityLabel(L10n.t("导入实验文件"))
                .help(L10n.t("导入实验文件 (.dna / .ab1 / .tif / .pdb / .csv / .fasta)"))
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .studioActiveWindowOpacity()
    }

    // MARK: - 主内容展示区
    private func detailStage(appearance: StudioAppearanceSnapshot) -> some View {
        detailContent
            .animation(nil, value: appState.selectedNav)
            .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
            .studioOnGeometryChangeCompat(for: CGFloat.self) { proxy in
                ceil(proxy.size.width)
            } action: { newWidth in
                if newWidth > 200 && abs(detailWidth - newWidth) > 1.0 {
                    detailWidth = newWidth
                }
            }
            .overlay(alignment: .top) {
                if isWindowDropTargeted {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill.badge.plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(L10n.t("松开智能导入 (.dna / .ab1 / .tif / .pdb / .csv / .fasta) 直达对应工作台"))
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(appState.accentTheme.color.opacity(0.95))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(0.28), lineWidth: 1)
                    )
                    .shadow(color: appState.accentTheme.color.opacity(0.26), radius: 10, x: 0, y: 4)
                    .padding(.top, 18)
                }
            }
            .overlay(alignment: .bottom) {
                if appState.isShowingToast, let msg = appState.toastMessage {
                    toastBanner(message: msg, appearance: appearance)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.22), value: appState.isShowingToast)
            .onDrop(of: [.fileURL], isTargeted: $isWindowDropTargeted) { providers in
                FinderFileDropHelper.extractAllFileURLs(from: providers) { urls in
                    WorkspaceSessionManager.shared.handleFinderOpenURLs(urls)
                    Task {
                        await PlasmidPoolManager.shared.importFilesOrFolders(urls: urls, silent: true)
                    }
                }
            }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch appState.selectedNav {
        case .plasmidPool:
            PlasmidPoolView()
        case .entryClone:
            EntryCloneView()
        case .singleFragment:
            SingleFragmentCloneView()
        case .multiFragment:
            MultiFragmentCloneView()
        case .mutagenesis:
            MutationView()
        case .fragmentDeletion:
            FragmentDeletionView()
        case .sangerVerify:
            SangerVerificationView()
        case .sgRNADesign:
            SgRNADesignView()
        case .shRNADesign:
            ShRNADesignView()
        case .dnaCalculator:
            RestructureCalculatorView()
        case .sequenceTools:
            SequenceToolsView()
        case .plateDesigner:
            PlateDesignerView()
        case .qpcrAnalysis:
            QPCRAnalysisView()
        case .westernBlot:
            WesternBlotView()
        case .gelFigure:
            GelFigureEditorView()
        case .proteinWorkbench:
            ProteinWorkbenchView()
        case .orderCenter:
            OrderExportView()
        case .settings:
            SettingsView()
        }
    }

    // MARK: - 浮动提示通知（点击可立即关闭，不阻断工作区交互）
    private func toastBanner(message: String, appearance: StudioAppearanceSnapshot) -> some View {
        let isLight = appearance.isLightAppearance
        return HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .foregroundColor(StudioGlassSupport.hdrColor(.green, exposure: 0.32, appearance: appearance))
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .studioGlassSurfaceCompat(
            appState: appState,
            tint: .green,
            selected: true,
            interactive: true,
            in: Capsule(style: .continuous)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(
                    StudioGlassSupport.specularRimColor(
                        isLight: isLight,
                        tint: .green,
                        selected: true,
                        appearance: appearance
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: .black.opacity(0.14), radius: 10, x: 0, y: 4)
        .allowedDynamicRange(StudioGlassSupport.dynamicRange(for: appearance))
        .padding(.bottom, 20)
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.16)) {
                appState.isShowingToast = false
            }
        }
    }
}
