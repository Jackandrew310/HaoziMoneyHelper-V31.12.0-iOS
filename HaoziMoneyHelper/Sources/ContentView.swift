// =============================================================================
// @MODULE: ContentView (SwiftUI 主容器、原生悬浮底栏与控制中心视图)
// @RESPONSIBILITY: 托管全屏 HaoziWebView、原生液态玻璃底栏 (HaoziNativeTabBar)、快捷搜索与控制中心 Sheet、顶部 Toast 胶囊、隐私模糊遮罩及 10s 启动超时兜底。
// @DO_NOT_DELETE: 严禁移除 .ignoresSafeArea(.container, edges: .all)（须保留键盘避让）或 scenePhase != .active 隐私防窥遮罩；严禁删减 10s 初始化超时守卫。
// @TROUBLESHOOTING: 若启动卡在加载页超过 10s，检查 HaoziBundleSchemeHandler 资源路径与 loadError 提示；若底栏遮挡弹窗，核对 bridge.isWebSheetOpen 与 isLandscapeMode 状态同步。
// =============================================================================

import SwiftUI
import UIKit
import LocalAuthentication

struct ContentView: View {
    @ObservedObject var bridge: HaoziNativeBridge
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var isReady = false
    @State private var loadError: String? = nil
    @State private var showSearchSheet = false
    @State private var showControlSheet = false

    private var effectiveColorScheme: ColorScheme {
        bridge.colorScheme ?? systemColorScheme
    }

    private var surfaceBg: Color {
        if bridge.isOledEnabled && effectiveColorScheme == .dark {
            return .black
        }
        if let customBg = bridge.canvasBgColor,
           bridge.isCanvasBgValid(for: effectiveColorScheme) {
            return customBg
        }
        return effectiveColorScheme == .light
            ? Color(red: 243.0 / 255.0, green: 245.0 / 255.0, blue: 249.0 / 255.0)   // #F3F5F9
            : Color(red: 7.0 / 255.0, green: 9.0 / 255.0, blue: 14.0 / 255.0)        // #07090E
    }

    private var primaryTextColor: Color {
        effectiveColorScheme == .light ? .black : .white
    }

    private var shouldShowNativeTabBar: Bool {
        isReady && loadError == nil && !bridge.isLandscapeMode && !bridge.isWebSheetOpen
    }

