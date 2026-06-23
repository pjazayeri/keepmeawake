import AppKit
import IOKit.pwr_mgt

// MARK: - Awake Manager

/// Wraps an IOKit power-management assertion that prevents the system and
/// display from going to sleep, plus an optional auto-expiry timer.
final class AwakeManager {
    private var assertionID: IOPMAssertionID = 0
    private var isActive = false

    private(set) var endDate: Date?
    private var expiryTimer: Timer?

    /// Called whenever the awake state changes (start / stop / expiry) so the
    /// UI can refresh. Also fired every second while active for the countdown.
    var onChange: (() -> Void)?

    var isRunning: Bool { isActive }

    /// Start keeping the Mac awake. `duration == nil` means stay awake until
    /// manually turned off.
    func start(duration: TimeInterval?) {
        stop() // clear any existing assertion / timer first

        let reason = "KeepMeAwake is preventing sleep" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )

        guard result == kIOReturnSuccess else {
            NSLog("KeepMeAwake: failed to create power assertion (\(result))")
            return
        }

        isActive = true

        if let duration, duration > 0 {
            endDate = Date().addingTimeInterval(duration)
            // Tick every second to drive the live countdown in the menu.
            let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                guard let self else { return }
                if let end = self.endDate, Date() >= end {
                    self.stop()
                } else {
                    self.onChange?()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            expiryTimer = timer
        } else {
            endDate = nil
        }

        onChange?()
    }

    func stop() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        endDate = nil

        if isActive {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
            isActive = false
        }

        onChange?()
    }

    /// Seconds remaining, or nil when running indefinitely / stopped.
    var remaining: TimeInterval? {
        guard let endDate else { return nil }
        return max(0, endDate.timeIntervalSinceNow)
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let awake = AwakeManager()

    // Selectable durations shown in the menu (label, seconds).
    private let durations: [(String, TimeInterval?)] = [
        ("15 Minutes", 15 * 60),
        ("30 Minutes", 30 * 60),
        ("1 Hour", 1 * 3600),
        ("2 Hours", 2 * 3600),
        ("3 Hours", 3 * 3600),
        ("4 Hours", 4 * 3600),
        ("8 Hours", 8 * 3600),
        ("Until Turned Off", nil),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        awake.onChange = { [weak self] in
            DispatchQueue.main.async { self?.refresh() }
        }
        refresh()
    }

    // MARK: UI

    private func refresh() {
        updateButton()
        rebuildMenu()
    }

    private func updateButton() {
        guard let button = statusItem.button else { return }

        if awake.isRunning {
            let symbol = NSImage(systemSymbolName: "cup.and.saucer.fill",
                                 accessibilityDescription: "Awake")
            button.image = symbol
            if let remaining = awake.remaining {
                button.title = " " + format(remaining)
            } else {
                button.title = " ∞"
            }
        } else {
            let symbol = NSImage(systemSymbolName: "cup.and.saucer",
                                 accessibilityDescription: "Sleep allowed")
            button.image = symbol
            button.title = ""
        }
        button.imagePosition = .imageLeading
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        // Status header
        let statusLine: String
        if awake.isRunning {
            if let remaining = awake.remaining {
                statusLine = "Awake — \(format(remaining)) left"
            } else {
                statusLine = "Awake — until turned off"
            }
        } else {
            statusLine = "Sleep allowed"
        }
        let header = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        if awake.isRunning {
            let off = NSMenuItem(title: "Turn Off", action: #selector(turnOff),
                                 keyEquivalent: "")
            off.target = self
            menu.addItem(off)
            menu.addItem(.separator())
        }

        let label = NSMenuItem(title: awake.isRunning ? "Restart for:" : "Keep awake for:",
                               action: nil, keyEquivalent: "")
        label.isEnabled = false
        menu.addItem(label)

        for (index, item) in durations.enumerated() {
            let menuItem = NSMenuItem(title: item.0,
                                      action: #selector(selectDuration(_:)),
                                      keyEquivalent: "")
            menuItem.target = self
            menuItem.tag = index
            menu.addItem(menuItem)
        }

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit KeepMeAwake", action: #selector(quit),
                              keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    // MARK: Actions

    @objc private func selectDuration(_ sender: NSMenuItem) {
        let (_, seconds) = durations[sender.tag]
        awake.start(duration: seconds)
    }

    @objc private func turnOff() {
        awake.stop()
    }

    @objc private func quit() {
        awake.stop()
        NSApp.terminate(nil)
    }

    // MARK: Helpers

    /// Format seconds as H:MM:SS or M:SS.
    private func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Entry point

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu-bar only, no Dock icon
app.run()
