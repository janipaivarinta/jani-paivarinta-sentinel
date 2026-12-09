import AppKit
import ServiceManagement
import UserNotifications

@MainActor
final class Sentinel: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate, NSMenuItemValidation {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let summary = NSMenuItem(title: l10n("scanPreparing"), action: nil, keyEquivalent: "")
    private let checkedAt = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let details = NSMenuItem(title: l10n("showDetails"), action: #selector(showDetails), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: l10n("startAtLogin"), action: #selector(toggleLogin), keyEquivalent: "")
    private let checkNow = NSMenuItem(title: l10n("scanNow"), action: #selector(scan), keyEquivalent: "")
    private var timer: Timer?
    private var result: ScanResult?
    private var busy = false
    private var notificationPermissionResolved = false
    private var alerted: Set<String> = []
    private let checks: [any MalwareCheck] = [LawfulRAT()]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        for item in [summary, checkedAt, .separator(), checkNow, details, loginItem, .separator()] {
            if item.action != nil { item.target = self }
            menu.addItem(item)
        }
        let quit = NSMenuItem(title: l10n("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        statusItem.menu = menu
        refreshLogin()
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in
            Task { @MainActor in
                guard let self else { return }
                self.notificationPermissionResolved = true
                if let result = self.result { self.notifyIfNeeded(result) }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil
        )
        schedule()
        scan()
    }

    private func schedule() {
        timer?.invalidate()
        let timer = Timer(timeInterval: 900, target: self, selector: #selector(scan), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func wake() {
        schedule()
        scan()
    }

    @objc private func scan() {
        guard !busy else { return }
        busy = true
        summary.title = l10n("scanning")
        setIcon("shield", label: summary.title)
        let checks = self.checks
        Task {
            let scanned = await Task.detached(priority: .utility) {
                let home = FileManager.default.homeDirectoryForCurrentUser
                let applications = URL(fileURLWithPath: "/Applications", isDirectory: true)
                return checks.reduce(into: ScanResult()) { combined, check in
                    let partial = check.scan(home: home, applications: applications)
                    combined.findings += partial.findings
                    combined.errors += partial.errors
                }
            }.value
            finish(scanned)
        }
    }

    private func finish(_ scanned: ScanResult) {
        busy = false
        result = scanned
        let completedAt = Date()
        checkedAt.title = l10n("lastScan", completedAt.formatted(date: .abbreviated, time: .standard))
        if !scanned.findings.isEmpty {
            summary.title = l10n("possibleFindingsCount", scanned.findings.count)
            setIcon("exclamationmark.shield.fill", label: summary.title)
        } else if !scanned.errors.isEmpty {
            summary.title = l10n("incomplete")
            setIcon("exclamationmark.shield", label: summary.title)
        } else {
            summary.title = l10n("noFindings")
            setIcon("checkmark.shield", label: summary.title)
        }

        notifyIfNeeded(scanned)
    }

    private func notifyIfNeeded(_ scanned: ScanResult) {
        guard notificationPermissionResolved else { return }
        let current = Set(scanned.findings)
        if !current.subtracting(alerted).isEmpty {
            let content = UNMutableNotificationContent()
            content.title = l10n("possibleFindings")
            content.body = l10n("notificationBody")
            content.sound = .default
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            ) { _ in }
        }
        alerted = scanned.errors.isEmpty ? current : alerted.union(current)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    private func setIcon(_ symbol: String, label: String) {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "Jani Päivärinta Sentinel — \(label)"
    }

    @objc private func showDetails() {
        guard let result else { return }
        var sections = [summary.title, checkedAt.title]
        if !result.findings.isEmpty { sections.append(result.findings.joined(separator: "\n")) }
        if !result.errors.isEmpty {
            sections.append(l10n("unchecked") + "\n" + result.errors.joined(separator: "\n"))
        }
        present(title: "Jani Päivärinta Sentinel", message: sections.joined(separator: "\n\n"))
    }


    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem === details { return result != nil && !busy }
        if menuItem === checkNow { return !busy }
        if menuItem === loginItem { refreshLogin() }
        return true
    }

    private func refreshLogin() {
        let status = SMAppService.mainApp.status
        loginItem.state = status == .enabled || status == .requiresApproval ? .on : .off
        loginItem.title = status == .requiresApproval
            ? l10n("loginPending")
            : l10n("startAtLogin")
    }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            present(title: l10n("loginError"), message: error.localizedDescription)
        }
        refreshLogin()
    }

    private func present(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: l10n("close"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = Sentinel()
app.delegate = delegate
app.run()