    var body: some View {
        ZStack {
            surfaceBg.ignoresSafeArea()

            // Ignore container safe areas (Dynamic Island / Notch / Home Indicator) while PRESERVING keyboard avoidance!
            // [DO_NOT_DELETE] 仅忽略容器安全区以铺满灵动岛/底部横条，必须保留键盘避让防止输入框被遮挡
            HaoziWebView(
                bridge: bridge,
                colorScheme: bridge.colorScheme,
                canvasBgUIColor: bridge.canvasBgUIColor,
                isReady: $isReady,
                loadError: $loadError
            )
                .ignoresSafeArea(.container, edges: .all)
                .accessibilityHidden(loadError != nil || !isReady)

            if shouldShowNativeTabBar {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HaoziNativeTabBar(
                        activeTab: bridge.activeTab,
                        pulseTab: bridge.tabDoubleTapPulseId,
                        pulseKind: bridge.tabDoubleTapPulseKind,
                        colorScheme: effectiveColorScheme,
                        accentColor: bridge.accentColor,
                        onSelectTab: { tab in
                            bridge.selectNativeTab(tab)
                        },
                        onTapSearch: {
                            bridge.triggerLightHaptic()
                            showSearchSheet = true
                        },
                        onTapControl: {
                            bridge.triggerLightHaptic()
                            showControlSheet = true
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Group {
                if let toastText = bridge.nativeToastText {
                    VStack(spacing: 0) {
                        HaoziNativeToastCapsule(text: toastText, colorScheme: effectiveColorScheme, accentColor: bridge.accentColor)
                            .padding(.top, 8)
                            .padding(.horizontal, 20)
                        Spacer(minLength: 0)
                    }
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: bridge.nativeToastText)

            if let errorMessage = loadError {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(Color(red: 245.0 / 255.0, green: 158.0 / 255.0, blue: 11.0 / 255.0))
                    Text("页面暂时无法显示")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(primaryTextColor)
                    Text(errorMessage)
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.58))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                    Button(action: {
                        bridge.requestManualReload()
                    }) {
                        Text("重新加载")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 11)
                            .background(Color(red: 44.0 / 255.0, green: 94.0 / 255.0, blue: 138.0 / 255.0))
                            .cornerRadius(10)
                    }
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(surfaceBg.ignoresSafeArea())
                .transition(.opacity)
            } else if !isReady {
                VStack(spacing: 16) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0)))
                        .scaleEffect(1.25)
                    Text("浩子搞钱助手")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(primaryTextColor)
                    Text("浩子搞钱助手 · 正在准备行情与数据...")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.58))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(surfaceBg.ignoresSafeArea())
                .transition(.opacity)
            }

            // [DO_NOT_DELETE] 切后台/多任务切换器隐私防窥遮罩，防止资产金额在系统快照中泄露
            if scenePhase != .active {
                ZStack {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()
                    VStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundColor(bridge.accentColor ?? Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0))
                        Text("浩子搞钱助手 · 隐私保护中")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.opacity)
                .zIndex(999)
            }
        }
        .sheet(isPresented: $showSearchSheet) {
            HaoziNativeSearchSheet(bridge: bridge)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .hzSheetGlassSurface()
        }
        .sheet(isPresented: $showControlSheet) {
            HaoziNativeControlSheet(bridge: bridge)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .hzSheetGlassSurface()
        }
        // [TROUBLESHOOTING] 10 秒页面初始化超时守卫：防止 WebView 异常挂起导致永久停留在启动页
        .task(id: isReady) {
            if isReady {
                bridge.setWebViewReady(loadError == nil)
                return
            }
            bridge.setWebViewReady(false)
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled else { return }
            if !isReady && loadError == nil {
                bridge.stopWebViewLoading()
                bridge.setWebViewReady(false)
                loadError = "页面初始化超时，请点击下方按钮重新加载。"
                isReady = true
            }
        }
        .task(id: systemColorScheme) {
            bridge.handleSystemColorSchemeChange(systemColorScheme)
        }
        .onAppear {
            if let pendingURL = HaoziDeepLinkRouter.consumePendingURL() {
                bridge.handleIncomingURL(pendingURL)
            }
        }
        .animation(.easeOut(duration: 0.22), value: isReady)
        .animation(.easeOut(duration: 0.22), value: loadError != nil)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: shouldShowNativeTabBar)
        .statusBarHidden(false)
    }
}

// MARK: - iOS 16.4+ / iOS 26-27 Liquid Glass Surface & Scroll Edge Modifiers

private enum HaoziContrast {
    /// Returns deep obsidian ink on bright accent fills (e.g. nothing_mono #F1F5F9, obsidian_glass gold)
    /// and crisp white on deeper accents so native CTA buttons maintain WCAG AA+ legibility across all 6 skins.
    static func ctaForeground(for accent: Color?) -> Color {
        guard let accent = accent else { return .white }
        let uiColor = UIColor(accent)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        guard uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return .white }
        let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return lum > 0.48
            ? Color(red: 11.0 / 255.0, green: 13.0 / 255.0, blue: 18.0 / 255.0)
            : .white
    }
}

private struct HaoziTactileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? 0.94 : 1.0))
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

