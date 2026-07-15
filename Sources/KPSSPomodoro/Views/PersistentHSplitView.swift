import SwiftUI
import AppKit

extension Notification.Name {
    /// Broadcast to make every PersistentHSplitView clear its saved autosave
    /// state and snap back to `initialLeftFraction`.
    static let resetPersistentSplitViews = Notification.Name("resetPersistentSplitViews")
}

enum PersistentHSplitViewReset {
    /// Wipes autosaved divider frames for the given names and notifies all
    /// live split view controllers to re-lay themselves out.
    static func resetAll(autosaveNames: [String]) {
        for name in autosaveNames {
            UserDefaults.standard.removeObject(forKey: "NSSplitView Subview Frames \(name)")
        }
        NotificationCenter.default.post(name: .resetPersistentSplitViews, object: nil)
    }
}

/// A two-pane horizontal split view whose divider position persists across app
/// launches. Uses AppKit's NSSplitView `autosaveName` under the hood — the
/// divider offsets are stored in `NSSplitView Subview Frames <autosaveName>`
/// in UserDefaults, so relaunching restores the exact widths the user chose.
///
/// The initial (first-run) split is controlled by the `initialLeftFraction`
/// parameter; after that AppKit takes over and honors whatever the user drags.
struct PersistentHSplitView<First: View, Second: View>: NSViewControllerRepresentable {
    let autosaveName: String
    let firstMin: CGFloat
    let secondMin: CGFloat
    let initialLeftFraction: CGFloat
    let first: First
    let second: Second

    init(autosaveName: String,
         firstMin: CGFloat = 200,
         secondMin: CGFloat = 300,
         initialLeftFraction: CGFloat = 0.35,
         @ViewBuilder first: () -> First,
         @ViewBuilder second: () -> Second) {
        self.autosaveName = autosaveName
        self.firstMin = firstMin
        self.secondMin = secondMin
        self.initialLeftFraction = initialLeftFraction
        self.first = first()
        self.second = second()
    }

    func makeNSViewController(context: Context) -> NSSplitViewController {
        let controller = _AutosavingSplitViewController(autosaveName: autosaveName,
                                                       initialLeftFraction: initialLeftFraction)
        controller.splitView.dividerStyle = .thin
        controller.splitView.isVertical = true

        let host1 = NSHostingController(rootView: first)
        let item1 = NSSplitViewItem(viewController: host1)
        item1.minimumThickness = firstMin
        item1.holdingPriority = NSLayoutConstraint.Priority(260)
        controller.addSplitViewItem(item1)

        let host2 = NSHostingController(rootView: second)
        let item2 = NSSplitViewItem(viewController: host2)
        item2.minimumThickness = secondMin
        item2.holdingPriority = NSLayoutConstraint.Priority(250)
        controller.addSplitViewItem(item2)

        // Setting autosaveName after items are added is important — AppKit
        // restores the saved frames when the split view has children.
        controller.splitView.autosaveName = autosaveName

        return controller
    }

    func updateNSViewController(_ controller: NSSplitViewController, context: Context) {
        guard controller.splitViewItems.count == 2,
              let host1 = controller.splitViewItems[0].viewController as? NSHostingController<First>,
              let host2 = controller.splitViewItems[1].viewController as? NSHostingController<Second>
        else { return }
        host1.rootView = first
        host2.rootView = second
    }
}

/// NSSplitViewController that applies a sensible initial divider position on
/// first launch (when there's no saved autosave state yet), then delegates
/// persistence to AppKit.
private final class _AutosavingSplitViewController: NSSplitViewController {
    private let autosaveKey: String
    private let initialLeftFraction: CGFloat
    private var didApplyInitialLayout = false

    init(autosaveName: String, initialLeftFraction: CGFloat) {
        self.autosaveKey = "NSSplitView Subview Frames \(autosaveName)"
        self.initialLeftFraction = initialLeftFraction
        super.init(nibName: nil, bundle: nil)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReset),
            name: .resetPersistentSplitViews,
            object: nil
        )
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        applyInitialLayoutIfNeeded()
    }

    private func applyInitialLayoutIfNeeded() {
        guard !didApplyInitialLayout else { return }
        let width = splitView.bounds.width
        guard width > 0 else { return }
        didApplyInitialLayout = true

        if UserDefaults.standard.object(forKey: autosaveKey) == nil {
            let leftWidth = max(1, width * initialLeftFraction)
            splitView.setPosition(leftWidth, ofDividerAt: 0)
        }
    }

    @objc private func handleReset() {
        // Force reapplying the initial fraction now that the autosave key
        // has been cleared upstream.
        didApplyInitialLayout = false
        let width = splitView.bounds.width
        if width > 0 {
            let leftWidth = max(1, width * initialLeftFraction)
            splitView.setPosition(leftWidth, ofDividerAt: 0)
            didApplyInitialLayout = true
        }
    }
}
