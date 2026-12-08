// Draws the app icon, a field guide on Pathfinder red, as a 1024 px PNG, from shapes of its own.
// Usage: swift scripts/make-icon.swift <output.png>
import AppKit

let size = 1024.0
// Opaque: App Store Connect rejects an iOS icon with an alpha channel (ITMS-90717). Shapes of its own, not an
// SF Symbol: Apple's license doesn't allow those in app icons.
guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                                    bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)
else { fatalError("Drawing the icon failed") }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let cream = NSColor(red: 0.98, green: 0.93, blue: 0.80, alpha: 1)
let red = NSColor(red: 0.55, green: 0.08, blue: 0.05, alpha: 1)
NSGradient(starting: red, ending: NSColor(red: 0.27, green: 0.02, blue: 0.02, alpha: 1))?
    .draw(in: NSRect(x: 0, y: 0, width: size, height: size), angle: -90)

// A closed book seen from the front: the cover, the page block along its right side, and a ribbon.
let cover = NSRect(x: 262, y: 212, width: 470, height: 600)
let pages = NSBezierPath(roundedRect: NSRect(x: cover.minX + 40, y: cover.minY - 34, width: cover.width + 10,
                                             height: cover.height), xRadius: 36, yRadius: 36)
cream.withAlphaComponent(0.75).setFill(); pages.fill()
// The ribbon, near the spine, coming out from between the covers at the bottom and cut in a V. Drawn before
// the cover, which hides its top.
let ribbon = NSBezierPath()
let left = cover.minX + 130.0, width = 64.0, top = cover.minY + 60, bottom = cover.minY - 150
ribbon.move(to: NSPoint(x: left, y: top)); ribbon.line(to: NSPoint(x: left + width, y: top))
ribbon.line(to: NSPoint(x: left + width, y: bottom)); ribbon.line(to: NSPoint(x: left + width / 2, y: bottom + 40))
ribbon.line(to: NSPoint(x: left, y: bottom)); ribbon.close()
NSColor(red: 0.85, green: 0.65, blue: 0.25, alpha: 1).setFill(); ribbon.fill()
let body = NSBezierPath(roundedRect: cover, xRadius: 44, yRadius: 44)
cream.setFill(); body.fill()
// The spine: a band in red down the left of the cover.
red.withAlphaComponent(0.9).setFill()
NSBezierPath(roundedRect: NSRect(x: cover.minX + 70, y: cover.minY + 40, width: 26, height: cover.height - 80),
             xRadius: 13, yRadius: 13).fill()
// A title plate.
NSBezierPath(roundedRect: NSRect(x: cover.minX + 160, y: cover.maxY - 220, width: 230, height: 90),
             xRadius: 18, yRadius: 18).fill()

NSGraphicsContext.restoreGraphicsState()
guard let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Drawing the icon failed") }
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