private extension View {
    @ViewBuilder
    func hzSheetGlassSurface() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self
                .presentationBackground(.ultraThinMaterial)
                .presentationCornerRadius(32)
        } else if #available(iOS 16.4, *) {
            self
                .presentationBackground(.ultraThinMaterial)
                .presentationCornerRadius(28)
        } else {
            self
        }
        #else
        if #available(iOS 16.4, *) {
            self
                .presentationBackground(.ultraThinMaterial)
                .presentationCornerRadius(28)
        } else {
            self
        }
        #endif
    }

    @ViewBuilder
    func hzSoftScrollEdgeEffect() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .all)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func hzGlassEffectID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffectID(id, in: namespace)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func hzLiquidGlassCapsule(
        interactive: Bool,
        strokeGradient: LinearGradient,
        shadowColor: Color,
        shadowRadius: CGFloat = 18,
        shadowY: CGFloat = 8
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: .capsule)
            } else {
                self.glassEffect(.regular, in: .capsule)
            }
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(strokeGradient, lineWidth: 0.5)
                )
                .compositingGroup()
                .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
        }
        #else
        self
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(strokeGradient, lineWidth: 0.5)
            )
            .compositingGroup()
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
        #endif
    }

    @ViewBuilder
    func hzLiquidGlassCircle(
        interactive: Bool,
        strokeGradient: LinearGradient,
        shadowColor: Color,
        shadowRadius: CGFloat = 16,
        shadowY: CGFloat = 8
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: .circle)
            } else {
                self.glassEffect(.regular, in: .circle)
            }
        } else {
            self
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(strokeGradient, lineWidth: 0.5)
                )
                .compositingGroup()
                .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
        }
        #else
        self
            .background(.ultraThinMaterial, in: Circle())
            .overlay(
                Circle()
                    .strokeBorder(strokeGradient, lineWidth: 0.5)
            )
            .compositingGroup()
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
        #endif
    }
}

// MARK: - Top Native Frosted Toast Capsule

private struct HaoziNativeToastCapsule: View {
    let text: String
    let colorScheme: ColorScheme
    let accentColor: Color?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(accentColor ?? Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0))
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(colorScheme == .light ? .black : .white)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .hzLiquidGlassCapsule(
            interactive: false,
            strokeGradient: LinearGradient(
                colors: [
                    Color.white.opacity(colorScheme == .light ? 0.80 : 0.28),
                    Color.white.opacity(colorScheme == .light ? 0.20 : 0.05)
                ],
                startPoint: .top,
                endPoint: .bottom
            ),
            shadowColor: Color.black.opacity(colorScheme == .light ? 0.10 : 0.36),
            shadowRadius: 14,
            shadowY: 6
        )
    }
}

// MARK: - Native Floating Glass Tab Bar

private struct HaoziNativeTabItem: Identifiable {
    let id: String
    let title: String
    let systemImage: String
}

private struct HaoziNativeTabBar: View {
    let activeTab: String
    let pulseTab: String
    let pulseKind: String
    let colorScheme: ColorScheme
    let accentColor: Color?
    let onSelectTab: (String) -> Void
    let onTapSearch: () -> Void
    let onTapControl: () -> Void

    @Namespace private var tabHighlightNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items: [HaoziNativeTabItem] = [
        HaoziNativeTabItem(id: "pool", title: "今日", systemImage: "safari.fill"),
        HaoziNativeTabItem(id: "quote", title: "行情", systemImage: "chart.xyaxis.line"),
        HaoziNativeTabItem(id: "monitor", title: "持仓", systemImage: "briefcase.fill")
    ]

    private var strokeGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(colorScheme == .light ? 0.85 : 0.30),
                Color.white.opacity(colorScheme == .light ? 0.18 : 0.05)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var shadowColor: Color {
        Color.black.opacity(colorScheme == .light ? 0.14 : 0.44)
    }

    private var activePillFill: Color {
        if let custom = accentColor {
            return custom.opacity(colorScheme == .light ? 0.16 : 0.22)
        }
        return colorScheme == .light
            ? Color(red: 44.0 / 255.0, green: 94.0 / 255.0, blue: 138.0 / 255.0).opacity(0.16)
            : Color.white.opacity(0.16)
    }

