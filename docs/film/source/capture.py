from pathlib import Path

import shutil, sys
# Never patch a working tree. Only edit a new standalone copy.
repo = Path(sys.argv[1]).resolve()
out = Path(__file__).resolve().parents[1] / "work" / "demo-copy"
out.mkdir(parents=True, exist_ok=False)
for d in ("Sources", "Tests"):
    shutil.copytree(repo / d, out / d)
shutil.copy2(repo / "Package.swift", out)
p = out / Path("Sources/WhatsUpApp/ScreenshotCaptureHarness.swift")
s = p.read_text()
s = (
    s[: s.index("        // 3.")]
    + """        guard store.snapshot.isDemoData, let build = store.snapshot.aiProcesses.first(where: { $0.name == "cargo" }) else {return}
        store.selectedProcessIDs = [build.identity]
        store.inspectorTarget = .process(build.identity)
        for i in 3...4 {
            if i == 4 { guard store.snapshot.isDemoData else {return}; store.freeze(process: build); try? await Task.sleep(for: .seconds(3)) }
            await captureMainWindow(index:i,label:"cargo",store:store,appearance:.darkAqua,outputPath:"\\(outputDir)/build\\(i).png")
        }
        store.selectedProcessIDs.removeAll()
        store.inspectorTarget = nil
        store.selectedTab = .ports
        await captureMainWindow(index:5,label:"ports",store:store,appearance:.darkAqua,outputPath:"\\(outputDir)/ports.png")
    }

"""
    + s[s.index("    private static func captureMainWindow") :]
)
s = "import ScreenCaptureKit\n" + s
s = (
    s[: s.index("        await captureOrWait(index: index")]
    + """        do {
          let content = try await SCShareableContent.currentProcess
          if let win = content.windows.first(where: { $0.windowID == appWin.windowNumber }) {
            let filter = SCContentFilter(desktopIndependentWindow:win)
            let config = SCStreamConfiguration();config.width=Int(appW*2);config.height=Int(appH*2);config.ignoreShadowsSingleWindow=true;config.showsCursor=false
            let img = try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
            try NSBitmapImageRep(cgImage:img).representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:outputPath))
          }
        } catch { print(error) }
        if let v = appWin.contentView, let b = v.bitmapImageRepForCachingDisplay(in:v.bounds) {
          v.cacheDisplay(in:v.bounds,to:b);try? b.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:outputPath+".backup.png"))
        }
"""
    + s[s.index("        appWin.orderOut") :]
)
p.write_text(s)
