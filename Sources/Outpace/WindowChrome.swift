import AppKit
import SwiftUI

/// Where the system's traffic-light buttons sit, so the custom top bar can line up with them.
struct TrafficLightMetrics: Equatable {
    /// Distance from the window's left edge to just past the zoom (green) button.
    var leadingInset: CGFloat = 92
    var isFullScreen = false
}

/// Configures the hosting NSWindow for a tall, seamless custom top bar:
/// hides the title, removes the separator, and moves the traffic lights so they
/// sit vertically centered in the bar.
struct WindowConfigurator: NSViewRepresentable {
    let barHeight: CGFloat
    @Binding var metrics: TrafficLightMetrics

    func makeNSView(context: Context) -> NSView {
        let view = ProbeView()
        view.barHeight = barHeight
        view.onChange = report
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let probe = nsView as? ProbeView else { return }
        probe.onChange = report
        if probe.barHeight != barHeight {
            probe.barHeight = barHeight
            probe.relayout()
        }
    }

    private func report(_ m: TrafficLightMetrics) {
        if m != metrics { DispatchQueue.main.async { metrics = m } }
    }

    final class ProbeView: NSView {
        var barHeight: CGFloat = 56
        var onChange: ((TrafficLightMetrics) -> Void)?
        private var observers: [NSObjectProtocol] = []
        /// Distance of the close button's left edge from the window edge.
        private let lightsLeading: CGFloat = 20

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers = []
            guard let window else { return }

            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.titlebarSeparatorStyle = .none
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = false

            // AppKit re-lays out the title bar on these events, so re-apply after each.
            let names: [Notification.Name] = [
                NSWindow.didResizeNotification,
                NSWindow.didEndLiveResizeNotification,
                NSWindow.didEnterFullScreenNotification,
                NSWindow.didExitFullScreenNotification,
                NSWindow.didBecomeKeyNotification,
                NSWindow.didResignKeyNotification,
                NSWindow.didBecomeMainNotification,
                NSWindow.didChangeBackingPropertiesNotification,
            ]
            for name in names {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    self?.relayout()
                })
            }
            relayout()
            DispatchQueue.main.async { [weak self] in self?.relayout() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.relayout() }
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            DispatchQueue.main.async { [weak self] in self?.relayout() }
        }

        func relayout() {
            guard let window else { return }
            var m = TrafficLightMetrics()
            m.isFullScreen = window.styleMask.contains(.fullScreen)

            guard !m.isFullScreen,
                  let close = window.standardWindowButton(.closeButton),
                  let mini = window.standardWindowButton(.miniaturizeButton),
                  let zoom = window.standardWindowButton(.zoomButton),
                  let titlebarView = close.superview
            else {
                m.leadingInset = 24
                onChange?(m)
                return
            }

            // Grow the title bar container to the bar's height so the buttons stay clickable.
            if let container = titlebarContainer(of: titlebarView, in: window),
               let parent = container.superview {
                var frame = container.frame
                frame.size.height = barHeight
                frame.origin.y = parent.isFlipped ? 0 : parent.bounds.height - barHeight
                if frame != container.frame { container.frame = frame }
                for sub in container.subviews where sub.frame.height < barHeight {
                    var f = sub.frame
                    f.size.height = barHeight
                    f.origin.y = 0
                    sub.frame = f
                }
            }

            // Keep the system's own spacing between the three buttons.
            let spacing = max(mini.frame.minX - close.frame.minX, close.frame.width + 6)
            let windowHeight = window.frame.height
            let centerYFromTop = barHeight / 2

            for (i, button) in [close, mini, zoom].enumerated() {
                guard let sv = button.superview else { continue }
                let size = button.frame.size
                let centerInWindow = NSPoint(
                    x: lightsLeading + size.width / 2 + CGFloat(i) * spacing,
                    y: windowHeight - centerYFromTop
                )
                let center = sv.convert(centerInWindow, from: nil)
                let origin = NSPoint(x: round(center.x - size.width / 2), y: round(center.y - size.height / 2))
                if button.frame.origin != origin { button.setFrameOrigin(origin) }
            }

            let zoomInWindow = zoom.convert(zoom.bounds, to: nil)
            m.leadingInset = zoomInWindow.maxX + 22
            onChange?(m)
        }

        /// The topmost ancestor of the title bar that sits directly in the window's frame view.
        private func titlebarContainer(of view: NSView, in window: NSWindow) -> NSView? {
            let frameView = window.contentView?.superview
            var v: NSView? = view
            while let current = v {
                if current.superview === frameView { return current }
                v = current.superview
            }
            return nil
        }

        deinit {
            observers.forEach { NotificationCenter.default.removeObserver($0) }
        }
    }
}

/// An empty area that behaves like a title bar: drag to move, double-click to zoom/minimize.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            if event.clickCount == 2 {
                let action = UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") ?? "Maximize"
                switch action {
                case "Minimize": window.performMiniaturize(nil)
                case "None": break
                default: window.performZoom(nil)
                }
            } else {
                window.performDrag(with: event)
            }
        }
    }
}

/// The app's own top bar, drawn in place of the system title bar.
/// On wide windows it also carries the tracking controls (like the web app's header).
struct TopBar: View {
    static let height: CGFloat = 60

    let metrics: TrafficLightMetrics
    /// Whether the Input / Hours / Output fields fit next to the logo (computed by the parent).
    let showFields: Bool

    static let logoBlockWidth: CGFloat = 26 + 10 + 86
    static let trailingPadding: CGFloat = 22
    static let itemSpacing: CGFloat = 14
    static let themeButtonWidth: CGFloat = 32
    /// Measured at runtime; a close default until then.
    static let modeSwitchEstimate: CGFloat = 210

    /// Total width the bar needs to show everything on one line.
    static func widthNeeded(leadingInset: CGFloat, modeSwitchWidth: CGFloat, config: AppConfig) -> CGFloat {
        leadingInset + logoBlockWidth + 32 /* minimum gap */
            + modeSwitchWidth + itemSpacing
            + FieldRow.totalWidth(config) + itemSpacing
            + themeButtonWidth + trailingPadding
    }

    @ObservedObject private var store = TrackerStore.shared
    @AppStorage(Appearance.storageKey) private var appearanceRaw = Appearance.system.rawValue
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme
        let appearance = Appearance(rawValue: appearanceRaw) ?? .system

        HStack(spacing: TopBar.itemSpacing) {
            HStack(spacing: 10) {
                LogoView(theme: theme).frame(width: 26, height: 26)
                Text("OUTPACE")
                    .font(Mono.font(20, .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(p.text)
            }
            .allowsHitTesting(false)

            Spacer(minLength: 8)

            ModeSwitch()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                    if abs(AppState.shared.modeSwitchWidth - w) > 0.5 { AppState.shared.modeSwitchWidth = w }
                }

            if showFields {
                FieldRow()
            }

            Button {
                Appearance.set(appearance.next)
                appearanceRaw = Appearance.current.rawValue
            } label: {
                Image(systemName: appearance.symbol)
                    .font(.system(size: 15, weight: .medium))
            }
            .buttonStyle(IconButtonStyle())
            .focusable(false)
            .help("Appearance: \(appearance.rawValue.capitalized)")
        }
        .frame(height: TopBar.height)
        .padding(.leading, metrics.leadingInset)
        .padding(.trailing, TopBar.trailingPadding)
        .background(WindowDragArea())
        .background(p.background)
    }
}
