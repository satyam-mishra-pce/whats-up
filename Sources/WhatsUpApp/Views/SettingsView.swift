import ServiceManagement
import SwiftUI
import WhatsUpCore

struct SettingsView: View {
    @Bindable var store: MonitorStore
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    @State private var selectedTab: Int

    init(store: MonitorStore, initialTab: Int = 0) {
        self.store = store
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(0)

            menuBarTab
                .tabItem { Label("Menu Bar", systemImage: "menubar.rectangle") }
                .tag(1)

            watchdogsTab
                .tabItem { Label("Watchdogs", systemImage: "bell.badge") }
                .tag(2)

            privacyTab
                .tabItem { Label("Privacy", systemImage: "hand.raised") }
                .tag(3)
        }
        .frame(width: 560, height: 472)
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("Startup & Sampling") {
                Toggle("Launch WhatsUp at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }

                Toggle("Open Monitor window on launch", isOn: $store.showWindowOnLaunch)

                Picker("Polling interval", selection: $store.pollingInterval) {
                    Text("0.5s (Fast)").tag(0.5)
                    Text("1.0s").tag(1.0)
                    Text("1.5s (Balanced)").tag(1.5)
                    Text("2.0s").tag(2.0)
                    Text("5.0s (Low power)").tag(5.0)
                }
                .onChange(of: store.pollingInterval) { _, _ in
                    store.startPolling()
                }
            }

            Section("Workspace Table") {
                Picker("Column preset", selection: $store.tablePreset) {
                    ForEach(TablePreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                Picker("Row density", selection: $store.rowDensity) {
                    ForEach(RowDensity.allCases) { density in
                        Text(density.rawValue).tag(density)
                    }
                }
                Toggle("Alternating striped rows (Finder style)", isOn: $store.showStripedRows)
                Toggle("Show bottom status & quick-ports bar", isOn: $store.showBottomStatusBar)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Menu Bar Tab

    private var menuBarTab: some View {
        Form {
            Section("Live Preview") {
                HStack {
                    Spacer()
                    HStack(spacing: 5) {
                        if store.menuBarMode == .miniGraph {
                            HStack(alignment: .bottom, spacing: 2) {
                                RoundedRectangle(cornerRadius: 1).frame(width: 3.5, height: 9)
                                RoundedRectangle(cornerRadius: 1).frame(width: 3.5, height: 6)
                            }
                        } else {
                            Image(systemName: "waveform.path.ecg")
                        }
                        if !store.menuBarTitle.isEmpty {
                            Text(store.menuBarTitle)
                                .font(.system(size: 12))
                                .monospacedDigit()
                        }
                        if store.menuBarAlertDot {
                            Circle().fill(Palette.orphan).frame(width: 5, height: 5)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                    Spacer()
                }
                .padding(.vertical, 4)
            }

            Section("Display") {
                Picker("Menu bar format", selection: $store.menuBarMode) {
                    ForEach(MenuBarDisplayMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                Toggle("Show subtle alert dot on orphans or high pressure", isOn: $store.menuBarAlertDot)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Watchdogs Tab

    private var watchdogsTab: some View {
        Form {
            Section("Orphan Guard") {
                Toggle("Alert when orphaned AI processes persist", isOn: $store.watchdogOrphanAlertEnabled)
                    .onChange(of: store.watchdogOrphanAlertEnabled) { _, enabled in
                        if enabled { store.requestWatchdogNotificationPermission() }
                    }

                Toggle("Automatically clean idle orphans after grace period", isOn: $store.watchdogAutoCleanOrphans)
                    .onChange(of: store.watchdogAutoCleanOrphans) { _, enabled in
                        if enabled { store.requestWatchdogNotificationPermission() }
                    }

                Picker("Grace period", selection: $store.watchdogOrphanDelayMinutes) {
                    Text("2 minutes").tag(2)
                    Text("5 minutes").tag(5)
                    Text("15 minutes").tag(15)
                }
                .disabled(!store.watchdogOrphanAlertEnabled && !store.watchdogAutoCleanOrphans)

                Text("Auto-clean only terminates detached AI children using less than 1% CPU that are not frozen.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section("Runaway Workload Guard") {
                Toggle("Alert on sustained high AI CPU", isOn: $store.watchdogRunawayCPUEnabled)
                    .onChange(of: store.watchdogRunawayCPUEnabled) { _, enabled in
                        if enabled { store.requestWatchdogNotificationPermission() }
                    }

                Picker("CPU threshold", selection: $store.watchdogRunawayCPUThreshold) {
                    Text("40% of Mac").tag(40.0)
                    Text("60% of Mac").tag(60.0)
                    Text("80% of Mac").tag(80.0)
                }
                .disabled(!store.watchdogRunawayCPUEnabled)

                Picker("Sustained for", selection: $store.watchdogRunawaySustainMinutes) {
                    Text("1 minute").tag(1)
                    Text("2 minutes").tag(2)
                    Text("5 minutes (Quiet)").tag(5)
                    Text("10 minutes").tag(10)
                }
                .disabled(!store.watchdogRunawayCPUEnabled)

                Toggle("Play notification sound", isOn: $store.watchdogRunawaySoundEnabled)
                    .disabled(!store.watchdogRunawayCPUEnabled)

                HStack {
                    Text("Quiet by default — waits \(store.watchdogRunawaySustainMinutes) \(store.watchdogRunawaySustainMinutes == 1 ? "minute" : "minutes") before alerting so normal builds don't set it off. Clicking an alert jumps straight to the spike in History.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 10)
                    Button("Test Alert") {
                        store.sendTestRunawayAlert()
                    }
                    .controlSize(.small)
                    .disabled(!store.watchdogRunawayCPUEnabled)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Privacy Tab

    private var privacyTab: some View {
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

        return Form {
            Section("Attribution & Privacy") {
                Toggle("Read local model config & session metadata", isOn: $store.readSessionLogs)
                Text("WhatsUp never reads API keys, tokens, or prompt contents — only whitelisted model names and non-secret harness markers (e.g. HERDR_PANE_ID, T3CODE_THREAD_ID).")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Toggle("Preview with demo data", isOn: $store.showDemoData)
            }

            Section("Hardware & Diagnostics") {
                LabeledContent("Version", value: "WhatsUp \(appVersion) (Open Source · MIT)")
                LabeledContent("Chip", value: store.snapshot.system.chipName)
                LabeledContent("Cores", value: "\(store.snapshot.system.coreCount)")
                LabeledContent("Memory", value: MetricFormat.bytes(store.snapshot.system.totalMemoryBytes))
                LabeledContent("Rolling History", value: "Up to 30m (\(store.history.count) samples · \(store.savedHistorySummaries.count) saved)")
                HStack {
                    Button("Copy Diagnostic Snapshot (Markdown)") {
                        store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostic report")
                    }
                    Button("Reveal Saved History Folder") {
                        store.revealSavedHistoryFolder()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
