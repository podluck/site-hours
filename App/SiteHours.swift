import AppKit
import SwiftUI

@main @MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private let model = Editor()

    static func main() {
        let app = NSApplication.shared
        let controller = App()
        app.setActivationPolicy(.regular)
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let main = NSMenu()
        main.addItem(withTitle: "About Site Hours", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        main.addItem(.separator())
        let removeItem = main.addItem(withTitle: "Remove Schedule…", action: #selector(removeSchedule), keyEquivalent: "")
        removeItem.target = self
        main.addItem(.separator())
        main.addItem(withTitle: "Hide Site Hours", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        main.addItem(withTitle: "Quit Site Hours", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let appItem = NSMenuItem()
        menu.addItem(appItem); appItem.submenu = main
        let edit = NSMenu(title: "Edit")
        for (name, action, key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let editItem = NSMenuItem()
        menu.addItem(editItem); editItem.submenu = edit
        let winMenu = NSMenu(title: "Window")
        winMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let winItem = NSMenuItem()
        menu.addItem(winItem); winItem.submenu = winMenu
        NSApp.mainMenu = menu

        let content = NSHostingView(rootView: EditorView(model: model))
        window = NSWindow(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                          styleMask: [.titled,.closable,.miniaturizable], backing: .buffered, defer: false)
        window.title = "Site Hours"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .textBackgroundColor
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.setContentSize(content.fittingSize)
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeFirstResponder(nil)
    }

    @objc private func removeSchedule() { model.remove() }

    private func mayClose() -> Bool {
        guard !model.saving else { return false }
        guard model.dirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Discard your changes?"
        alert.informativeText = "Your saved schedule will keep running."
        alert.addButton(withTitle: "Keep Editing")
        alert.addButton(withTitle: "Discard Changes")
        guard alert.runModal() == .alertSecondButtonReturn else { return false }
        model.reset()
        return true
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { mayClose() }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        mayClose() ? .terminateNow : .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