    private var activeTint: Color {
        if let custom = accentColor {
            return custom
        }
        return colorScheme == .light
            ? Color(red: 44.0 / 255.0, green: 94.0 / 255.0, blue: 138.0 / 255.0)
            : Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0)
    }

    private var inactiveTint: Color {
        colorScheme == .light
            ? Color.black.opacity(0.62)
            : Color.white.opacity(0.68)
    }

    @ViewBuilder
    private var tabBarContent: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    let isSelected = (activeTab == item.id)
                    let isPulsing = isSelected && (pulseTab == item.id)
                    let isTopPulse = isPulsing && (pulseKind == "top")
                    let isSwitchPulse = isPulsing && (pulseKind == "switch")
                    Button(action: {
                        onSelectTab(item.id)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                                .scaleEffect(isSwitchPulse ? 1.16 : (isTopPulse ? 1.12 : 1.0))
                                .offset(y: isTopPulse ? -3.5 : 0)
                                .rotationEffect(.degrees(isSwitchPulse ? 12 : 0))
                                .animation(.interpolatingSpring(stiffness: 380, damping: 18), value: isPulsing)
                            Text(item.title)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .foregroundColor(isSelected ? activeTint : inactiveTint)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(activePillFill)
                                    .scaleEffect(isPulsing ? 1.04 : 1.0)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(activeTint.opacity(isPulsing ? 0.55 : 0.0), lineWidth: 1.0)
                                    )
                                    .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isPulsing)
                                    .matchedGeometryEffect(id: "hzNativeTabHighlight", in: tabHighlightNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(4)
            .hzLiquidGlassCapsule(
                interactive: true,
                strokeGradient: strokeGradient,
                shadowColor: shadowColor,
                shadowRadius: 18,
                shadowY: 8
            )
            .hzGlassEffectID("hzTabCapsule", in: tabHighlightNamespace)
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82), value: activeTab)

            HStack(spacing: 8) {
                Button(action: onTapSearch) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(colorScheme == .light ? .black.opacity(0.82) : .white.opacity(0.92))
                        .frame(width: 52, height: 52)
                        .hzLiquidGlassCircle(
                            interactive: true,
                            strokeGradient: strokeGradient,
                            shadowColor: shadowColor,
                            shadowRadius: 16,
                            shadowY: 8
                        )
                        .hzGlassEffectID("hzSearchGlassBtn", in: tabHighlightNamespace)
                }
                .buttonStyle(HaoziTactileButtonStyle())
                .accessibilityLabel("原生快捷搜索")

                Button(action: onTapControl) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(colorScheme == .light ? .black.opacity(0.82) : .white.opacity(0.92))
                        .frame(width: 52, height: 52)
                        .hzLiquidGlassCircle(
                            interactive: true,
                            strokeGradient: strokeGradient,
                            shadowColor: shadowColor,
                            shadowRadius: 16,
                            shadowY: 8
                        )
                        .hzGlassEffectID("hzControlGlassBtn", in: tabHighlightNamespace)
                }
                .buttonStyle(HaoziTactileButtonStyle())
                .accessibilityLabel("原生控制中心")
            }
        }
    }

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 10) {
                tabBarContent
            }
        } else {
            tabBarContent
        }
        #else
        tabBarContent
        #endif
    }
}

// MARK: - Native Quick Search Sheet

private struct HaoziQuickStockChip: Identifiable {
    let id: String
    let name: String
    let code: String
    let tag: String
}

private struct HaoziNativeSearchSheet: View {
    @ObservedObject var bridge: HaoziNativeBridge
    @Environment(\.dismiss) private var dismiss
    @State private var queryText: String = ""
    @State private var cachedQuickStocks: [HaoziQuickStockChip] = Self.fallbackQuickStocks
    @State private var hasUserWatchlist: Bool = false
    @FocusState private var isInputFocused: Bool

