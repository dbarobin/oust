// Draws the app icon in every size, the .icns, the logo and the background of the disk image.
//   swift scripts/make-icons.swift
//
// An app tile, thrown out of its place: what stays is an empty socket.
import AppKit

let root = URL(filePath: FileManager.default.currentDirectoryPath)
let iconSet = root.appending(path: "Oust/Resources/Assets.xcassets/AppIcon.appiconset")
let logo = root.appending(path: "assets/logo")
guard FileManager.default.fileExists(atPath: root.appending(path: "project.yml").path) else { fatalError("Run this from the repository root.") }

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient { CGGradient(colorsSpace: space, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))! }

/// The continuous corners of Apple's icons.
func squircle(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    // The curve starts 1.528 radii before the corner.
    let path = CGMutablePath(), r = min(radius, min(rect.width, rect.height) / 2 / 1.528665)
    func corner(_ c: CGPoint, _ u: CGVector, _ v: CGVector) {
        // u points along the edge the path arrives on, back from the corner; v along the one it leaves on.
        func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: c.x + (u.dx * a + v.dx * b) * r, y: c.y + (u.dy * a + v.dy * b) * r) }
        if path.isEmpty { path.move(to: p(1.528665, 0)) } else { path.addLine(to: p(1.528665, 0)) }
        path.addCurve(to: p(0.63149379, 0.07491139), control1: p(1.08849296, 0), control2: p(0.86840694, 0))
        path.addCurve(to: p(0.07491139, 0.63149379), control1: p(0.37282383, 0.16905956), control2: p(0.16905956, 0.37282383))
        path.addCurve(to: p(0, 1.528665), control1: p(0, 0.86840694), control2: p(0, 1.08849296))
    }
    let l = CGVector(dx: -1, dy: 0), rt = CGVector(dx: 1, dy: 0), d = CGVector(dx: 0, dy: 1), u = CGVector(dx: 0, dy: -1)
    corner(CGPoint(x: rect.maxX, y: rect.minY), l, d)
    corner(CGPoint(x: rect.maxX, y: rect.maxY), u, l)
    corner(CGPoint(x: rect.minX, y: rect.maxY), rt, u)
    corner(CGPoint(x: rect.minX, y: rect.minY), d, rt)
    path.closeSubpath()
    return path
}

/// Draws on a canvas of 1024 points whose origin is at the top left.
func drawIcon(_ c: CGContext, pixels: Int) {
    let scale = CGFloat(pixels) / 1024
    func shadow(_ y: CGFloat, _ blur: CGFloat, _ color: CGColor) { c.setShadow(offset: CGSize(width: 0, height: -y * scale), blur: blur * scale, color: color) }
    func fill(_ path: CGPath, _ g: CGGradient, from: CGPoint, to: CGPoint) {
        c.saveGState(); c.addPath(path); c.clip()
        c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
    }
    func glow(_ path: CGPath, _ g: CGGradient, _ center: CGPoint, _ radius: CGFloat) {
        c.saveGState(); c.addPath(path); c.clip()
        c.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: []); c.restoreGState()
    }
    func rim(_ path: CGPath, _ width: CGFloat, _ g: CGGradient, from: CGPoint, to: CGPoint) {
        c.saveGState(); c.addPath(path); c.clip(); c.addPath(path); c.setLineWidth(width * 2); c.replacePathWithStrokedPath(); c.clip()
        c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
    }
    let isSmall = pixels <= 64

    // The body
    let body = squircle(CGRect(x: 100, y: 100, width: 824, height: 824), 185.4)
    c.saveGState(); shadow(12, 26, color(0x02040C, 0.42)); c.addPath(body); c.setFillColor(color(0x10131F)); c.fillPath(); c.restoreGState()
    fill(body, gradient([(0, color(0x2A3152)), (0.5, color(0x141827)), (1, color(0x090B13))]), from: CGPoint(x: 420, y: 100), to: CGPoint(x: 600, y: 924))
    glow(body, gradient([(0, color(0x26C8FF, 0.50)), (0.5, color(0x2E7BFF, 0.16)), (1, color(0x2E7BFF, 0))]), CGPoint(x: 700, y: 330), 520)
    glow(body, gradient([(0, color(0x6B45FF, 0.55)), (1, color(0x6B45FF, 0))]), CGPoint(x: 300, y: 740), 470)
    if !isSmall {
        c.saveGState(); c.addPath(body); c.clip(); c.setFillColor(color(0xBFD4FF, 0.10))
        for x in stride(from: CGFloat(137), to: 924, by: 50) { for y in stride(from: CGFloat(137), to: 924, by: 50) { c.fillEllipse(in: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)) } }
        c.restoreGState()
    }
    rim(body, 5, gradient([(0, color(0xDCE8FF, 0.55)), (0.45, color(0xDCE8FF, 0.10)), (1, color(0xDCE8FF, 0.14))]), from: CGPoint(x: 512, y: 100), to: CGPoint(x: 512, y: 924))

    // The socket, with an edge that still glows
    let hole = CGRect(x: 226, y: 430, width: 368, height: 368), socket = squircle(hole, 92)
    let neon = gradient([(0, color(0x8B5CFF)), (1, color(0x3FE4FF))])
    c.saveGState(); shadow(0, 46, color(0x6A5BFF, 0.95)); c.addPath(socket); c.setFillColor(color(0x0A0C18)); c.fillPath(); c.restoreGState()
    fill(socket, gradient([(0, color(0x05060C)), (1, color(0x161B33))]), from: CGPoint(x: 410, y: 430), to: CGPoint(x: 410, y: 798))
    rim(socket, isSmall ? 26 : 13, neon, from: CGPoint(x: 226, y: 798), to: CGPoint(x: 594, y: 430))

    // Its way out, too fine for small sizes
    if !isSmall {
        for (index, alpha) in [0.13, 0.22].enumerated() {
            c.saveGState(); c.translateBy(x: 478 + CGFloat(index) * 56, y: 546 - CGFloat(index) * 70); c.rotate(by: CGFloat(5 + index * 5) * .pi / 180)
            let trail = squircle(CGRect(x: -172, y: -172, width: 344, height: 344), 88)
            fill(trail, gradient([(0, color(0x6FE9FF, alpha)), (1, color(0x7A5CFF, alpha * 0.5))]), from: CGPoint(x: 172, y: -172), to: CGPoint(x: -172, y: 172))
            rim(trail, 3, gradient([(0, color(0xC8F6FF, alpha * 2)), (1, color(0xC8F6FF, 0))]), from: CGPoint(x: 172, y: -172), to: CGPoint(x: -120, y: 120))
            c.restoreGState()
        }
    }

    // The tile
    c.saveGState()
    c.translateBy(x: 628, y: 394); c.rotate(by: 17 * .pi / 180)
    let tile = squircle(CGRect(x: -178, y: -178, width: 356, height: 356), 90)
    c.saveGState(); shadow(40, 80, color(0x01030A, 0.80)); c.addPath(tile); c.setFillColor(color(0x4C7BFF)); c.fillPath(); c.restoreGState()
    c.saveGState(); shadow(0, 60, color(0x35C6FF, 0.60)); c.addPath(tile); c.setFillColor(color(0x4C7BFF)); c.fillPath(); c.restoreGState()
    fill(tile, gradient([(0, color(0x7DF3FF)), (0.42, color(0x3FA2FF)), (1, color(0x6A3DFF))]), from: CGPoint(x: 130, y: -178), to: CGPoint(x: -120, y: 178))
    glow(tile, gradient([(0, color(0xFFFFFF, 0.62)), (1, color(0xFFFFFF, 0))]), CGPoint(x: -40, y: -200), 270)
    rim(tile, 6, gradient([(0, color(0xFFFFFF, 0.95)), (0.5, color(0xFFFFFF, 0.25)), (1, color(0xFFFFFF, 0.30))]), from: CGPoint(x: 0, y: -178), to: CGPoint(x: 0, y: 178))
    c.restoreGState()
}

