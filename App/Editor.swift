import AppKit
import SwiftUI

enum Service {
    static func job() throws -> Data? {
        guard FileManager.default.fileExists(atPath: Schedule.installed.path) else { return nil }
        return try Data(contentsOf: Schedule.installed)
    }

    static func loaded() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = ["print", "system/app.sitehours.scheduler"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit(); return p.terminationStatus == 0 } catch { return false }
    }

    static func apply(_ value: Schedule, previous: Data?) throws {
        guard try job() == previous else { throw Issue("Another copy changed the schedule. Reopen Site Hours to load the latest settings.") }
        let xml = String(decoding: try value.plist(), as: UTF8.self)
        try request(["install", Embedded.admin, Embedded.engine, xml])
        guard let data = try job(), try Schedule.read(data) == value, loaded() else {
            throw Issue("The service could not confirm the changes. Reopen Site Hours to check its status.")
        }
    }

    static func remove(previous: Data?) throws {
        guard try job() == previous else { throw Issue("Reopen Site Hours to load the latest settings.") }
        try request(["remove", Embedded.admin])
        guard try job() == nil, !loaded() else { throw Issue("Could not verify removal.") }
    }

    private static func request(_ arguments: [String]) throws {
        let p = Process(), errors = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        // The helper and the authorization script are compiled into this app.
        // Website data is a plist argument, never shell or AppleScript source.
        p.arguments = ["-e", Embedded.authorize] + arguments
        p.standardError = errors
        p.standardOutput = FileHandle.nullDevice
        try p.run()
        let diagnostic = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            if diagnostic.contains("(-128)") { throw CancellationError() }
            throw Issue("macOS couldn’t update the schedule.\n\n" + String(diagnostic.suffix(700)))
        }
    }
}

@MainActor final class Editor: ObservableObject {
    @Published var value = Schedule()
    @Published var original = Schedule()
    @Published var list = Group.work
    @Published var entry = ""
    @Published var errorText: String?
    @Published var saving = false
    @Published var active = false
    @Published var notice: String?
    @Published var readFailure: String?
    @Published var now = Date()
    private var previous: Data?
    private var clearNotice: Task<Void, Never>?

    var dirty: Bool { value != original || !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var validation: String? {
        if !active && value.work.isEmpty && value.personal.isEmpty && value.always.isEmpty && entry.isEmpty {
            return "Add a website to get started."
        }
        if value.days.isEmpty { return "Select at least one workday." }
        if value.start == value.end { return "Start and end times must be different." }
        return nil
    }
    var canSave: Bool { readFailure == nil && !saving && (dirty || !active) && validation == nil }

    init() { load() }
    func load() {
        do {
            previous = try Service.job()
            value = try Schedule.read(previous)
            original = value
            active = previous != nil && Service.loaded()
            readFailure = nil
            reset()
        } catch { readFailure = error.localizedDescription }
    }

    func reset() {
        value = original
        notice = nil
        entry = ""
        errorText = nil
    }
    func announce(_ text: String) {
        clearNotice?.cancel()
        notice = text
        clearNotice = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled { notice = nil }
        }
    }
    func select(_ g: Group) {
        guard g != list else { return }
        if !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !add() { return }
        errorText = nil
        list = g
    }
    @discardableResult func add() -> Bool {
        do {
            let site = try Schedule.domain(entry)
            if let g = value.group(for: site) {
                errorText = "Already in \(g.name)."
                return false
            }
            value[list].insert(site, at: 0)
            entry = ""
            errorText = nil
            return true
        } catch { errorText = error.localizedDescription; return false }
    }

    func toggleDay(_ number: Int) {
        if value.days.contains(number) { value.days.removeAll { $0 == number } }
        else { value.days.append(number); value.days.sort() }
    }

    func remove() {
        guard !saving else { return }
        guard previous != nil else { announce("No installed schedule"); return }
        let dialog = NSAlert()
        dialog.messageText = "Remove the schedule from this Mac?"
        dialog.informativeText = "This stops automatic blocking and removes all Site Hours lists. Other hosts file entries will stay in place."
        dialog.addButton(withTitle: "Cancel")
        dialog.addButton(withTitle: "Remove Schedule")
        guard dialog.runModal() == .alertSecondButtonReturn else { return }
        let old = previous
        saving = true
        Task {
            defer { saving = false }
            do {
                try await Task.detached { try Service.remove(previous: old) }.value
                load()
                announce("Schedule removed")
            } catch is CancellationError {
                announce("Removal cancelled")
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    func save() {
        guard canSave else { return }
        if !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !add() { return }
        let proposed = value, old = previous
        saving = true
        Task {
            defer { saving = false }
            do {
                try await Task.detached { try Service.apply(proposed, previous: old) }.value
                load()
                announce("Schedule saved")
            } catch is CancellationError {
                announce("Save cancelled")
            } catch {
                let alert = NSAlert(error: error)
                alert.runModal()
            }
        }
    }
}