    private var filteredQuickStocks: [HaoziQuickStockChip] {
        let q = queryText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return cachedQuickStocks }
        return cachedQuickStocks.filter { item in
            item.name.lowercased().contains(q)
                || item.code.lowercased().contains(q)
                || item.id.lowercased().contains(q)
        }
    }

    private static let fallbackQuickStocks: [HaoziQuickStockChip] = [
        HaoziQuickStockChip(id: "1.688017", name: "绿的谐波", code: "688017", tag: "机器人"),
        HaoziQuickStockChip(id: "0.300308", name: "中际旭创", code: "300308", tag: "光模块"),
        HaoziQuickStockChip(id: "116.00700", name: "腾讯控股", code: "00700", tag: "港股"),
        HaoziQuickStockChip(id: "105.NVDA", name: "英伟达", code: "NVDA", tag: "美股AI"),
        HaoziQuickStockChip(id: "crypto.BTC", name: "比特币 BTC", code: "BTC", tag: "7×24"),
        HaoziQuickStockChip(id: "1.510300", name: "沪深300ETF", code: "510300", tag: "宽基"),
        HaoziQuickStockChip(id: "1.510500", name: "中证500ETF", code: "510500", tag: "中盘"),
        HaoziQuickStockChip(id: "1.518880", name: "黄金ETF", code: "518880", tag: "避险")
    ]

    private static func displayCode(from secid: String) -> String {
        let lower = secid.lowercased()
        for prefix in ["crypto.", "116.", "105.", "106.", "107.", "0.", "1."] {
            if lower.hasPrefix(prefix) {
                let stripped = String(secid.dropFirst(prefix.count))
                if !stripped.isEmpty { return stripped }
            }
        }
        return secid
    }

    private func refreshQuickStocks() {
        let shared = HaoziSharedPrefs.loadWidgetWatchlistItems()
        var seen = Set<String>()
        var out: [HaoziQuickStockChip] = []
        for item in shared where out.count < 8 {
            let sid = item.secid.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sid.isEmpty, seen.insert(sid).inserted else { continue }
            let marketTag: String
            switch HaoziMarket.detect(from: sid) {
            case .crypto: marketTag = "7×24"
            case .us: marketTag = "美股"
            case .hk: marketTag = "港股"
            case .cn: marketTag = "A股"
            }
            let displayCode = Self.displayCode(from: sid)
            out.append(HaoziQuickStockChip(id: sid, name: item.name, code: displayCode, tag: marketTag))
        }
        if out.isEmpty {
            hasUserWatchlist = false
            cachedQuickStocks = Self.fallbackQuickStocks
        } else {
            hasUserWatchlist = true
            cachedQuickStocks = out
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private func submitQuery(_ raw: String, displayName: String? = nil) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        bridge.triggerLightHaptic()
        bridge.selectStockFromNative(trimmed)
        if let name = displayName {
            bridge.showNativeToast("直达行情：\(name)")
        } else {
            bridge.showNativeToast("正在检索：\(trimmed)")
        }
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.secondary)
                        TextField("输入代码或简称，如 688017 / NVDA / 00700 / BTC", text: $queryText)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled(true)
                            .submitLabel(.search)
                            .focused($isInputFocused)
                            .onSubmit {
                                submitQuery(queryText)
                            }
                        if !queryText.isEmpty {
                            Button(action: { queryText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if !queryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button(action: {
                            submitQuery(queryText)
                        }) {
                            HStack {
                                Image(systemName: "arrow.up.right.circle.fill")
                                Text("直达「\(queryText.trimmingCharacters(in: .whitespacesAndNewlines))」行情分析")
                                    .font(.system(size: 15, weight: .semibold))
                                Spacer()
                            }
                            .foregroundColor(HaoziContrast.ctaForeground(for: bridge.accentColor))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [
                                        bridge.accentColor ?? Color(red: 44.0 / 255.0, green: 94.0 / 255.0, blue: 138.0 / 255.0),
                                        (bridge.accentColor ?? Color(red: 58.0 / 255.0, green: 95.0 / 255.0, blue: 138.0 / 255.0)).opacity(0.84)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(hasUserWatchlist ? "我的自选 · 一键直达" : "热门标的 · 快捷直达")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(filteredQuickStocks) { item in
                                Button(action: {
                                    submitQuery(item.id, displayName: item.name)
                                }) {
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.name)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundColor(.primary)
                                                .lineLimit(1)
                                            Text(item.code)
                                                .font(.system(size: 12, design: .monospaced))
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer(minLength: 4)
                                        Text(item.tag)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(bridge.accentColor ?? Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(
                                                (bridge.accentColor ?? Color(red: 124.0 / 255.0, green: 167.0 / 255.0, blue: 200.0 / 255.0)).opacity(0.14),
                                                in: Capsule()
                                            )
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 11)
                                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .hzSoftScrollEdgeEffect()
            .navigationTitle("快捷搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                refreshQuickStocks()
            }
            .task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                guard !Task.isCancelled else { return }
                isInputFocused = true
            }
        }
    }
}

// MARK: - Native Control Center Sheet

private struct HaoziSkinOption: Identifiable {
    let id: String
    let name: String
    let baseColor: Color
    let accentPrimary: Color
    let accentSecondary: Color
}

private struct HaoziNativeControlSheet: View {
    @ObservedObject var bridge: HaoziNativeBridge
    @State private var isAuthenticatingPrivacy = false
    @Environment(\.dismiss) private var dismiss

    private let skins: [HaoziSkinOption] = [
        HaoziSkinOption(
            id: "cyber_monolith",
            name: "赛博霓虹",
            baseColor: Color(red: 7.0 / 255.0, green: 6.0 / 255.0, blue: 20.0 / 255.0),
            accentPrimary: Color(red: 255.0 / 255.0, green: 46.0 / 255.0, blue: 147.0 / 255.0),
            accentSecondary: Color(red: 0.0 / 255.0, green: 240.0 / 255.0, blue: 255.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "neon_biosphere",
            name: "生物荧光",
            baseColor: Color(red: 4.0 / 255.0, green: 10.0 / 255.0, blue: 22.0 / 255.0),
            accentPrimary: Color(red: 0.0 / 255.0, green: 229.0 / 255.0, blue: 255.0 / 255.0),
            accentSecondary: Color(red: 168.0 / 255.0, green: 85.0 / 255.0, blue: 247.0 / 255.0)
        ),
            accentPrimary: Color(red: 0.0 / 255.0, green: 245.0 / 255.0, blue: 160.0 / 255.0),
            accentSecondary: Color(red: 0.0 / 255.0, green: 217.0 / 255.0, blue: 245.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "midnight_indigo",
            name: "暗黑梦幻",
            baseColor: Color(red: 11.0 / 255.0, green: 7.0 / 255.0, blue: 24.0 / 255.0),
            accentPrimary: Color(red: 192.0 / 255.0, green: 107.0 / 255.0, blue: 255.0 / 255.0),
            accentSecondary: Color(red: 255.0 / 255.0, green: 122.0 / 255.0, blue: 198.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "graphite_amber",
            name: "克苏鲁深渊",
            baseColor: Color(red: 11.0 / 255.0, green: 6.0 / 255.0, blue: 8.0 / 255.0),
            accentPrimary: Color(red: 255.0 / 255.0, green: 59.0 / 255.0, blue: 92.0 / 255.0),
            accentSecondary: Color(red: 212.0 / 255.0, green: 180.0 / 255.0, blue: 131.0 / 255.0)
        ),
            accentPrimary: Color(red: 44.0 / 255.0, green: 232.0 / 255.0, blue: 162.0 / 255.0),
            accentSecondary: Color(red: 224.0 / 255.0, green: 79.0 / 255.0, blue: 95.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "aurora_neural",
            name: "液态极光",
            baseColor: Color(red: 12.0 / 255.0, green: 16.0 / 255.0, blue: 38.0 / 255.0),
            accentPrimary: Color(red: 139.0 / 255.0, green: 124.0 / 255.0, blue: 246.0 / 255.0),
            accentSecondary: Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "nordic_frost",
            name: "北欧冰川",
            baseColor: Color(red: 7.0 / 255.0, green: 19.0 / 255.0, blue: 30.0 / 255.0),
            accentPrimary: Color(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0),
            accentSecondary: Color(red: 45.0 / 255.0, green: 212.0 / 255.0, blue: 191.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "carbon_telemetry",
            name: "赤焰黑曜",
            baseColor: Color(red: 13.0 / 255.0, green: 8.0 / 255.0, blue: 10.0 / 255.0),
            accentPrimary: Color(red: 255.0 / 255.0, green: 90.0 / 255.0, blue: 54.0 / 255.0),
            accentSecondary: Color(red: 245.0 / 255.0, green: 158.0 / 255.0, blue: 11.0 / 255.0)
        ),
        HaoziSkinOption(
            id: "nothing_mono",
            name: "极净素影",
            baseColor: Color(red: 8.0 / 255.0, green: 8.0 / 255.0, blue: 8.0 / 255.0),
            accentPrimary: Color(red: 241.0 / 255.0, green: 245.0 / 255.0, blue: 249.0 / 255.0),
            accentSecondary: Color(red: 244.0 / 255.0, green: 63.0 / 255.0, blue: 94.0 / 255.0)
        )
    ]

    private let skinColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var themeBinding: Binding<String> {
        Binding(
            get: { bridge.activeThemeMode },
            set: { newValue in
                bridge.triggerSelectionHaptic()
                bridge.applyNativeAppearance(theme: newValue)
                let label: String
                switch newValue {
                case "dark": label = "深色外观"
                case "light": label = "浅色外观"
                default: label = "跟随系统外观"
                }
                bridge.showNativeToast("已切换：\(label)")
            }
        )
    }

    private var oledBinding: Binding<Bool> {
        Binding(
            get: { bridge.isOledEnabled },
            set: { newValue in
                bridge.triggerLightHaptic()
                bridge.applyNativeAppearance(oled: newValue)
                bridge.showNativeToast(newValue ? "已开启 OLED 纯黑模式" : "已关闭 OLED 纯黑模式")
            }
        )
    }

    private var privacyBinding: Binding<Bool> {
        Binding(
            get: { bridge.isPrivacyEnabled },
            set: { newValue in
                bridge.triggerLightHaptic()
                if bridge.isPrivacyEnabled && !newValue {
                    guard !isAuthenticatingPrivacy else { return }
                    isAuthenticatingPrivacy = true
                    // [CONTRACT] 解除隐私遮罩必须经过 FaceID/TouchID 或设备密码验证，取消/失败时保持开启
                    bridge.authenticateDeviceOwner(reason: "验证身份以解除资产隐私遮罩") { outcome in
                        isAuthenticatingPrivacy = false
                        if outcome.ok {
                            bridge.applyNativeAppearance(privacy: false)
                            bridge.showNativeToast("已关闭隐私金额遮罩")
                        } else if outcome.isUserCancelled {
                            bridge.showNativeToast("已取消验证，保持隐私遮罩开启")
                        } else {
                            let reason = outcome.errorMessage.isEmpty
                                ? "身份验证未通过，保持隐私遮罩开启"
                                : "\(outcome.errorMessage)，保持隐私遮罩开启"
                            bridge.showNativeToast(reason)
                        }
                    }
                    return
                }
                bridge.applyNativeAppearance(privacy: newValue)
                bridge.showNativeToast(newValue ? "已开启隐私金额遮罩" : "已关闭隐私金额遮罩")
            }
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("外观模式")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.secondary)

                        Picker("外观模式", selection: themeBinding) {
                            Text("深色").tag("dark")
                            Text("浅色").tag("light")
                            Text("跟随系统").tag("auto")
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(spacing: 0) {
                        Toggle(isOn: oledBinding) {
                            Label("OLED 纯黑模式", systemImage: "moon.stars.fill")
                                .font(.system(size: 15, weight: .medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)

                        Divider()
                            .padding(.leading, 14)

                        Toggle(isOn: privacyBinding) {
                            Label("隐私金额遮罩", systemImage: "eye.slash.fill")
                                .font(.system(size: 15, weight: .medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                    }
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("8 套旗舰皮肤")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: skinColumns, spacing: 10) {
                            ForEach(skins) { skin in
                                let isActive = (bridge.activeSkinId == skin.id)
                                Button(action: {
                                    bridge.triggerSelectionHaptic()
                                    bridge.applyNativeAppearance(skin: skin.id)
                                    bridge.showNativeToast("已切换皮肤：\(skin.name)")
                                }) {
                                    HStack(spacing: 8) {
                                        HStack(spacing: -4) {
                                            Circle()
                                                .fill(skin.baseColor)
                                                .frame(width: 14, height: 14)
                                                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                                            Circle()
                                                .fill(skin.accentPrimary)
                                                .frame(width: 14, height: 14)
                                                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                                            Circle()
                                                .fill(skin.accentSecondary)
                                                .frame(width: 14, height: 14)
                                                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                                        }
                                        Text(skin.name)
                                            .font(.system(size: 13, weight: isActive ? .semibold : .medium))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                        Spacer(minLength: 2)
                                        if isActive {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 14))
                                                .foregroundColor(skin.accentPrimary)
                                        }
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 11)
                                    .background(
                                        isActive
                                            ? skin.accentPrimary.opacity(0.14)
                                            : Color.primary.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(
                                                isActive ? skin.accentPrimary.opacity(0.75) : Color.primary.opacity(0.08),
                                                lineWidth: isActive ? 1.2 : 0.5
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Button(action: {
                            bridge.triggerNativeRefresh()
                            bridge.showNativeToast("正在刷新当前页...")
                            dismiss()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("刷新当前页")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button(action: {
                            bridge.openNativeIslandManager()
                            dismiss()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "capsule.inset.filled")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("灵动岛管理")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundColor(HaoziContrast.ctaForeground(for: bridge.accentColor))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(
                                LinearGradient(
                                    colors: [
                                        bridge.accentColor ?? Color(red: 44.0 / 255.0, green: 94.0 / 255.0, blue: 138.0 / 255.0),
                                        (bridge.accentColor ?? Color(red: 68.0 / 255.0, green: 79.0 / 255.0, blue: 140.0 / 255.0)).opacity(0.82)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Button(action: {
                        bridge.triggerLightHaptic()
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
                            bridge.evaluateWebJS("window.__haoziNativeUI && typeof window.__haoziNativeUI.openSettingsSheet === 'function' ? window.__haoziNativeUI.openSettingsSheet() : document.getElementById('btnSettings')?.click()")
                        }
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.secondary)
                            Text("完整应用与量化设置")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)
                            Spacer()
                            Text("›")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(.plain)

                    Text("后台止损巡检说明：受 iOS 系统调度机制限制，后台巡检为省电尽力而为，剧烈波动时请以券商条件单为准。")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .hzSoftScrollEdgeEffect()
            .navigationTitle("控制中心")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .onDisappear {
            if isAuthenticatingPrivacy {
                isAuthenticatingPrivacy = false
                bridge.cancelActiveBiometricAuth()
            }
        }
    }
}
