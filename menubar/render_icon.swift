// 토끼 시계 아이콘 미리보기 — swift render_icon.swift 로 실행
import AppKit

func rabbitImage(size: NSSize) -> NSImage {
    NSImage(size: size, flipped: false) { rect in
        let s = rect.height / 90.0
        func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: y * s) }
        NSColor.black.setFill()

        // 귀 두 개 — 길쭉한 타원을 바깥으로 살짝 기울임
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

        // 머리 — 둥근 얼굴 (아래가 넓은 타원)
        NSBezierPath(ovalIn: NSRect(x: 6 * s, y: 2 * s, width: 68 * s, height: 54 * s)).fill()

        // 시계 바늘 — 코(얼굴 중심)에서 분침·초침을 뚫어 새김
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setBlendMode(.destinationOut)
            NSColor.black.set()

            let hands = NSBezierPath()
            hands.lineWidth = 6 * s
            hands.lineCapStyle = .round
            hands.move(to: P(40, 29)); hands.line(to: P(40, 50))   // 분침 (12시)
            hands.move(to: P(40, 29)); hands.line(to: P(55, 24))   // 초침 (4시 방향)
            hands.stroke()

            // 중심축 (코)
            NSBezierPath(ovalIn: NSRect(x: 35.5 * s, y: 24.5 * s, width: 9 * s, height: 9 * s)).fill()

            ctx.setBlendMode(.normal)
        }
        return true
    }
}

func save(_ size: NSSize, _ path: String) {
    let w = Int(size.width), h = Int(size.height)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: size.width, height: size.height).fill()
    rabbitImage(size: size).draw(in: NSRect(origin: .zero, size: size))
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

save(NSSize(width: 320, height: 360), "rabbit_preview.png")   // 확대 확인용
save(NSSize(width: 32, height: 36), "rabbit_small.png")       // 실제 크기 감각 확인용
print("ok")
