#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="WhatsUp"
APP_VERSION="1.1.1"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BUILD_DMG=false

for arg in "$@"; do
  case "$arg" in
    --dmg) BUILD_DMG=true ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

echo "→ Building $APP_NAME $APP_VERSION (release)..."
cd "$ROOT_DIR"
swift build -c release

BIN_PATH="$ROOT_DIR/.build/release/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "✗ Expected binary at $BIN_PATH" >&2
  exit 1
fi

echo "→ Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate precision macOS Tahoe obsidian-glass app icon (.icns) using CoreGraphics
ICONSET_DIR="$DIST_DIR/${APP_NAME}.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import CoreGraphics
import Foundation

let iconsetPath = CommandLine.arguments[1]
let sizes: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func squirclePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    // Continuous macOS Tahoe-style superellipse rounded rect
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    return path.cgPath
}

for item in sizes {
    let s = CGFloat(item.px)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: item.px,
        pixelsHigh: item.px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.setShouldAntialias(true)
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    let cs = CGColorSpaceCreateDeviceRGB()

    // macOS icon grid geometry (~9.8% inset, crisp ambient shadow)
    let inset = s * 0.098
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let outerPath = squirclePath(in: rect, radius: radius)

    // 1. Grounded Dock / Finder soft shadow
    if s >= 32 {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.022),
            blur: s * 0.045,
            color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
        )
        ctx.setFillColor(CGColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0))
        ctx.addPath(outerPath)
        ctx.fillPath()
        ctx.restoreGState()
    }

    // Clip all interior layers to the squircle
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()

    // 2. Obsidian anodized glass base gradient (calm graphite-black, zero neon slop)
    let bgColors = [
        CGColor(red: 0.155, green: 0.168, blue: 0.195, alpha: 1.0),
        CGColor(red: 0.095, green: 0.104, blue: 0.125, alpha: 1.0),
        CGColor(red: 0.052, green: 0.058, blue: 0.072, alpha: 1.0)
    ] as CFArray
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )

    // 3. Soft overhead studio glass dome sheen
    let sheenColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.13),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.03),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    ] as CFArray
    let sheenGrad = CGGradient(colorsSpace: cs, colors: sheenColors, locations: [0.0, 0.45, 1.0])!
    ctx.drawRadialGradient(
        sheenGrad,
        startCenter: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.08),
        startRadius: 0,
        endCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.10),
        endRadius: rect.width * 0.72,
        options: []
    )

    // 4. Subtle recessed instrument face & hairlines (visible cleanly at >= 64px)
    let faceInset = rect.width * 0.068
    let faceRect = rect.insetBy(dx: faceInset, dy: faceInset)
    let facePath = squirclePath(in: faceRect, radius: faceRect.width * 0.175)
    ctx.saveGState()
    ctx.addPath(facePath)
    ctx.setFillColor(CGColor(red: 0.04, green: 0.045, blue: 0.058, alpha: 0.52))
    ctx.fillPath()
    ctx.addPath(facePath)
    ctx.clip()

    // Whisper-subtle dual optical aura (CPU blue left-center + Memory green right-center)
    let blueAura = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 0.24),
            CGColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        blueAura,
        startCenter: CGPoint(x: faceRect.minX + faceRect.width * 0.42, y: faceRect.midY + faceRect.height * 0.06),
        startRadius: 0,
        endCenter: CGPoint(x: faceRect.minX + faceRect.width * 0.42, y: faceRect.midY + faceRect.height * 0.06),
        endRadius: faceRect.width * 0.52,
        options: []
    )

    let greenAura = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 0.18),
            CGColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        greenAura,
        startCenter: CGPoint(x: faceRect.minX + faceRect.width * 0.68, y: faceRect.midY - faceRect.height * 0.08),
        startRadius: 0,
        endCenter: CGPoint(x: faceRect.minX + faceRect.width * 0.68, y: faceRect.midY - faceRect.height * 0.08),
        endRadius: faceRect.width * 0.46,
        options: []
    )

    // Delicate precision baseline & telemetry grid (only at >= 64px)
    if s >= 64 {
        let gridStroke = max(0.75, s * 0.0022)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.055))
        ctx.setLineWidth(gridStroke)
        for frac in [0.28, 0.50, 0.72] as [CGFloat] {
            let y = faceRect.minY + faceRect.height * frac
            ctx.move(to: CGPoint(x: faceRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: faceRect.maxX, y: y))
        }
        ctx.strokePath()
    }

    // 5. Secondary Memory Telemetry Curve (Apple systemGreen #30D158 — calm depth echo)
    let memWave = CGMutablePath()
    let mY0 = faceRect.minY + faceRect.height * 0.40
    memWave.move(to: CGPoint(x: faceRect.minX - faceRect.width * 0.04, y: mY0))
    memWave.addCurve(
        to: CGPoint(x: faceRect.minX + faceRect.width * 0.36, y: faceRect.minY + faceRect.height * 0.48),
        control1: CGPoint(x: faceRect.minX + faceRect.width * 0.14, y: mY0),
        control2: CGPoint(x: faceRect.minX + faceRect.width * 0.24, y: faceRect.minY + faceRect.height * 0.50)
    )
    memWave.addCurve(
        to: CGPoint(x: faceRect.minX + faceRect.width * 0.66, y: faceRect.minY + faceRect.height * 0.59),
        control1: CGPoint(x: faceRect.minX + faceRect.width * 0.48, y: faceRect.minY + faceRect.height * 0.46),
        control2: CGPoint(x: faceRect.minX + faceRect.width * 0.56, y: faceRect.minY + faceRect.height * 0.62)
    )
    memWave.addCurve(
        to: CGPoint(x: faceRect.maxX + faceRect.width * 0.04, y: faceRect.minY + faceRect.height * 0.52),
        control1: CGPoint(x: faceRect.minX + faceRect.width * 0.78, y: faceRect.minY + faceRect.height * 0.56),
        control2: CGPoint(x: faceRect.minX + faceRect.width * 0.88, y: faceRect.minY + faceRect.height * 0.52)
    )

    // Soft translucent emerald fill under Memory curve
    let memArea = memWave.mutableCopy()!
    memArea.addLine(to: CGPoint(x: faceRect.maxX + faceRect.width * 0.04, y: faceRect.minY))
    memArea.addLine(to: CGPoint(x: faceRect.minX - faceRect.width * 0.04, y: faceRect.minY))
    memArea.closeSubpath()
    ctx.saveGState()
    ctx.addPath(memArea)
    ctx.clip()
    let memFill = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 0.22),
            CGColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        memFill,
        start: CGPoint(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.62),
        end: CGPoint(x: faceRect.midX, y: faceRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Memory curve crisp stroke
    ctx.addPath(memWave)
    ctx.setStrokeColor(CGColor(red: 0.22, green: 0.85, blue: 0.42, alpha: 0.68))
    ctx.setLineWidth(max(1.25, s * 0.022))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    // 6. Primary Hero Telemetry Pulse Wave (Sculpted smooth Bezier + Blue optical glow + Pearl-White core)
    let px = { (f: CGFloat) -> CGFloat in faceRect.minX + faceRect.width * f }
    let py = { (f: CGFloat) -> CGFloat in faceRect.minY + faceRect.height * f }

    let pulse = CGMutablePath()
    pulse.move(to: CGPoint(x: px(0.08), y: py(0.50)))
    pulse.addLine(to: CGPoint(x: px(0.24), y: py(0.50)))
    pulse.addCurve(
        to: CGPoint(x: px(0.39), y: py(0.79)),
        control1: CGPoint(x: px(0.295), y: py(0.50)),
        control2: CGPoint(x: px(0.335), y: py(0.79))
    )
    pulse.addCurve(
        to: CGPoint(x: px(0.53), y: py(0.21)),
        control1: CGPoint(x: px(0.445), y: py(0.79)),
        control2: CGPoint(x: px(0.475), y: py(0.21))
    )
    pulse.addCurve(
        to: CGPoint(x: px(0.665), y: py(0.64)),
        control1: CGPoint(x: px(0.585), y: py(0.21)),
        control2: CGPoint(x: px(0.615), y: py(0.64))
    )
    pulse.addCurve(
        to: CGPoint(x: px(0.77), y: py(0.50)),
        control1: CGPoint(x: px(0.71), y: py(0.64)),
        control2: CGPoint(x: px(0.725), y: py(0.50))
    )
    pulse.addLine(to: CGPoint(x: px(0.92), y: py(0.50)))

    // Soft CPU-blue optical glow behind hero pulse
    ctx.saveGState()
    ctx.setShadow(
        offset: .zero,
        blur: max(2.0, s * 0.042),
        color: CGColor(red: 0.06, green: 0.54, blue: 1.0, alpha: 0.85)
    )
    ctx.addPath(pulse)
    ctx.setStrokeColor(CGColor(red: 0.36, green: 0.74, blue: 1.0, alpha: 0.72))
    ctx.setLineWidth(max(1.8, s * 0.052))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp luminous pearl-white hero wave (gradient-filled stroked path)
    let strokeWidth = max(1.6, s * 0.048)
    let strokedPulse = pulse.copy(
        strokingWithWidth: strokeWidth,
        lineCap: .round,
        lineJoin: .round,
        miterLimit: 4
    )
    ctx.saveGState()
    ctx.addPath(strokedPulse)
    ctx.clip()
    let waveGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
            CGColor(red: 0.92, green: 0.96, blue: 1.0, alpha: 1.0),
            CGColor(red: 0.78, green: 0.90, blue: 1.0, alpha: 1.0)
        ] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(
        waveGrad,
        start: CGPoint(x: faceRect.midX, y: py(0.86)),
        end: CGPoint(x: faceRect.midX, y: py(0.14)),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    ctx.restoreGState() // End recessed instrument face clip

    // Subtle recessed instrument bezel edge
    if s >= 64 {
        ctx.addPath(facePath)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.08))
        ctx.setLineWidth(max(0.8, s * 0.003))
        ctx.strokePath()
    }

    ctx.restoreGState() // End outer squircle clip

    // 7. Crisp Liquid Glass top-to-bottom outer specular rim
    let rimStroke = max(1.0, s * 0.012)
    let rimPath = squirclePath(in: rect.insetBy(dx: rimStroke * 0.5, dy: rimStroke * 0.5), radius: radius - rimStroke * 0.5)
    let strokedRim = rimPath.copy(strokingWithWidth: rimStroke, lineCap: .round, lineJoin: .round, miterLimit: 4)
    ctx.saveGState()
    ctx.addPath(strokedRim)
    ctx.clip()
    let rimGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.34),
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.10),
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.05),
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.16)
        ] as CFArray,
        locations: [0.0, 0.32, 0.72, 1.0]
    )!
    ctx.drawLinearGradient(
        rimGrad,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()

    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: iconsetPath).appendingPathComponent(item.name))
}
SWIFT

