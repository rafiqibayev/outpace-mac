import AppKit
import SwiftUI

/// Where the system's traffic-light buttons sit, so the custom top bar can line up with them.
struct TrafficLightMetrics: Equatable {
    /// Distance from the window's left edge to just past the zoom (green) button.
    var leadingInset: CGFloat = 78
    /// Vertical center of the buttons, measured from the top of the window.
    var centerY: CGFloat = 16
    var isFullScreen = false
}

/// Reads the hosting NSWindow, configures it for a full-height custom top bar,
/// and reports where the traffic lights are.
struct WindowConfigurator: NSViewRepresentable {
    @Binding var metrics: TrafficLightMetrics

    func makeNSView(context: Context) -> NSView {
        let view = ProbeView()
        view.onChange = { m in
            if m != metrics { DispatchQueue.main.async { metrics = m } }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? ProbeView)?.onChange = { m in
            if m != metrics { DispatchQueue.main.async { metrics = m } }
        }
    }

    final class ProbeView: NSView {
        var onChange: ((TrafficLightMetrics) -> Void)?
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers = []
            guard let window else { return }

            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = false

            let names: [Notification.Name] = [
                NSWindow.didResizeNotification,
                NSWindow.didEnterFullScreenNotification,
                NSWindow.didExitFullScreenNotification,
                NSWindow.didBecomeKeyNotification,
            ]
            for name in names {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    self?.measure()
                })
            }
            DispatchQueue.main.async { [weak self] in self?.measure() }
        }

        func measure() {
            guard let window else { return }
            var m = TrafficLightMetrics()
            m.isFullScreen = window.styleMask.contains(.fullScreen)
            if let zoom = window.standardWindowButton(.zoomButton),
               let close = window.standardWindowButton(.closeButton),
               zoom.superview != nil, !m.isFullScreen {
                let zoomRect = zoom.convert(zoom.bounds, to: nil)
                let closeRect = close.convert(close.bounds, to: nil)
                let windowHeight = window.frame.height
                m.leadingInset = zoomRect.maxX + 18
                m.centerY = windowHeight - closeRect.midY
            } else {
                m.leadingInset = 20
                m.centerY = 18
            }
            onChange?(m)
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
struct TopBar: View {
    let metrics: TrafficLightMetrics
    let compact: Bool

    @ObservedObject private var store = TrackerStore.shared
    @ObservedObject private var state = AppState.shared
    @AppStorage(Appearance.storageKey) private var appearanceRaw = Appearance.system.rawValue
    @Environment(\.colorScheme) private var scheme

    static let rowHeight: CGFloat = 30

    var body: some View {
        let p = Palette(scheme)
        let theme = store.config.theme
        // Center our row on the traffic lights; keep at least a little breathing room.
        let topPad = max(0, metrics.centerY - TopBar.rowHeight / 2)
        let appearance = Appearance(rawValue: appearanceRaw) ?? .system

        HStack(spacing: 12) {
            HStack(spacing: 8) {
                LogoView(theme: theme).frame(width: 18, height: 18)
                Text("OUTPACE")
                    .font(Mono.font(14, .heavy))
                    .tracking(2)
                    .foregroundStyle(p.text)
            }
            .allowsHitTesting(false)

            Spacer(minLength: 8)

            // Year switcher
            HStack(spacing: 0) {
                Button { state.year -= 1 } label: {
                    Image(systemName: "chevron.left").font(.system(size: 10, weight: .heavy))
                        .frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false)
                .help("Previous year (←)")

                Text(String(state.year))
                    .font(Mono.font(13, .heavy))
                    .foregroundStyle(p.text)
                    .frame(minWidth: 44)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { state.year = Day.currentYear }
                    .help("Double-click to jump to this year")

                Button { state.year += 1 } label: {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .heavy))
                        .frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false)
                .help("Next year (→)")
            }
            .foregroundStyle(p.text)
            .overlay(Rectangle().strokeBorder(p.line, lineWidth: 2))

            Button {
                Appearance.set(appearance.next)
                appearanceRaw = Appearance.current.rawValue
            } label: {
                Image(systemName: appearance.symbol)
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).focusable(false)
            .foregroundStyle(p.text)
            .overlay(Rectangle().strokeBorder(p.line, lineWidth: 2))
            .help("Appearance: \(appearance.rawValue.capitalized)")

            if !compact {
                Button { state.showShortcuts = true } label: {
                    Text("?")
                        .font(Mono.font(12, .heavy))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false)
                .foregroundStyle(p.text)
                .overlay(Rectangle().strokeBorder(p.line, lineWidth: 2))
                .help("Keyboard shortcuts")
            }
        }
        .frame(height: TopBar.rowHeight)
        .padding(.leading, metrics.leadingInset)
        .padding(.trailing, compact ? 14 : 20)
        .padding(.top, topPad)
        .padding(.bottom, topPad + 6)
        .background(WindowDragArea())
        .background(p.background)
        .overlay(alignment: .bottom) { Rectangle().fill(p.line).frame(height: 2) }
    }
}
