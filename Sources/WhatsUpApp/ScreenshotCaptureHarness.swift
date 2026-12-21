import AppKit
import ImageIO
import ScreenCaptureKit
import SwiftUI
import WhatsUpCore

#if DEBUG
@MainActor
enum ScreenshotCaptureHarness {
    static var outputDir: String? {
        let env = ProcessInfo.processInfo.environment["WHATSUP_CAPTURE_DIR"]
        return (env?.isEmpty == false) ? env : nil
    }

    static var isManualMode: Bool {
        ProcessInfo.processInfo.environment["WHATSUP_CAPTURE_MANUAL"] == "1"
    }

    static func runIfRequested(store: MonitorStore) {
        guard let dir = outputDir else { return }
        Task { @MainActor in
            await captureAll(store: store, outputDir: dir)
            NSApp.terminate(nil)
        }
    }

    private static func captureAll(store: MonitorStore, outputDir: String) async {
        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        // Enable Demo Mode and populate realistic 30-point sparkline history & recent activity
        store.showDemoData = true
        store.showSidebar = true
        store.sidebarWidth = 316
        store.tablePreset = .focused
        store.rowDensity = .comfortable
        store.telemetryWindow = .oneMin
        store.windowShowIdleProcesses = false
        store.searchQuery = ""
        store.showCommandPalette = false

        await store.refreshNow(forcePorts: true)
        try? await Task.sleep(for: .milliseconds(300))
        await store.refreshNow(forcePorts: true)
        try? await Task.sleep(for: .milliseconds(300))

        func configureAgentsTreeExpansion() {
            store.windowCollapsedGroupIDs.removeAll()
            store.windowExpandedSubgroupIDs.removeAll()
            for group in store.harnessTreeGroups {
                for agent in group.agents {
                    if agent.agentKind == .claudeCode || agent.agentKind == .codex {
                        store.windowExpandedSubgroupIDs.insert(agent.id)
                    }
                }
                for bucket in group.serviceBuckets {
                    if bucket.kind == .orphaned {
                        store.windowExpandedSubgroupIDs.insert(bucket.id)
                    }
                }
            }
        }

        // Hide any default SwiftUI windows
        for win in NSApp.windows {
            win.orderOut(nil)
        }

        // 1. Main App UI (Dark Mode) — Agents 3-Level Hierarchy + Overview
        store.selectedTab = .agents
        store.selectedProcessIDs.removeAll()
        store.inspectorTarget = nil
        configureAgentsTreeExpansion()

        await captureMainWindow(
            index: 1,
            label: "App UI — Agents & Overview (Dark)",
            store: store,
            appearance: .darkAqua,
            outputPath: "\(outputDir)/screenshot-1-agents-overview-dark.png"
        )

        // 2. Main App UI (Dark Mode) — Process Inspector, Lineage & Morphed CTAs
        store.selectedTab = .agents
        configureAgentsTreeExpansion()
        if let nextProc = store.snapshot.aiProcesses.first(where: { $0.commandLine.contains("next dev") }) {
            store.selectedProcessIDs = [nextProc.identity]
            store.inspectorTarget = .process(nextProc.identity)
        }

        await captureMainWindow(
            index: 2,
            label: "App UI — Process Inspector & Morphed CTAs (Dark)",
            store: store,
            appearance: .darkAqua,
            outputPath: "\(outputDir)/screenshot-2-inspector-lineage-dark.png"
        )

        // 3. Main App UI (Light Mode) — Models Attribution + Overview
        store.selectedTab = .models
        store.selectedProcessIDs.removeAll()
        store.inspectorTarget = nil
        store.windowCollapsedGroupIDs.removeAll()
        for modelGroup in store.modelGroups.dropFirst(3) {
            store.windowCollapsedGroupIDs.insert("model-\(modelGroup.id)")
        }

        await captureMainWindow(
            index: 3,
            label: "App UI — Models Attribution (Light)",
            store: store,
            appearance: .aqua,
            outputPath: "\(outputDir)/screenshot-3-models-light.png"
        )

        // 4. Menu Popover UI (Dark Mode) — Services, Arch Gauges, Orphan Guard & Ports
        store.popoverTab = .services
        store.popoverCollapsedAgentIDs.removeAll()
        store.popoverExpandedSubgroupIDs.removeAll()

        await capturePopover(
            index: 4,
            label: "Menu Popover — Services & Orphan Guard (Dark)",
            store: store,
            appearance: .darkAqua,
            outputPath: "\(outputDir)/screenshot-4-popover-services-dark.png"
        )

        // 5. Menu Popover UI (Light Mode) — Agents 3-Level Tree in Menu Bar
        store.popoverTab = .agents
        store.popoverCollapsedAgentIDs.removeAll()
        store.popoverExpandedSubgroupIDs.removeAll()
        for group in store.harnessTreeGroups {
            for agent in group.agents {
                if agent.agentKind == .claudeCode {
                    store.popoverExpandedSubgroupIDs.insert(agent.id)
                }
            }
        }

        await capturePopover(
            index: 5,
            label: "Menu Popover — Agents Tree (Light)",
            store: store,
            appearance: .aqua,
            outputPath: "\(outputDir)/screenshot-5-popover-agents-light.png"
        )

        // 6. Main App UI (Dark Mode) — 30m History Timeline + Peak CPU Attribution
        store.sidebarWidth = 352
        store.selectedTab = .history
        store.telemetryWindow = .thirtyMin
        store.historyBreakdownMode = .owners
        store.jumpToPeakCPUInHistory()

        await captureMainWindow(
            index: 6,
            label: "App UI — 30m History & Peak Attribution (Dark)",
            store: store,
            appearance: .darkAqua,
            outputPath: "\(outputDir)/screenshot-6-history-dark.png"
        )

        // 7. Main App UI (Light Mode) — 30m History Processes + Process Moment Detail
        store.selectedTab = .history
        store.telemetryWindow = .thirtyMin
        store.historyBreakdownMode = .processes
        store.jumpToPeakRAMInHistory()
        if let topProc = store.selectedHistoryPoint?.processes.max(by: { $0.memoryBytes < $1.memoryBytes }) {
            store.historySelectedProcessID = topProc.id
        }

        await captureMainWindow(
            index: 7,
            label: "App UI — 30m History Processes (Light)",
            store: store,
            appearance: .aqua,
            outputPath: "\(outputDir)/screenshot-7-history-light.png"
        )

        // 8. Main App UI (Dark Mode) — 30m History Window Summary + Moment Overview
        store.selectedTab = .history
        store.telemetryWindow = .thirtyMin
        store.historyBreakdownMode = .summary
        store.historySelectedProcessID = nil
        store.historySelectedOwnerID = nil

        await captureMainWindow(
            index: 8,
            label: "App UI — 30m History Window Summary (Dark)",
            store: store,
            appearance: .darkAqua,
            outputPath: "\(outputDir)/screenshot-8-history-summary-dark.png"
        )

        print("Done! All 8 real Liquid Glass screenshots saved to \(outputDir)")
    }

