import AppKit
import SwiftUI

/// Reports whether the menu bar window is open. `onAppear`/`onDisappear` are unreliable for
/// `MenuBarExtra(.window)` because the window is reused, so this watches its key state instead.
struct PopoverVisibilityReader: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> VisibilityTrackingView {
        VisibilityTrackingView(onChange: onChange)
    }

    func updateNSView(_ view: VisibilityTrackingView, context: Context) {
        view.onChange = onChange
    }
}

final class VisibilityTrackingView: NSView {
    var onChange: (Bool) -> Void
    private var observers: [NSObjectProtocol] = []

    init(onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeObservers()
        guard let window else {
            return
        }
        observe(NSWindow.didBecomeKeyNotification, of: window, isVisible: true)
        observe(NSWindow.didResignKeyNotification, of: window, isVisible: false)
        onChange(window.isKeyWindow)
    }

    private func observe(_ name: Notification.Name, of window: NSWindow, isVisible: Bool) {
        let observer = NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated {
                self?.onChange(isVisible)
            }
        }
        observers.append(observer)
    }

    private func removeObservers() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }
}
