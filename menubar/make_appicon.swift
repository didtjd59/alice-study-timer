// Alice.app 아이콘 생성 — swift make_appicon.swift 로 실행
import AppKit

// 시계토끼 (투명 배경) — 메뉴 막대 아이콘과 동일한 도형
func rabbitImage(height: CGFloat) -> NSImage {
    let size = NSSize(width: height * 80 / 90, height: height)
    return NSImage(size: size, flipped: false) { rect in
        let s = rect.height / 90.0
        func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: y * s) }
        NSColor.black.setFill()

        func ear(cx: CGFloat, cy: CGFloat, angle: CGFloat) {
            let p = NSBezierPath(ovalIn: NSRect(x: -9 * s, y: -21 * s, width: 18 * s, height: 42 * s))
            var t = AffineTransform()
            t.translate(x: cx * s, y: cy * s)
            t.rotate(byDegrees: angle)
            p.transform(using: t)
            p.fill()
        }
        ear(cx: 26, cy: 64, angle: 14)
        ear(cx: 54, cy: 64, angle: -14)

        NSBezierPath(ovalIn: NSRect(x: 6 * s, y: 2 * s, width: 68 * s, height: 54 * s)).fill()

        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setBlendMode(.destinationOut)
            NSColor.black.set()
            let hands = NSBezierPath()
            hands.lineWidth = 6 * s
            hands.lineCapStyle = .round
            hands.move(to: P(40, 29)); hands.line(to: P(40, 50))
            hands.move(to: P(40, 29)); hands.line(to: P(55, 24))
            hands.stroke()
            NSBezierPath(ovalIn: NSRect(x: 35.5 * s, y: 24.5 * s, width: 9 * s, height: 9 * s)).fill()
            ctx.setBlendMode(.normal)
        }
        return true
    }
}

// 흰 라운드 사각형 배경 + 시계토끼
func appIcon(canvas: CGFloat) -> NSBitmapImageRep {
    let n = Int(canvas)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: canvas, height: canvas)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // macOS 아이콘 규격: 캔버스의 약 80%를 차지하는 라운드 사각형
    let inset = canvas * 0.10
    let box = NSRect(x: inset, y: inset, width: canvas - inset * 2, height: canvas - inset * 2)
    let radius = box.width * 0.225
    let rr = NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius)
    NSColor.white.setFill()
    rr.fill()
    // 흰 바탕에서도 윤곽이 보이도록 옅은 테두리
    NSColor(white: 0.88, alpha: 1).setStroke()
    rr.lineWidth = max(1, canvas * 0.008)
    rr.stroke()

    // 시계토끼를 중앙에 (배경 위에 합성 — 뚫린 바늘 자리로 흰 배경이 비침)
    let rabbit = rabbitImage(height: canvas * 0.62)
    let rSize = rabbit.size
    rabbit.draw(in: NSRect(x: (canvas - rSize.width) / 2,
                           y: (canvas - rSize.height) / 2,
                           width: rSize.width, height: rSize.height))

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func save(_ canvas: CGFloat, _ path: String) {
    try! appIcon(canvas: canvas).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: path))
}

let dir = "alice.iconset"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
let entries: [(CGFloat, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png")
]
for (px, name) in entries { save(px, "\(dir)/\(name)") }
save(256, "appicon_preview.png")
print("ok")