    private static func captureMainWindow(
        index: Int,
        label: String,
        store: MonitorStore,
        appearance name: NSAppearance.Name,
        outputPath: String
    ) async {
        let isDark = (name == .darkAqua)
        let nsAppearance = NSAppearance(named: name)
        NSApp.appearance = nsAppearance

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1512, height: 940)
        let appW: CGFloat = min(1220, screenFrame.width - 100)
        let appH: CGFloat = min(740, screenFrame.height - 80)
        let canvasW: CGFloat = min(appW + 140, screenFrame.width - 20)
        let canvasH: CGFloat = min(appH + 100, screenFrame.height - 20)

        let canvasX = round(screenFrame.midX - canvasW / 2)
        let canvasY = round(screenFrame.midY - canvasH / 2)
        let canvasRect = NSRect(x: canvasX, y: canvasY, width: canvasW, height: canvasH)

        let backdrop = NSWindow(
            contentRect: canvasRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        backdrop.isOpaque = true
        backdrop.hasShadow = false
        backdrop.level = .floating
        backdrop.ignoresMouseEvents = true
        backdrop.appearance = nsAppearance
        backdrop.contentView = NSHostingView(
            rootView: ShowcaseWallpaperBackdrop(isDark: isDark, showMenuBar: false, store: store)
                .environment(\.colorScheme, isDark ? .dark : .light)
        )
        backdrop.orderFrontRegardless()

        let appX = round(canvasRect.midX - appW / 2)
        let appY = round(canvasRect.midY - appH / 2)
        let appRect = NSRect(x: appX, y: appY, width: appW, height: appH)

        let appWin = NSWindow(
            contentRect: appRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        appWin.title = "WhatsUp"
        appWin.titleVisibility = .hidden
        appWin.titlebarAppearsTransparent = true
        appWin.isMovableByWindowBackground = true
        appWin.appearance = nsAppearance
        appWin.level = .statusBar
        appWin.contentView = NSHostingView(
            rootView: MainMonitorView(store: store)
                .frame(width: appW, height: appH)
                .environment(\.colorScheme, isDark ? .dark : .light)
        )
        appWin.setFrame(appRect, display: true)
        NSApp.activate(ignoringOtherApps: true)
        appWin.makeKeyAndOrderFront(nil)
        appWin.makeFirstResponder(nil)

        try? await Task.sleep(for: .milliseconds(450))
        NSApp.activate(ignoringOtherApps: true)
        appWin.makeKeyAndOrderFront(nil)
        appWin.makeFirstResponder(nil)
        try? await Task.sleep(for: .milliseconds(450))

        await captureOrWait(index: index, label: label, rect: canvasRect, window: appWin, outputPath: outputPath)

        appWin.orderOut(nil)
        backdrop.orderOut(nil)
        try? await Task.sleep(for: .milliseconds(200))
    }

    private static func capturePopover(
        index: Int,
        label: String,
        store: MonitorStore,
        appearance name: NSAppearance.Name,
        outputPath: String
    ) async {
        let isDark = (name == .darkAqua)
        let nsAppearance = NSAppearance(named: name)
        NSApp.appearance = nsAppearance

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1512, height: 940)

        let contentVC = NSHostingController(
            rootView: MenuBarOverlayView(store: store) {}
                .environment(\.colorScheme, isDark ? .dark : .light)
        )
        contentVC.view.appearance = nsAppearance
        contentVC.view.layoutSubtreeIfNeeded()
        let popW: CGFloat = 396
        let popH: CGFloat = max(500, min(680, ceil(contentVC.view.fittingSize.height)))
        contentVC.preferredContentSize = NSSize(width: popW, height: popH)

        let canvasW: CGFloat = 560
        let menuBarH: CGFloat = 34
        let topGap: CGFloat = 10
        let bottomPad: CGFloat = 54
        let canvasH: CGFloat = min(menuBarH + topGap + popH + bottomPad, screenFrame.height - 20)

        let canvasX = round(screenFrame.midX - canvasW / 2)
        let canvasY = round(screenFrame.midY - canvasH / 2)
        let canvasRect = NSRect(x: canvasX, y: canvasY, width: canvasW, height: canvasH)

        let backdrop = NSWindow(
            contentRect: canvasRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        backdrop.isOpaque = true
        backdrop.hasShadow = false
        backdrop.level = .floating
        backdrop.appearance = nsAppearance

        let container = NSView(frame: NSRect(origin: .zero, size: canvasRect.size))
        let bgHost = NSHostingView(
            rootView: ShowcaseWallpaperBackdrop(isDark: isDark, showMenuBar: true, store: store)
                .environment(\.colorScheme, isDark ? .dark : .light)
        )
        bgHost.frame = container.bounds
        bgHost.autoresizingMask = [.width, .height]
        container.addSubview(bgHost)

        // Anchor directly below the transparent Tahoe menu bar capsule pill
        let anchorView = NSView(frame: NSRect(x: round(canvasW / 2) - 4, y: canvasH - menuBarH - 2, width: 8, height: 2))
        container.addSubview(anchorView)

        backdrop.contentView = container
        NSApp.activate(ignoringOtherApps: true)
        backdrop.makeKeyAndOrderFront(nil)

        // Real macOS 26 NSPopover for authentic Liquid Glass chrome & behind-window refraction
        let popover = NSPopover()
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.appearance = nsAppearance
        popover.contentViewController = contentVC
        popover.contentSize = NSSize(width: popW, height: popH)
        popover.show(relativeTo: anchorView.bounds, of: anchorView, preferredEdge: .minY)

        if let popWindow = popover.contentViewController?.view.window {
            popWindow.level = .statusBar
            popWindow.appearance = nsAppearance
            NSApp.activate(ignoringOtherApps: true)
            popWindow.makeKeyAndOrderFront(nil)
            popWindow.makeFirstResponder(nil)
        }

        try? await Task.sleep(for: .milliseconds(450))
        // Clear any initial SwiftUI button focus ring (e.g. on AI CPU)
        if let popWindow = popover.contentViewController?.view.window {
            popWindow.makeFirstResponder(nil)
        }
        try? await Task.sleep(for: .milliseconds(500))

        await captureOrWait(index: index, label: label, rect: canvasRect, window: popover.contentViewController?.view.window, outputPath: outputPath)

        popover.close()
        backdrop.orderOut(nil)
        try? await Task.sleep(for: .milliseconds(200))
    }

    private static func captureOrWait(index: Int, label: String, rect: NSRect, window: NSWindow? = nil, outputPath: String) async {
        if isManualMode {
            print("[\(index)] Showing: \(label) — press Enter in terminal after taking your screenshot...")
            fflush(stdout)
            _ = readLine()
            return
        }

        // Self-capture via ScreenCaptureKit (`SCShareableContent.currentProcess`) — preserves native
        // macOS 26 Liquid Glass, Retina resolution, and traffic lights without needing Screen Recording permission.
        if let win = window {
            do {
                let content = try await SCShareableContent.currentProcess
                let targetID = CGWindowID(win.windowNumber)
                if let scWin = content.windows.first(where: { $0.windowID == targetID }) {
                    let filter = SCContentFilter(desktopIndependentWindow: scWin)
                    let config = SCStreamConfiguration()
                    let scale = Int(win.backingScaleFactor.rounded())
                    config.width = Int(win.frame.width) * max(1, scale)
                    config.height = Int(win.frame.height) * max(1, scale)
                    config.ignoreShadowsSingleWindow = false
                    config.showsCursor = false

                    let image = try await SCScreenshotManager.captureImage(
                        contentFilter: filter,
                        configuration: config
                    )
                    if let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
                        try png.write(to: URL(fileURLWithPath: outputPath))
                        print("[\(index)] Saved real ScreenCaptureKit screenshot \(outputPath)")
                        fflush(stdout)
                        return
                    }
                } else {
                    fputs("[\(index)] SCShareableContent.currentProcess did not find windowID \(targetID)\n", stderr)
                }
            } catch {
                fputs("[\(index)] ScreenCaptureKit capture failed: \(error.localizedDescription)\n", stderr)
            }
        }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? 982
        let qx = Int(round(rect.origin.x))
        let qy = Int(round(primaryHeight - rect.maxY))
        let qw = Int(round(rect.width))
        let qh = Int(round(rect.height))

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        proc.arguments = ["-x", "-o", "-R", "\(qx),\(qy),\(qw),\(qh)", outputPath]
        try? proc.run()
        proc.waitUntilExit()

        if proc.terminationStatus == 0 {
            print("[\(index)/5] Saved \(outputPath)")
        } else {
            fputs("[\(index)/5] screencapture failed (exit \(proc.terminationStatus)). Grant Screen Recording permission to your Terminal in System Settings -> Privacy & Security -> Screen & System Audio Recording, or re-run with WHATSUP_CAPTURE_MANUAL=1.\n", stderr)
        }
        fflush(stdout)
    }
}

