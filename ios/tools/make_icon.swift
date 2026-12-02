// Draws the 1024x1024 app icon (green, four keys: ö ğ ş ç, small "by işax" at the bottom), opaque PNG without alpha.
// Usage (macOS): swift ios/tools/make_icon.swift <output.png>
import AppKit
import CoreText
import ImageIO

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"

guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("cannot create bitmap context")
}
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

let full = NSRect(x: 0, y: 0, width: size, height: size)
let top = NSColor(calibratedRed: 0.20, green: 0.66, blue: 0.33, alpha: 1)
let bottom = NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.20, alpha: 1)
if let gradient = NSGradient(starting: top, ending: bottom) {
    gradient.draw(in: full, angle: -90)
} else {
    top.setFill()
    full.fill()
}

let letters = ["ö", "ğ", "ş", "ç"]
let keyW: CGFloat = 312
let gap: CGFloat = 56
let origin = (CGFloat(size) - (2 * keyW + gap)) / 2
let lift: CGFloat = 44                    // keys sit a little higher to leave room for the signature
let font = NSFont.systemFont(ofSize: 218, weight: .semibold)
let ink = NSColor(calibratedRed: 0.10, green: 0.36, blue: 0.18, alpha: 1)

for (i, ch) in letters.enumerated() {
    let col = CGFloat(i % 2)
    let row = CGFloat(1 - i / 2)          // first two letters on the top row
    let r = NSRect(x: origin + col * (keyW + gap), y: origin + lift + row * (keyW + gap), width: keyW, height: keyW)
    NSColor(calibratedRed: 0.08, green: 0.31, blue: 0.16, alpha: 1).setFill()
    NSBezierPath(roundedRect: r.offsetBy(dx: 0, dy: -13), xRadius: 60, yRadius: 60).fill()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: r, xRadius: 60, yRadius: 60).fill()

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: ink,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink.cgColor
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: ch, attributes: attrs))
    let glyphs = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.textPosition = CGPoint(x: r.midX - glyphs.midX, y: r.midY - glyphs.midY)
    CTLineDraw(line, ctx)
}

// Small signature at the bottom.
let tagColor = NSColor(calibratedWhite: 1, alpha: 0.86)
let tagAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 62, weight: .semibold),
    .foregroundColor: tagColor,
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): tagColor.cgColor
]
let tag = CTLineCreateWithAttributedString(NSAttributedString(string: "by işax", attributes: tagAttrs))
let tagBounds = CTLineGetBoundsWithOptions(tag, .useOpticalBounds)
ctx.textPosition = CGPoint(x: CGFloat(size) / 2 - tagBounds.midX, y: 86 - tagBounds.midY)
CTLineDraw(tag, ctx)

NSGraphicsContext.restoreGraphicsState()

guard let image = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, "public.png" as CFString, 1, nil) else {
    fatalError("cannot encode png")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("cannot write png") }
print("icon written to \(out)")
