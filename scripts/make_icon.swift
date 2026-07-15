#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Generates AppIcon.iconset (all required sizes) and compiles to AppIcon.icns

let outIconset = URL(fileURLWithPath: "build/AppIcon.iconset")
let outIcns = URL(fileURLWithPath: "build/AppIcon.icns")

try? FileManager.default.removeItem(at: outIconset)
try FileManager.default.createDirectory(at: outIconset, withIntermediateDirectories: true)

// Icon rendering – tomato + "K"
func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let scale: CGFloat = 1
    let width = Int(s * scale), height = Int(s * scale)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: nil, width: width, height: height,
                              bitsPerComponent: 8, bytesPerRow: 0,
                              space: cs,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        fatalError("ctx")
    }
    ctx.scaleBy(x: scale, y: scale)

    // Background: rounded gradient (red -> orange)
    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let radius = s * 0.22
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let colors = [
        CGColor(red: 0.90, green: 0.20, blue: 0.20, alpha: 1),
        CGColor(red: 0.98, green: 0.45, blue: 0.15, alpha: 1)
    ] as CFArray
    let gradient = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: s, y: s), options: [])

    // Leaf on top
    ctx.setFillColor(CGColor(red: 0.20, green: 0.60, blue: 0.25, alpha: 1))
    let leafPath = CGMutablePath()
    let cx = s * 0.5, top = s * 0.10
    leafPath.move(to: CGPoint(x: cx, y: top))
    leafPath.addQuadCurve(to: CGPoint(x: cx + s * 0.15, y: top + s * 0.05),
                          control: CGPoint(x: cx + s * 0.18, y: top - s * 0.02))
    leafPath.addQuadCurve(to: CGPoint(x: cx, y: top + s * 0.02),
                          control: CGPoint(x: cx + s * 0.06, y: top + s * 0.10))
    leafPath.closeSubpath()
    ctx.addPath(leafPath)
    ctx.fillPath()

    // "K" letter
    let fontSize = s * 0.56
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white
    ]
    let str = NSAttributedString(string: "K", attributes: attrs)
    let strSize = str.size()
    let point = CGPoint(x: (s - strSize.width) / 2, y: (s - strSize.height) / 2 - s * 0.02)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    str.draw(at: point)
    NSGraphicsContext.restoreGraphicsState()

    ctx.restoreGState()

    guard let cg = ctx.makeImage() else { fatalError("makeImage") }
    let rep = NSBitmapImageRep(cgImage: cg)
    return rep.representation(using: .png, properties: [:])!
}

// Required sizes for macOS app icons
let sizes: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

for entry in sizes {
    let png = renderIcon(size: entry.px)
    let url = outIconset.appendingPathComponent(entry.name)
    try png.write(to: url)
    print("wrote \(entry.name) (\(entry.px)px)")
}

// Compile to .icns using iconutil
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", outIconset.path, "-o", outIcns.path]
try proc.run()
proc.waitUntilExit()

if proc.terminationStatus == 0 {
    print("Created AppIcon.icns at \(outIcns.path)")
} else {
    print("iconutil failed with \(proc.terminationStatus)")
    exit(1)
}
