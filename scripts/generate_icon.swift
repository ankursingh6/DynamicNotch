import AppKit
import CoreGraphics

func createIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        img.unlockFocus()
        return img
    }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let scale = size / 1024.0

    // ── 1. App Icon Squircle Base ──
    let iconInset: CGFloat = 64 * scale
    let iconRect = rect.insetBy(dx: iconInset, dy: iconInset)
    let cornerRadius: CGFloat = 200 * scale

    let path = CGPath(
        roundedRect: iconRect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    // Outer shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -16 * scale),
        blur: 32 * scale,
        color: CGColor(gray: 0, alpha: 0.55)
    )
    ctx.setFillColor(CGColor(gray: 0.05, alpha: 1.0))
    ctx.addPath(path)
    ctx.fillPath()
    ctx.restoreGState()

    // Base background gradient (Deep Obsidian to Midnight Navy)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.08, green: 0.09, blue: 0.14, alpha: 1.0),
        CGColor(red: 0.03, green: 0.03, blue: 0.06, alpha: 1.0)
    ] as CFArray
    let bgLocations: [CGFloat] = [0.0, 1.0]
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: bgLocations) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
            end: CGPoint(x: iconRect.midX, y: iconRect.minY),
            options: []
        )
    }

    // Specular top highlight (Apple glass effect)
    let highlightColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.22),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    ] as CFArray
    if let hlGradient = CGGradient(colorsSpace: colorSpace, colors: highlightColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            hlGradient,
            start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY - 140 * scale),
            options: []
        )
    }

    // ── 2. Vivid Neon Aurora Waveform Background Glow ──
    let glowCenter = CGPoint(x: iconRect.midX, y: iconRect.midY - 40 * scale)
    let glowColors = [
        CGColor(red: 0.38, green: 0.22, blue: 0.98, alpha: 0.65), // Violet / Indigo
        CGColor(red: 0.02, green: 0.72, blue: 0.96, alpha: 0.45), // Neon Cyan
        CGColor(red: 0.95, green: 0.20, blue: 0.60, alpha: 0.20), // Magenta
        CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0)
    ] as CFArray
    if let glowGradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 0.35, 0.65, 1.0]) {
        ctx.drawRadialGradient(
            glowGradient,
            startCenter: glowCenter,
            startRadius: 20 * scale,
            endCenter: glowCenter,
            endRadius: 360 * scale,
            options: []
        )
    }

    // ── 3. The Physical MacBook Bezel Cutout ──
    let bezelTop = iconRect.maxY
    let notchWidth: CGFloat = 360 * scale
    let notchHeight: CGFloat = 84 * scale
    let notchRect = CGRect(
        x: iconRect.midX - notchWidth / 2,
        y: bezelTop - notchHeight,
        width: notchWidth,
        height: notchHeight
    )
    let notchPath = CGPath(
        roundedRect: notchRect,
        cornerWidth: 28 * scale,
        cornerHeight: 28 * scale,
        transform: nil
    )

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4 * scale), blur: 16 * scale, color: CGColor(gray: 0, alpha: 0.8))
    ctx.setFillColor(CGColor(red: 0.01, green: 0.01, blue: 0.02, alpha: 1.0))
    ctx.addPath(notchPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Notch camera lens reflection
    let lensRadius: CGFloat = 10 * scale
    let lensCenter = CGPoint(x: notchRect.midX, y: notchRect.midY)
    ctx.setFillColor(CGColor(red: 0.06, green: 0.08, blue: 0.16, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: lensCenter.x - lensRadius, y: lensCenter.y - lensRadius, width: lensRadius * 2, height: lensRadius * 2))

    ctx.setFillColor(CGColor(red: 0.15, green: 0.45, blue: 0.95, alpha: 0.8))
    ctx.fillEllipse(in: CGRect(x: lensCenter.x - lensRadius * 0.4, y: lensCenter.y + lensRadius * 0.1, width: lensRadius * 0.8, height: lensRadius * 0.8))

    // Notch green indicator dot
    let dotRadius: CGFloat = 4 * scale
    let dotCenter = CGPoint(x: lensCenter.x + 40 * scale, y: lensCenter.y)
    ctx.setFillColor(CGColor(red: 0.20, green: 0.88, blue: 0.45, alpha: 0.95))
    ctx.fillEllipse(in: CGRect(x: dotCenter.x - dotRadius, y: dotCenter.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2))

    // ── 4. Floating Dynamic Island Expanded Capsule ──
    let islandWidth: CGFloat = 560 * scale
    let islandHeight: CGFloat = 200 * scale
    let islandY: CGFloat = iconRect.midY - 110 * scale
    let islandRect = CGRect(
        x: iconRect.midX - islandWidth / 2,
        y: islandY,
        width: islandWidth,
        height: islandHeight
    )
    let islandPath = CGPath(
        roundedRect: islandRect,
        cornerWidth: 44 * scale,
        cornerHeight: 44 * scale,
        transform: nil
    )

    // Island drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -12 * scale),
        blur: 28 * scale,
        color: CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.75)
    )
    ctx.setFillColor(CGColor(red: 0.04, green: 0.04, blue: 0.07, alpha: 0.92))
    ctx.addPath(islandPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Island glass border
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.22))
    ctx.setLineWidth(2 * scale)
    ctx.addPath(islandPath)
    ctx.strokePath()

    // ── 5. Dynamic Island Waveform / Equalizer Inside Pill ──
    let waveStartX = islandRect.minX + 50 * scale
    let waveCenterY = islandRect.midY
    let barWidth: CGFloat = 12 * scale
    let barSpacing: CGFloat = 8 * scale
    let barHeights: [CGFloat] = [
        30, 60, 110, 80, 130, 95, 140, 110, 75, 125, 100, 50, 85, 40
    ].map { $0 * scale * 0.9 }

    for (i, h) in barHeights.enumerated() {
        let bx = waveStartX + CGFloat(i) * (barWidth + barSpacing)
        let by = waveCenterY - h / 2
        let barRect = CGRect(x: bx, y: by, width: barWidth, height: h)
        let barPath = CGPath(roundedRect: barRect, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil)

        // Gradient for each bar from cyan to violet
        let progress = CGFloat(i) / CGFloat(barHeights.count - 1)
        let r = 0.05 + 0.85 * progress
        let g = 0.80 - 0.50 * progress
        let b = 0.95 + 0.05 * progress

        ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 0.92))
        ctx.addPath(barPath)
        ctx.fillPath()
    }

    // Mini Play icon on the right side of the pill
    let playCenterX = islandRect.maxX - 80 * scale
    let playCenterY = islandRect.midY
    let playRadius: CGFloat = 32 * scale

    // Play button circular glow
    ctx.setFillColor(CGColor(red: 0.25, green: 0.50, blue: 1.0, alpha: 0.35))
    ctx.fillEllipse(in: CGRect(x: playCenterX - playRadius, y: playCenterY - playRadius, width: playRadius * 2, height: playRadius * 2))

    // Triangle
    let triangle = CGMutablePath()
    let triSize: CGFloat = 14 * scale
    triangle.move(to: CGPoint(x: playCenterX - triSize * 0.7, y: playCenterY + triSize))
    triangle.addLine(to: CGPoint(x: playCenterX + triSize * 0.9, y: playCenterY))
    triangle.addLine(to: CGPoint(x: playCenterX - triSize * 0.7, y: playCenterY - triSize))
    triangle.closeSubpath()

    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.95))
    ctx.addPath(triangle)
    ctx.fillPath()

    // ── 6. Outer Border for App Icon (Apple Squircle outline) ──
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.18))
    ctx.setLineWidth(2.5 * scale)
    ctx.addPath(path)
    ctx.strokePath()

    ctx.restoreGState()

    img.unlockFocus()
    return img
}

func savePNG(_ image: NSImage, to path: String) {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("Failed to convert image to PNG")
        return
    }
    try? png.write(to: URL(fileURLWithPath: path))
}

let fm = FileManager.default
let iconsetDir = "DynamicNotch.iconset"
try? fm.removeItem(atPath: iconsetDir)
try? fm.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

print("Rendering high-res icons...")
for (name, size) in sizes {
    let img = createIcon(size: size)
    let filePath = "\(iconsetDir)/\(name)"
    savePNG(img, to: filePath)
}

print("Running iconutil to generate AppIcon.icns...")
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconsetDir, "-o", "AppIcon.icns"]
try? task.run()
task.waitUntilExit()

if task.terminationStatus == 0 {
    print("Successfully created AppIcon.icns!")
} else {
    print("iconutil failed with code \(task.terminationStatus)")
}