func bitmap(_ width: Int, _ height: Int, _ draw: (CGContext) -> Void) -> NSBitmapImageRep {
    let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    draw(c)
    return NSBitmapImageRep(cgImage: c.makeImage()!)
}
func icon(_ pixels: Int) -> NSBitmapImageRep {
    bitmap(pixels, pixels) { c in
        c.translateBy(x: 0, y: CGFloat(pixels)); c.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)
        drawIcon(c, pixels: pixels)
    }
}
func save(_ image: NSBitmapImageRep, _ url: URL) throws { try image.representation(using: .png, properties: [:])!.write(to: url) }

for folder in [iconSet, logo, root.appending(path: "assets/dmg")] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
let iconFolder = FileManager.default.temporaryDirectory.appending(path: "Oust-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconFolder, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconFolder) }

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png", image = icon(points * scale)
        try save(image, iconSet.appending(path: name))
        try save(image, iconFolder.appending(path: name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let info: [String: Any] = ["author": "xcode", "version": 1]
func write(_ object: [String: Any], _ url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: url)
}
try write(["images": images, "info": info], iconSet.appending(path: "Contents.json"))
try write(["info": info], iconSet.deletingLastPathComponent().appending(path: "Contents.json"))
try save(icon(1024), logo.appending(path: "oust-1024.png"))
let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconFolder.path, "-o", logo.appending(path: "oust.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }

// The disk image: 640 × 400, with the app on the left and Applications on the right.
for scale in [1, 2] {
    let image = bitmap(640 * scale, 400 * scale) { c in
        c.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        c.drawLinearGradient(gradient([(0, color(0xF8FAFF)), (1, color(0xE6EBF7))]), start: CGPoint(x: 320, y: 400), end: CGPoint(x: 320, y: 0), options: [])
        c.drawRadialGradient(gradient([(0, color(0x5B6CFF, 0.24)), (1, color(0x5B6CFF, 0))]), startCenter: CGPoint(x: 170, y: 215), startRadius: 0, endCenter: CGPoint(x: 170, y: 215), endRadius: 260, options: [])
        c.setLineWidth(4); c.setLineCap(.round); c.setLineJoin(.round); c.setStrokeColor(color(0x4F3FF0, 0.80))
        c.move(to: CGPoint(x: 292, y: 215)); c.addLine(to: CGPoint(x: 348, y: 215))
        c.move(to: CGPoint(x: 334, y: 229)); c.addLine(to: CGPoint(x: 348, y: 215)); c.addLine(to: CGPoint(x: 334, y: 201)); c.strokePath()
    }
    try save(image, root.appending(path: "assets/dmg/background\(scale == 2 ? "@2x" : "").png"))
}
print("Drew \(images.count) icons, the .icns, the logo and the disk image")