/// Loads a built-in macOS wallpaper (Sonoma / Radial Sky Blue / Mac Blue) matching Dark/Light mode
/// so real macOS 26 Liquid Glass blur and refraction are unmistakably visible.
private enum WallpaperLoader {
    static func load(isDark: Bool) -> NSImage? {
        let candidates = [
            "/System/Library/Desktop Pictures/Sonoma.heic",
            "/System/Library/Desktop Pictures/Radial Sky Blue.heic",
            "/System/Library/Desktop Pictures/Mac Blue.heic"
        ]
        for path in candidates {
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path),
                  let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { continue }
            let count = CGImageSourceGetCount(src)
            guard count > 0 else { continue }
            // Dynamic HEIC wallpapers store Light at index 0 and Dark at index 1 (or last)
            let targetIndex = isDark ? min(1, count - 1) : 0
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 2880,
                kCGImageSourceCreateThumbnailWithTransform: true
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, targetIndex, opts as CFDictionary) {
                return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            }
        }
        return nil
    }
}

private struct ShowcaseWallpaperBackdrop: View {
    let isDark: Bool
    let showMenuBar: Bool
    var store: MonitorStore
    @State private var wallpaper: NSImage? = nil

    var body: some View {
        Color.clear
            .background {
                if let img = wallpaper ?? WallpaperLoader.load(isDark: isDark) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .overlay(
                            isDark
                                ? Color.black.opacity(0.14)
                                : Color.white.opacity(0.06)
                        )
                } else {
                    LinearGradient(
                        colors: isDark
                            ? [Color(red: 0.08, green: 0.14, blue: 0.28), Color(red: 0.05, green: 0.18, blue: 0.24)]
                            : [Color(red: 0.72, green: 0.85, blue: 0.98), Color(red: 0.88, green: 0.93, blue: 0.99)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .clipped()
            .overlay(alignment: .top) {
                // Transparent macOS Tahoe Menu Bar — no opaque strip, no bottom border,
                // wallpaper extends edge-to-edge with a Liquid Glass Capsule around the active item.
                if showMenuBar {
                    HStack(spacing: 11) {
                        Spacer()

                        // Active WhatsUp Menu Bar Item in a macOS Tahoe Liquid Glass Capsule
                        HStack(spacing: 5) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 12, weight: .semibold))
                            Text(store.menuBarTitle.isEmpty ? "10.0 GB · 21%" : store.menuBarTitle)
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                            Circle()
                                .fill(Color.red)
                                .frame(width: 5, height: 5)
                        }
                        .foregroundStyle(isDark ? Color.white : Color.black.opacity(0.90))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .glassEffect(.regular, in: Capsule())

                        HStack(spacing: 11) {
                            Image(systemName: "wifi")
                                .font(.system(size: 12, weight: .medium))
                            Image(systemName: "switch.2")
                                .font(.system(size: 12, weight: .medium))
                            Image(systemName: "battery.100percent")
                                .font(.system(size: 13, weight: .medium))
                            Text("Mon 21 Dec 12:31")
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                        }
                        .foregroundStyle(isDark ? Color.white.opacity(0.94) : Color.black.opacity(0.86))
                        .shadow(color: isDark ? Color.black.opacity(0.35) : Color.white.opacity(0.45), radius: 2, y: 0.5)
                        .padding(.trailing, 14)
                    }
                    .frame(height: 34)
                }
            }
            .ignoresSafeArea()
            .onAppear {
                if wallpaper == nil {
                    wallpaper = WallpaperLoader.load(isDark: isDark)
                }
            }
    }
}
#endif
