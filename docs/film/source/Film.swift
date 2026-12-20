import AppKit
import CoreText

let args = CommandLine.arguments
let v = args[1] == "social"
let W: Double = v ? 1080 : 1920
let H: Double = v ? 1920 : 1080
let X = W / 2
let Y = H / 2
let scale = Double(args[2])!
let w = Int(W * scale)
let h = Int(H * scale)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let g = CGContext(
  data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
  bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
g.translateBy(x: 0, y: Double(h))
g.scaleBy(x: scale, y: -scale)
g.interpolationQuality = .low
let white = 0xf8f9fc
let gray = 0xa6abb4
let blue = 0x50b2ff
let green = 0x65e5ad
let black = 0x060709
var t = 0.0
var cache = [String: CGImage]()
func color(_ c: Int, _ a: Double = 1) -> CGColor {
  CGColor(
    colorSpace: space,
    components: [Double(c >> 16) / 255, Double(c >> 8 & 255) / 255, Double(c & 255) / 255, a])!
}
func sat(_ z: Double) -> Double { max(0, min(1, z)) }
func e(_ a: Double, _ b: Double, _ at: Double? = nil) -> Double {
  let m = sat(((at ?? t) - a) / (b - a))
  return m * m * m * (10 + m * (-15 + 6 * m))
}
func out(_ a: Double, _ d: Double) -> Double { 1 - pow(1 - sat((t - a) / d), 4) }
func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> CGPath {
  CGPath(
    roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r,
    transform: nil)
}
func box(
  _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int, _ r: Double = 0, _ a: Double = 1
) {
  g.addPath(rect(x, y, w, h, r))
  g.setFillColor(color(c, a))
  g.fillPath()
}
func layer(_ x: Double = 0, _ y: Double = 0, _ z: Double = 1, _ a: Double = 1, _ f: () -> Void) {
  if a <= 0 { return }
  g.saveGState()
  g.translateBy(x: x, y: y)
  g.scaleBy(x: z, y: z)
  g.setAlpha(a)
  f()
  g.restoreGState()
}
func clip(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0, _ f: () -> Void) {
  g.saveGState()
  g.addPath(rect(x, y, w, h, r))
  g.clip()
  f()
  g.restoreGState()
}
func image(_ name: String) -> CGImage {
  if let i = cache[name] { return i }
  let url = URL(fileURLWithPath: "assets/" + name + (name == "wall" ? ".jpg" : ".png"))
  let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
  let i = CGImageSourceCreateImageAtIndex(
    src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
  let b = CGContext(
    data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4,
    space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
      | CGBitmapInfo.byteOrder32Little.rawValue)!
  b.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
  let decoded = b.makeImage()!
  cache[name] = decoded
  return decoded
}
func img(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
  let i = image(name)
  g.saveGState()
  g.translateBy(x: x, y: y + h)
  g.scaleBy(x: 1, y: -1)
  g.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
  g.restoreGState()
}
func text(
  _ s: String, _ x: Double, _ y: Double, _ size: Double, _ c: Int = white, _ align: Double = 0.5,
  _ weight: Double = 0.3, _ a: Double = 1, _ mono: Bool = false
) -> Double {
  let f =
    mono
    ? NSFont.monospacedSystemFont(ofSize: size, weight: .medium)
    : NSFont.systemFont(ofSize: size, weight: NSFont.Weight(rawValue: weight))
  let str = NSAttributedString(
    string: s,
    attributes: [
      .font: f, .foregroundColor: NSColor(cgColor: color(c, a))!, .kern: mono ? 0 : -size * 0.026,
    ])
  let l = CTLineCreateWithAttributedString(str)
  let len = CTLineGetTypographicBounds(l, nil, nil, nil)
  g.saveGState()
  g.translateBy(x: x - align * len, y: y + f.capHeight / 2)
  g.scaleBy(x: 1, y: -1)
  g.textMatrix = .identity
  g.textPosition = .zero
  CTLineDraw(l, g)
  g.restoreGState()
  return len
}
func title(
  _ s: String, _ x: Double, _ y: Double, _ size: Double, _ start: Double, _ c: Int = white,
  _ align: Double = 0.5
) {
  let q = out(start, 0.67)
  clip(0, y - size * 0.85, W, size * 1.57) {
    _ = text(s, x, y + size * (1 - q), size, c, align, 0.34, q)
  }
}
func wall(_ a: Double = 1) {
  if a > 0 { layer(0, 0, 1, a) { img("wall", v ? -1220 : 0, 0, H * 16 / 9, H) } }
}
func cursor(_ x: Double, _ y: Double, _ click: Double, _ a: Double = 1, _ z: Double = 1) {
  let d = t - click
  layer(x, y, z * (1 - 0.18 * exp(-pow(d * 16, 2))), a) {
    if d > 0 && d < 0.42 {
      let r = 12 + 58 * out(click, 0.44)
      g.setStrokeColor(color(white, 0.6 * (1 - d / 0.42)))
      g.setLineWidth(3)
      g.strokeEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
    }
    let p = CGMutablePath()
    p.move(to: .zero)
    for (u, b) in [(1, 51), (14, 39), (24, 61), (34, 56), (24, 35), (42, 34)] {
      p.addLine(to: CGPoint(x: u, y: b))
    }
    p.closeSubpath()
    g.setShadow(offset: CGSize(width: 0, height: -3), blur: 6, color: color(0, 0.65))
    g.setLineJoin(.round)
    g.setLineWidth(5)
    g.setStrokeColor(color(white))
    g.setFillColor(color(0x101114))
    g.addPath(p)
    g.drawPath(using: .fillStroke)
  }
}
func snap(_ name: String, _ x: Double = 0, _ y: Double = 0) { img(name, x, y, 976, 592) }
func shadow(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
  img("panel", x - w * 0.24, y - h * 0.211, w * 1.48, h * 1.422)
}
func hook() {
  let p = out(-0.12, 0.85)
  let base = v ? 1230.0 : 735.0
  for j in 0..<3 {
    let i = Double(j)
    let line = ["claude   ❯  npm run dev", "codex    ❯  cargo test", "cursor   ❯  npm run build"][j]
    let n = min(line.count, Int(max(0, (t - i * 0.55) * 39)))
    let y = (v ? 335.0 : 137.0) + i * (v ? 76 : 52)
    let len = text(
      String(line.prefix(n)), X - (v ? 347 : 265), y, v ? 44 : 34, gray, 0, 0.1, 0.85, true)
    if n > 0 && (n < line.count || Int(t * 3 + i) % 2 == 0) {
      box(X - (v ? 344 : 262) + len, y - 17, 17, 36, green)
    }
  }
  let path = CGMutablePath()
  path.move(to: CGPoint(x: -4, y: base))
  let end = W * min(1, 0.05 + t * 0.54)
  for x in stride(from: 0.0, through: end, by: 2) {
    let u = x / W
    let amp = 20 + 100 * e(0.2, 2.7) * u
    let r =
      sin(16 * u - t * 4) + 0.37 * sin(48 * u - t * 7) + 0.23 * sin(127 * u - t * 13) + 0.1
      * sin(422 * u - t * 28)
    let y = base - 220 * u * u * e(0, 2.9) + r * amp * 0.56
    path.addLine(to: CGPoint(x: x, y: y))
  }
  g.saveGState()
  g.setShadow(offset: .zero, blur: 20 * scale, color: color(blue, 0.8))
  g.addPath(path)
  g.setLineWidth(5)
  g.setStrokeColor(color(blue, p))
  g.strokePath()
  g.restoreGState()
  path.addLine(to: CGPoint(x: end, y: H))
  path.addLine(to: CGPoint(x: 0, y: H))
  path.closeSubpath()
  g.saveGState()
  g.addPath(path)
  g.clip()
  g.drawLinearGradient(
    CGGradient(
      colorsSpace: space, colors: [color(blue, 0.3), color(blue, 0)] as CFArray, locations: nil)!,
    start: CGPoint(x: 0, y: base - 170), end: CGPoint(x: 0, y: base + 265),
    options: [.drawsBeforeStartLocation])
  g.restoreGState()
  if v {
    title("Why are my", X, 742, 137, -0.22)
    title("fans spinning?", X, 895, 137, -0.06)
  } else {
    title("Why are my fans spinning?", X, 430, 126, -0.25)
  }
  _ = text(
    "CPU  \(Int(14+79*e(0,3.22)+sin(t*8)))%", X, v ? 1490 : 925, 40, white, 0.5, 0.2, p, true)
}
func monitor() {
  let q = out(3.44, 0.67)
  let z = (v ? 1.33 : 1.0) + 0.08 * e(3.5, 7)
  let x = v ? 50.0 : 840.0
  let y = (v ? 760.0 : 112.0) + 160 * (1 - q)
  if v {
    title("Which node", X, 322, 136, 3.55)
    title("can I kill?", X, 475, 136, 3.72, gray)
  } else {
    title("Which node", 112, 460, 119, 3.55, white, 0)
    title("can I kill?", 112, 593, 119, 3.72, gray, 0)
  }
  layer(x, y, z, q) {
    box(0, 0, 1300, 1220, 0x222325, 42)
    for j in 0...2 { box(37 + Double(j) * 43, 41, 27, 27, [0xff6059, 0xffbd44, 0x28c840][j], 14) }
    _ = text("Activity Monitor", 198, 54, 39, white, 0)
    box(20, 110, 1260, 2, 0x393a3b)
    _ = text("Process Name", 54, 154, 31, gray, 0)
    _ = text("% CPU  ﹀", 643, 154, 30, gray, 1)
    _ = text("Threads", 907, 154, 30, gray, 1)
    for (j, name) in [
      "node", "node", "node", "python", "node", "cargo", "node", "node", "node", "node",
    ].enumerated() {
      let i = Double(j)
      let y = 245 + 91 * i
      let n = [82, 70, 49, 42, 29, 21, 17, 11, 5, 1][j]
      if j % 2 == 0 { box(20, y - 44, 1200, 88, 0x2d2e30, 16) }
      box(55, y - 23, 49, 46, 0xbabfc4, 8)
      box(60, y - 14, 39, 32, 0xe7e9ed, 4)
      box(68, y - 6, 23, 4, 0x929498)
      box(68, y + 3, 15, 4, 0x929498)
      _ = text(name, 130, y, 49, white, 0, 0.05)
      _ = text(
        String(format: "%.1f", Double(n) + sin(i + floor(t * 3))), 613, y, 43, white, 1, 0.03)
      _ = text("\(14-j)", 870, y, 43, white, 1, 0.03)
    }
    let m = e(3.75, 4.68)
    let b = e(4.92, 5.46)
    let c = e(5.85, 6.51)
    cursor(490 - 201 * m + 33 * b - 30 * c, 690 - 434 * m + 193 * b - 89 * c, 99, m, 0.93)
  }
}
func reveal() {
  let q = out(7, 0.9)
  let a = e(9.6, 10.78)
  let z = (v ? 1.12 : 1.46) * (0.85 + q * 0.15) + a * (v ? 2.1 : 2.35)
  wall()
  let y = (v ? 797 : 336) + 250 * (1 - q) - a * (v ? 420 : 600)
  let x = (X - 448 * (v ? 1.12 : 1.46)) * (1 - a) + a * (v ? 30 : 80)
  layer(x, y, z) {
    img("wide", -100, -100, 1096, 792)
    snap("1")
  }
  if a > 0 && a < 1 {
    for j in 1...3 {
      let m = Double(j)
      let u = e(9.6, 10.78, t - m / 420)
      let k = u - a
      layer(
        x + k * ((v ? 30 : 80) - (X - 448 * (v ? 1.12 : 1.46))), y - k * (v ? 420 : 600),
        z + k * (v ? 2.1 : 2.35), 0.19
      ) { snap("1") }
    }
  }
  layer(0, -280 * a, 1, 1 - e(9.52, 9.99)) {
    title("Meet WhatsUp.", X, v ? 423 : 121, v ? 124 : 112, 7)
    title("Activity Monitor for AI agents.", X, v ? 566 : 239, v ? 64 : 59, 7.22, 0xdce7f7)
  }
}
func tree() {
  let q = e(10.78, 13.98)
  let p = e(12.04, 12.16)
  let z = (v ? 3.22 : 3.81) + 0.33 * q
  let x = (v ? 30.0 : 80.0) - q * 34
  let y = (v ? 377.0 : -264.0) - q * 77
  wall()
  layer(x, y, z) {
    snap("1")
    layer(0, 0, 1, p) { snap("2") }
    let m = e(10.76, 12.08)
    cursor(265 - 94 * m, 131 + 79 * m - 12 * sin(m * 3.14), 12.08, m * (1 - e(12.55, 13.1)), 0.36)
  }
  if v {
    box(0, 0, W, 368, black)
    title("See who started what.", X, 208, 88, 10.8)
  }
}
func inspector() {
  let m = e(14.75, 17.35)
  let z = v ? 3.32 : 3.65
  wall(0.55)
  let x = v ? X : 1350.0
  let y = v ? 1120.0 : 540.0
  if v {
    title("Port 3000.", X, 258, 127, 14)
    title("Claude Code.", X, 399, 127, 14.38, green)
  } else {
    title("Port 3000.", 120, 450, 123, 14, white, 0)
    title("Claude Code.", 120, 588, 123, 14.38, green, 0)
  }
  let top = y - (v ? 585 : 445)
  let hh = v ? 1170.0 : 890.0
  shadow(x - 116 * z, top, 232 * z, hh)
  clip(x - 116 * z, top, 232 * z, hh, 45) {
    layer(x - 116 * z, top + 100 * (1 - out(14, 0.64)), z) {
      let dy = -202.0 + 2 * m
      snap("2", -654, dy)
      for (j, pos) in [305, 291, 274, 255].enumerated() {
        let k = Double(j)
        box(
          14, Double(pos) + dy - 8.9, 110, 17.85, 0x3e3e3e, 0,
          1.0 * (1 - e(14.15 + k * 0.18, 14.53 + k * 0.18)))
      }
      let b = e(15.35, 16.18)
      cursor(63 + 9 * b, 307 + dy - 34 * b, 99, e(14.1, 14.6) * (1 - e(16.65, 17.32)), 0.38)
    }
  }
}
func freeze() {
  let q = out(17.5, 0.6)
  let m = e(19.95, 20.14)
  let r = e(20, 21.32)
  wall(0.74 - 0.6 * r)
  let z = (v ? 4.0 : 3.43) + 0.12 * e(17.5, 20) - 0.2 * r
  let x = v ? X : 1350.0
  let y = (v ? 1160.0 : 540.0) + 105 * (1 - q)
  let left = v ? X : 111.0
  let cy = v ? 375.0 : 452.0
  let sz = v ? 117.0 : 113.0
  let align = v ? 0.5 : 0.0
  layer(0, -60 * m, 1, 1 - m) {
    title("Codex is", left, cy, sz, 17.5, white, align)
    title("running tests.", left, cy + 132, sz, 17.64, 0xcbd4df, align)
  }
  title("Quiet.", left, cy, sz, 20.16, white, align)
  title("Without quitting.", left, cy + 132, v ? 105 : 99, 20.52, 0xb4bdc9, align)
  shadow(x - 116 * z, y - 115 * z, 232 * z, 230 * z)
  layer(x - 116 * z, y - 115 * z, z) {
    clip(0, 0, 232, 230, 13) {
      box(0, 0, 232, 230, 0x383938)
      for (j, name) in ["build3", "build4"].enumerated() {
        layer(0, 0, 1, j == 0 ? 1 : m) {
          clip(0, 0, 232, 169) { snap(name, -654, -39.5) }
          clip(0, 191, 232, 39) { snap(name, -654, -352) }
        }
      }
      if t >= 20 {
        let u = e(20, 21.23)
        clip(16, 116, 92, 28) {
          box(15, 115, 93, 35, 0x3e3e3e)
          let path = CGMutablePath()
          for i in 0...87 {
            let d = Double(i) + u * 88
            let b = 124 - 5 * sin(d * 0.142)
            let yy = b + (142 - b) * e(87, 100, d)
            let point = CGPoint(x: 19 + Double(i), y: yy)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
          }
          g.addPath(path)
          g.setStrokeColor(color(0x8794ff))
          g.setLineWidth(1.2)
          g.strokePath()
        }
      }
    }
    let k = e(18.15, 19.92)
    cursor(
      179 - 112 * k, 103 + 99 * k - 17 * sin(k * 3.14), 20, e(18, 18.5) * (1 - e(20.4, 21.05)), 0.38
    )
  }
}
func ports() {
  wall(0.53)
  let q = out(23.5, 0.78)
  let r = e(27.25, 27.85)
  let z = 2.54 + 0.23 * e(23.5, 27.1)
  let x = X - 324 * z
  let y = 396 + 150 * (1 - q)
  layer(0, -60 * r, 1, 1 - r) {
    title("Your agent quit.", X, 142, 103, 23.5)
    title("Its server didn’t.", X, 255, 103, 23.7, 0xb9c3d1)
  }
  title("Port 5173 is free.", X, 203, 106, 27.48)
  shadow(x, y, 648 * z, 500 * z)
  layer(x, y, z) {
    clip(0, 0, 648, 560, 14) {
      snap("ports")
      box(521, 4, 127, 30, 0x1f1f1f)
      box(0, 222, 648, 380, 0x1f1f1f)
      if r > 0 {
        box(0, 154, 648, 72, 0x1f1f1f)
        clip(0, 154, 648, 34 * (1 - r)) { snap("ports", 0, -34 * r) }
        clip(0, 188 - 34 * r, 648, 35) { snap("ports", 0, -34 * r) }
        box(5, 36, 125, 24, 0x1f1f1f, 0, r)
        box(563, 36, 83, 25, 0x1f1f1f, 0, r)
        box(371, 8, 59, 22, 0x484848, 11, r)
        _ = text("Ports (3)", 400, 19, 10, white, 0.5, 0.2, r)
      }
    }
    let k = e(25.05, 27.05)
    cursor(
      173 + 429 * k, 175 - 124 * k - 27 * sin(3.14 * k), 27.25, e(24, 24.8) * (1 - e(27.35, 27.93)),
      0.44)
  }
}
func lineup() {
  let names = [
    "Claude Code", "Codex", "Cursor", "Gemini CLI", "Windsurf", "GitHub Copilot", "OpenCode", "Pi",
    "Antigravity", "Ollama", "LM Studio",
  ]
  let u = (t - 29) / 3.5
  let row = 0.12 + 9.76 * u
  let mid = 545.0
  title("One place to", 103, 474, 112, 29, white, 0)
  title("see them all.", 103, 597, 112, 29.15, gray, 0)
  for (j, name) in names.enumerated() {
    let d = Double(j) - row
    let fade = exp(-0.24 * d * d)
    let peak = exp(-4 * d * d)
    _ = text(name, 1015, mid + d * 137, 90 + peak * 9, white, 0, 0.33, fade * (0.69 + peak * 0.31))
  }
}
func popover() {
  wall(0.8)
  let q = out(32.5, 0.8)
  let b = e(35.39, 35.79)
  let z = 0.78 + 0.025 * (t - 32.5)
  let xx = 1330.0 - 560 * z
  let yy = 14.0 - 112 * e(33.32, 35.7)
  layer(0, 0, 1, 1 - b) {
    title("Right in your", 114, 468, 111, 32.5, white, 0)
    title("menu bar.", 114, 594, 111, 32.66, 0xcbd6e7, 0)
    layer(xx, yy, z) {
      let a = out(32.71, 0.8)
      clip(157, 98, 806, 1356 * a, 46) { img("pop", 0, 0, 1120, 1546) }
      clip(408, 7, 295, 57, 27) { img("pop", 0, 0, 1120, 1546) }
      cursor(636, 43, 32.71, q * (1 - e(32.9, 33.3)), 0.77)
    }
  }
  box(0, 0, W, H, black, 0, b)
}
func end() {
  let a = 35.59
  let q = out(a, 0.75)
  let y = v ? 705.0 : 357.0
  let z = (v ? 310 : 226) * (0.72 + 0.28 * q + 0.04 * sin(q * 3.14))
  layer(0, 0, 1, q) { img("icon", X - z / 2, y - z / 2 - 59, z, z) }
  title("WhatsUp", X, y + (v ? 194 : 137), v ? 173 : 132, a + 0.08)
  if v {
    title("Know what your AI", X, y + 392, 78, a + 0.22)
    title("agents are up to.", X, y + 482, 78, a + 0.27)
  } else {
    title("Know what your AI agents are up to.", X, 653, 65, a + 0.26)
  }
  title("Free and open source.   macOS 26+", X, v ? 1380 : 804, v ? 47 : 41, a + 0.42, gray)
  title("satyx.dev/apps/whats-up", X, v ? 1500 : 887, v ? 62 : 48, a + 0.51, 0x99d9ff)
}
func thumb() {
  wall(0.63)
  img("icon", 91, 99, 149, 149)
  _ = text("WhatsUp", 253, 172, 69, white, 0)
  for (j, s) in ["Which AI agent", "is cooking", "your Mac?"].enumerated() {
    _ = text(s, 104, 411 + Double(j) * 150, 136, j == 2 ? green : white, 0, 0.36)
  }
  layer(1093, 118, 0.94) { clip(0, 0, 804, 1300, 49) { img("pop", -158, -99, 1120, 1546) } }
}
func frame(_ time: Double) {
  box(0, 0, W, H, black)
  if args[1] == "thumb" {
    thumb()
    return
  }
  t = max(0.15, time)
  if v {
    if time < 2.55 {
      t = max(0.15, time * 1.37)
    } else if time < 4.8 {
      t = 3.5 + (time - 2.55) * 1.55
    } else if time < 7.1 {
      t = 7 + (time - 4.8) * 1.12
    } else if time < 9.5 {
      t = 10.78 + (time - 7.1) * 1.32
    } else if time < 11.85 {
      t = 14 + (time - 9.5) * 1.48
    } else if time < 16.5 {
      t = 17.5 + (time - 11.85) * 1.28
    } else {
      t = 35.83 + (time - 16.5)
    }
  }
  switch t {
  case ..<3.5: hook()
  case ..<7: monitor()
  case ..<10.78: reveal()
  case ..<14: tree()
  case ..<17.5: inspector()
  case ..<23.5: freeze()
  case ..<29: ports()
  case ..<32.5: lineup()
  case ..<35.64: popover()
  default:
    if !v && t < 35.79 { popover() }
    end()
  }
}
if args.count > 3 {
  for s in args.dropFirst(3) {
    frame(Double(s)!)
    let rep = NSBitmapImageRep(cgImage: g.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "../work/\(args[1])\(s).png"))
  }
} else {
  for i in 0..<(v ? 1200 : 2400) {
    autoreleasepool {
      frame(Double(i) / 60)
      fwrite(g.data!, w * h * 4, 1, stdout)
    }
  }
}
