// Draws every Ripcord brand asset from the mascot drawings in brand/mascot. Run from the repo root:  swift brand/make.swift
//   Resources/AppIcon.icns                     app icon
//   Resources/glyph-{idle,on,off,problem}.svg  menu bar glyphs
//   brand/icon-1024.png                        the icon as a PNG, for the web
import AppKit

// The palette. Sources/Ripcord/Theme.swift holds the same values for the app.
let skyTop = NSColor(srgbRed: 0.45, green: 0.85, blue: 1.00, alpha: 1)     // #73D9FF
let sky = NSColor(srgbRed: 0.18, green: 0.61, blue: 1.00, alpha: 1)        // #2E9BFF
let skyBottom = NSColor(srgbRed: 0.09, green: 0.27, blue: 0.84, alpha: 1)  // #1745D6
let cloud = NSColor.white
let shade = NSColor(srgbRed: 0.04, green: 0.14, blue: 0.42, alpha: 1)

/// A mascot drawing with its lines recoloured and made `weight` times heavier.
/// `frame` replaces the drawing's viewBox and size attributes, to crop or resize it.
func mascot(_ emotion: String, color: String, weight: Double, frame: String? = nil) throws -> String {
    let drawn = #"viewBox="12 -8 72 72" width="512" height="512""#
    let svg = try String(contentsOfFile: "brand/mascot/ripcord-\(emotion).svg", encoding: .utf8)
    precondition(svg.contains(drawn) && svg.contains("#D5D5D5"), "ripcord-\(emotion).svg is not drawn like the others")
    return svg
        .replacing("#D5D5D5", with: color)
        .replacing(drawn, with: frame ?? drawn)
        .replacing(#/stroke-width="([\d.]+)"/#) { "stroke-width=\"\(Double($0.1)! * weight)\"" }
}

func gradient(_ colors: [NSColor], _ locations: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors.map(\.cgColor) as CFArray, locations: locations)!
}

/// A soft round blob of light, squashed to `squash` of its height.
func glow(_ context: CGContext, _ color: NSColor, at center: CGPoint, radius: CGFloat, squash: CGFloat = 1) {
    context.saveGState()
    context.translateBy(x: center.x, y: center.y)
    context.scaleBy(x: 1, y: squash)
    context.drawRadialGradient(gradient([color, color.withAlphaComponent(0)]), startCenter: .zero, startRadius: 0,
                               endCenter: .zero, endRadius: radius, options: [])
    context.restoreGState()
}

// MARK: App icon

/// The happy mascot in white on a sky plate. Coordinates have y pointing up.
func drawIcon(_ context: CGContext) throws {
    // macOS icon grid: an 824 pt rounded square centred in the 1024 canvas.
    let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                       cornerWidth: 186, cornerHeight: 186, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.30).cgColor)
    context.addPath(plate)
    context.setFillColor(skyBottom.cgColor)
    context.fillPath()
    context.restoreGState()

    // Sky: bright up top, deep at the bottom, sun on the left, a cloud bank far below.
    context.saveGState()
    context.addPath(plate)
    context.clip()
    context.drawLinearGradient(gradient([skyTop, sky, skyBottom], [0, 0.45, 1]),
                               start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    glow(context, cloud.withAlphaComponent(0.42), at: CGPoint(x: 250, y: 854), radius: 560)
    for (x, y, radius) in [(150.0, 124.0, 170.0), (290.0, 89.0, 190.0), (760.0, 94.0, 200.0), (900.0, 139.0, 170.0)] {
        glow(context, cloud.withAlphaComponent(0.55), at: CGPoint(x: x, y: y), radius: radius, squash: 0.5)
    }
    context.restoreGState()

    // Glass edge: a thin light rim that fades toward the bottom.
    context.saveGState()
    context.addPath(CGPath(roundedRect: CGRect(x: 103, y: 103, width: 818, height: 818), cornerWidth: 183, cornerHeight: 183, transform: nil))
    context.setLineWidth(6)
    context.replacePathWithStrokedPath()
    context.clip()
    context.drawLinearGradient(gradient([cloud.withAlphaComponent(0.60), cloud.withAlphaComponent(0.04)]),
                               start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 324), options: [])
    context.restoreGState()

    // The mascot at 10 px per drawing unit, its middle on the plate's middle, with one shadow for the whole figure.
    guard let figure = NSImage(data: Data(try mascot("happy", color: "#FFFFFF", weight: 1.3).utf8)) else {
        fatalError("AppKit could not read the mascot SVG")
    }
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 26, color: shade.withAlphaComponent(0.55).cgColor)
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    figure.draw(in: CGRect(x: 152, y: 148, width: 720, height: 720))
    context.endTransparencyLayer()
    context.restoreGState()
}

// MARK: Output

let fm = FileManager.default
try fm.createDirectory(atPath: "Resources", withIntermediateDirectories: true)

let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4,
                              hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
try drawIcon(NSGraphicsContext.current!.cgContext)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "brand/icon-1024.png"))

// Menu bar glyphs: one emotion per state, cropped to the figure and drawn heavier so it holds up at 22 points.
// Black ones are template images; the app shows "on" in its own orange.
let small = #"viewBox="19 -6 58 67" width="19" height="22""#
for (state, emotion, color, frame) in [
    ("idle", "happy", "#000000", small),                         // waiting for the wake word
    ("on", "excited", "#FF7A2F", small),                         // Skydive is listening
    ("off", "dizzy", "#000000", small + #" opacity="0.5""#),     // paused
    ("problem", "nervous", "#000000", small),                    // a permission is missing
] {
    try mascot(emotion, color: color, weight: 1.5, frame: frame)
        .write(toFile: "Resources/glyph-\(state).svg", atomically: true, encoding: .utf8)
}

func run(_ tool: String, _ arguments: [String]) throws {
    let process = try Process.run(URL(fileURLWithPath: tool), arguments: arguments)
    process.waitUntilExit()
}
let iconset = NSTemporaryDirectory() + "Ripcord.iconset"
try? fm.removeItem(atPath: iconset)
try fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try run("/usr/bin/sips", ["-z", "\(points * scale)", "\(points * scale)", "brand/icon-1024.png", "--out", "\(iconset)/\(name)"])
    }
}
try run("/usr/bin/iconutil", ["-c", "icns", iconset, "-o", "Resources/AppIcon.icns"])
print("wrote brand/icon-1024.png, Resources/AppIcon.icns, Resources/glyph-*.svg")
