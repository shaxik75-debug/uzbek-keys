// Draws the 1024x1024 app icon (green, four keys: ö ğ ş ç, small "by işax" at the bottom), opaque PNG without alpha.
// Usage (macOS): swift ios/tools/make_icon.swift <output.png>
// season = "newyear" draws the temporary New Year icon (same picture as tools/make_icon.py).
// Set season = "" after the holidays to return to the normal green icon.
import AppKit
import CoreText
import ImageIO

let size = 1024
let season = "newyear"
let newYear = season == "newyear"

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}
// The seasonal drawing below uses top-left coordinates (like Pillow); P() flips them.
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: CGFloat(size) - y) }
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"

guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("cannot create bitmap context")
}
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

let full = NSRect(x: 0, y: 0, width: size, height: size)
let top = newYear ? rgb(40, 104, 190) : NSColor(calibratedRed: 0.20, green: 0.66, blue: 0.33, alpha: 1)
let bottom = newYear ? rgb(10, 34, 92) : NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.20, alpha: 1)
if let gradient = NSGradient(starting: top, ending: bottom) {
    gradient.draw(in: full, angle: -90)
} else {
    top.setFill()
    full.fill()
}

// ---- New Year: snowflakes and a Santa hat ----
let flakes: [(CGFloat, CGFloat, CGFloat)] = [
    (0.11, 0.10, 26), (0.30, 0.04, 16), (0.52, 0.06, 20), (0.88, 0.12, 30), (0.75, 0.03, 14),
    (0.05, 0.40, 18), (0.95, 0.42, 20), (0.04, 0.70, 24), (0.96, 0.74, 16), (0.12, 0.90, 16),
    (0.88, 0.91, 22), (0.24, 0.90, 12), (0.77, 0.89, 12), (0.62, 0.02, 10)
]

func drawFlake(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
    let w = max(2, (r * 0.16).rounded(.down))
    let col = NSColor(calibratedWhite: 1, alpha: 205.0 / 255)
    ctx.setStrokeColor(col.cgColor)
    ctx.setFillColor(col.cgColor)
    ctx.setLineWidth(w)
    ctx.setLineCap(.round)
    for k in 0..<6 {
        let a = CGFloat.pi / 3 * CGFloat(k) + CGFloat.pi / 2
        ctx.move(to: P(cx, cy))
        ctx.addLine(to: P(cx + r * cos(a), cy - r * sin(a)))
        for side: CGFloat in [-1, 1] {
            let bx = cx + r * 0.6 * cos(a), by = cy - r * 0.6 * sin(a)
            let b = a + side * CGFloat.pi / 4
            ctx.move(to: P(bx, by))
            ctx.addLine(to: P(bx + r * 0.35 * cos(b), by - r * 0.35 * sin(b)))
        }
    }
    ctx.strokePath()
}

func fillPolygon(_ pts: [CGPoint], _ color: NSColor) {
    ctx.setFillColor(color.cgColor)
    ctx.beginPath()
    ctx.addLines(between: pts.map { P($0.x, $0.y) })
    ctx.closePath()
    ctx.fillPath()
}

func fillRounded(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ r: CGFloat, _ color: NSColor) {
    let rect = CGRect(x: x0, y: CGFloat(size) - y1, width: x1 - x0, height: y1 - y0)
    let rr = min(r, rect.width / 2, rect.height / 2)
    ctx.setFillColor(color.cgColor)
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: rr, cornerHeight: rr, transform: nil))
    ctx.fillPath()
}

func fillCircle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: NSColor) {
    ctx.setFillColor(color.cgColor)
    ctx.fillEllipse(in: CGRect(x: cx - r, y: CGFloat(size) - cy - r, width: 2 * r, height: 2 * r))
}

/// Santa hat on the top-left corner of the key whose top-left corner is (x, y) (top-left coordinates).
func drawHat(_ x: CGFloat, _ y: CGFloat, _ key: CGFloat) {
    let s = key / 330 * 0.72
    let cx = x + key * 0.36
    let baseY = y + 10 * s
    let left = cx - 150 * s, right = cx + 150 * s
    let red = rgb(214, 32, 50), dark = rgb(150, 18, 34), fur = rgb(200, 205, 215)
    let cone: [CGPoint] = [
        CGPoint(x: left + 10 * s, y: baseY), CGPoint(x: cx - 70 * s, y: baseY - 120 * s),
        CGPoint(x: cx + 10 * s, y: baseY - 185 * s), CGPoint(x: cx + 110 * s, y: baseY - 170 * s),
        CGPoint(x: cx + 175 * s, y: baseY - 120 * s), CGPoint(x: cx + 120 * s, y: baseY - 95 * s),
        CGPoint(x: cx + 60 * s, y: baseY - 105 * s), CGPoint(x: right - 10 * s, y: baseY)
    ]
    fillPolygon(cone.map { CGPoint(x: $0.x, y: $0.y + 8 * s) }, dark)
    fillPolygon(cone, red)
    fillRounded(left - 6 * s, baseY - 34 * s, right + 6 * s, baseY + 30 * s, 32 * s, fur)
    fillRounded(left - 6 * s, baseY - 40 * s, right + 6 * s, baseY + 22 * s, 32 * s, .white)
    let px = cx + 178 * s, py = baseY - 112 * s, pr = 36 * s
    fillCircle(px, py + 6 * s, pr, fur)
    fillCircle(px, py, pr, .white)
}

if newYear {
    for (fx, fy, r) in flakes { drawFlake(fx * CGFloat(size), fy * CGFloat(size), r) }
}

let letters = ["ö", "ğ", "ş", "ç"]
let k: CGFloat = newYear ? 610.0 / 680.0 : 1   // New Year: keys a bit smaller and lower, room for the hat
let keyW: CGFloat = 312 * k
let gap: CGFloat = 56 * k
let origin = (CGFloat(size) - (2 * keyW + gap)) / 2
let lift: CGFloat = newYear ? -6 : 44     // keys sit a little higher to leave room for the signature
let font = NSFont.systemFont(ofSize: 218 * k, weight: .semibold)
let ink = newYear ? rgb(196, 30, 48) : NSColor(calibratedRed: 0.10, green: 0.36, blue: 0.18, alpha: 1)
let keyShadow = newYear ? rgb(8, 26, 70) : NSColor(calibratedRed: 0.08, green: 0.31, blue: 0.16, alpha: 1)

for (i, ch) in letters.enumerated() {
    let col = CGFloat(i % 2)
    let row = CGFloat(1 - i / 2)          // first two letters on the top row
    let r = NSRect(x: origin + col * (keyW + gap), y: origin + lift + row * (keyW + gap), width: keyW, height: keyW)
    keyShadow.setFill()
    NSBezierPath(roundedRect: r.offsetBy(dx: 0, dy: -13 * k), xRadius: 60 * k, yRadius: 60 * k).fill()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: r, xRadius: 60 * k, yRadius: 60 * k).fill()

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

if newYear {
    // top-left key, in top-left coordinates
    drawHat(origin, CGFloat(size) - (origin + lift + 2 * keyW + gap), keyW)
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
