import AppKit
import SwiftUI
import UserNotifications
import WhatsUpCore

extension Notification.Name {
    static let whatsupOpenMonitor = Notification.Name("WhatsUpOpenMonitorWindow")
}

/// Bridges macOS `UNUserNotificationCenterDelegate` callbacks (which arrive off-main-actor)
/// cleanly into `@MainActor` navigation so clicking any Watchdog notification opens WhatsUp
/// straight to the offending spike in History.
final class WatchdogNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let onRoute: @MainActor @Sendable (WatchdogNotificationRoute) -> Void

    init(onRoute: @escaping @MainActor @Sendable (WatchdogNotificationRoute) -> Void) {
        self.onRoute = onRoute
        super.init()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if notification.request.content.sound != nil {
            completionHandler([.banner, .list, .sound])
        } else {
            completionHandler([.banner, .list])
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let route = WatchdogNotificationRoute.from(userInfo: response.notification.request.content.userInfo)
        let handler = onRoute
        if let route {
            Task { @MainActor in
                handler(route)
            }
        }
        completionHandler()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var shouldOpenMonitorOnLaunch: Bool = true
    weak var store: MonitorStore?
    private var notificationDelegate: WatchdogNotificationDelegate?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureNotificationCenter()

        if shouldOpenMonitorOnLaunch {
            NSApp.setActivationPolicy(.regular)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .whatsupOpenMonitor, object: nil)
            }
        } else {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func configureNotificationCenter() {
        guard MonitorStore.supportsUserNotifications else { return }
        let delegate = WatchdogNotificationDelegate { [weak self] route in
            self?.handleNotificationRoute(route)
        }
        self.notificationDelegate = delegate

        let center = UNUserNotificationCenter.current()
        center.delegate = delegate

        let inspectHistory = UNNotificationAction(
            identifier: WatchdogNotificationRoute.inspectHistoryActionIdentifier,
            title: "Inspect Spike in History",
            options: [.foreground]
        )
        let runawayCategory = UNNotificationCategory(
            identifier: WatchdogNotificationRoute.runawayCategoryIdentifier,
            actions: [inspectHistory],
            intentIdentifiers: [],
            options: []
        )
        let orphanCategory = UNNotificationCategory(
            identifier: WatchdogNotificationRoute.orphanCategoryIdentifier,
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([runawayCategory, orphanCategory])
    }

    private func handleNotificationRoute(_ route: WatchdogNotificationRoute) {
        shouldOpenMonitorOnLaunch = true
        store?.handleNotificationRoute(route)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .whatsupOpenMonitor, object: nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NotificationCenter.default.post(name: .whatsupOpenMonitor, object: nil)
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct WhatsUpApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: MonitorStore
    @Environment(\.openWindow) private var openWindow

    init() {
        let s = MonitorStore()
        _store = State(initialValue: s)
        appDelegate.store = s
        #if DEBUG
        if ScreenshotCaptureHarness.outputDir != nil {
            appDelegate.shouldOpenMonitorOnLaunch = false
            ScreenshotCaptureHarness.runIfRequested(store: s)
            return
        }
        #endif
        appDelegate.shouldOpenMonitorOnLaunch = s.showWindowOnLaunch
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarOverlayView(store: store) {
                openMonitor()
            }
        } label: {
            menuBarLabel
                .onReceive(NotificationCenter.default.publisher(for: .whatsupOpenMonitor)) { _ in
                    openMonitor()
                }
        }
        .menuBarExtraStyle(.window)

        Window("WhatsUp", id: "monitor") {
            MainMonitorView(store: store)
                .frame(minWidth: 1020, minHeight: 620)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Monitor") {
                Button("Open Monitor") {
                    openMonitor()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Command Palette") {
                    openMonitor()
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.showCommandPalette.toggle()
                    }
                }
                .keyboardShortcut("k", modifiers: [.command])

                Button("Refresh") {
                    Task { await store.refreshNow(forcePorts: true) }
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button(store.isPaused ? "Resume" : "Pause") {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.isPaused.toggle()
                    }
                }
                .keyboardShortcut("p", modifiers: [.command])

                Button(store.showSidebar ? "Hide Sidebar" : "Show Sidebar") {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.showSidebar.toggle()
                    }
                }
                .keyboardShortcut("\\", modifiers: [.command])

                Divider()

                ForEach(Array(MonitorTab.allCases.enumerated()), id: \.element.id) { idx, tab in
                    Button(tab.rawValue) {
                        openMonitor()
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.selectedTab = tab
                        }
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: [.command])
                }

                Divider()

                if store.frozenCount > 0 {
                    Button("Resume All Frozen (\(store.frozenCount))") {
                        store.resumeAllFrozen()
                    }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                } else {
                    Button("Quiet Mode — Freeze Heavy AI") {
                        store.freezeHeavySpawned()
                    }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                }

                Button("Save 30m History Snapshot") {
                    openMonitor()
                    store.saveHistoryToLibrary(useFullBuffer: true)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button("Export History Recording (.json)…") {
                    openMonitor()
                    store.exportHistoryToDisk(format: .json, useFullBuffer: true)
                }

                Button("Open Saved History…") {
                    openMonitor()
                    store.openHistoryFileFromDisk()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Copy Diagnostic Report") {
                    store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostic report")
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Divider()

                Button("Demo Data") {
                    store.showDemoData.toggle()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView(store: store)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
                .onDisappear {
                    if !store.isMonitorWindowVisible {
                        DispatchQueue.main.async {
                            let hasNormalWindow = NSApp.windows.contains {
                                $0.isVisible && $0.level == .normal && $0.canBecomeMain
                            }
                            if !hasNormalWindow {
                                NSApp.setActivationPolicy(.accessory)
                            }
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        let hasAlert = store.menuBarAlertDot && (
            !store.snapshot.orphanedProcesses.isEmpty ||
            store.snapshot.system.memoryPressureLevel == .critical ||
            store.activeRunawayAlert != nil
        )

        HStack(spacing: 4) {
            if store.menuBarMode == .miniGraph {
                MenuBarMiniGraphView(
                    cpuRatio: store.snapshot.aiNormalizedCPUPercent / 100.0,
                    ramRatio: store.snapshot.system.totalMemoryBytes > 0
                        ? Double(store.snapshot.aiTotalMemoryBytes) / Double(store.snapshot.system.totalMemoryBytes)
                        : 0
                )
            } else {
                Image(systemName: "waveform.path.ecg")
                    .symbolRenderingMode(.hierarchical)
            }

            if !store.menuBarTitle.isEmpty {
                Text(store.menuBarTitle)
                    .font(.system(size: 12, weight: .regular))
                    .monospacedDigit()
            }

            if hasAlert {
                Image(systemName: "circle.fill")
                    .font(.system(size: 5))
                    .foregroundStyle(.red)
            }
        }
    }

    private func openMonitor() {
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "monitor")
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// Crisp dual micro-bar graphic for the macOS menu bar (CPU & RAM AI utilization).
private struct MenuBarMiniGraphView: View {
    let cpuRatio: Double
    let ramRatio: Double

    var body: some View {
        let cpuH = max(2.0, min(12.0, cpuRatio * 12.0))
        let ramH = max(2.0, min(12.0, ramRatio * 12.0))
        HStack(alignment: .bottom, spacing: 2) {
            RoundedRectangle(cornerRadius: 1)
                .frame(width: 3.5, height: cpuH)
            RoundedRectangle(cornerRadius: 1)
                .frame(width: 3.5, height: ramH)
        }
        .frame(width: 11, height: 12, alignment: .bottom)
    }
}