if command -v iconutil >/dev/null 2>&1; then
  iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
  rm -rf "$ICONSET_DIR"
fi

cat > "$RESOURCES_DIR/Credits.html" <<EOF
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
  body {
    font-family: -apple-system, BlinkMacSystemFont, sans-serif;
    font-size: 11px;
    line-height: 1.45;
    text-align: center;
    color: #888;
    margin: 4px 0;
  }
  strong { color: inherit; }
</style>
</head>
<body>
  <p><strong>AI System Resource Monitor for macOS</strong></p>
  <p>Zero root · Privacy-first · Open Source (MIT License)</p>
</body>
</html>
EOF

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>WhatsUp</string>
    <key>CFBundleExecutable</key>
    <string>WhatsUp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>dev.whatsup.WhatsUp</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>WhatsUp</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>3</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 WhatsUp Contributors. MIT License.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "→ Ad-hoc signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null
codesign --verify --deep --strict "$APP_BUNDLE"

if [[ "$BUILD_DMG" == true ]]; then
  DMG_STAGE="$DIST_DIR/dmg-stage"
  DMG_PATH="$DIST_DIR/${APP_NAME}-${APP_VERSION}.dmg"
  echo "→ Packaging drag-to-Applications DMG at $DMG_PATH..."
  rm -rf "$DMG_STAGE" "$DMG_PATH"
  mkdir -p "$DMG_STAGE"
  cp -R "$APP_BUNDLE" "$DMG_STAGE/"
  ln -s /Applications "$DMG_STAGE/Applications"
  hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH" >/dev/null
  rm -rf "$DMG_STAGE"
  echo "✓ Packaged DMG: $DMG_PATH"
fi

echo "✓ Built & verified: $APP_BUNDLE"
echo "  Run with: open \"$APP_BUNDLE\""
