import CoreGraphics
import CoreText
import Foundation

enum TestImageRenderer {
    /// Renders dark text on a white background so Vision has a clean OCR fixture.
    static func image(lines: [String], fontSize: CGFloat = 64, padding: CGFloat = 40) -> CGImage {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, fontSize, nil)
        let lineHeight = ceil(fontSize * 1.45)
        let longestLine = lines.map(\.count).max() ?? 1
        let width = max(640, Int(ceil(CGFloat(longestLine) * fontSize * 0.62 + padding * 2)))
        let height = max(160, Int(ceil(lineHeight * CGFloat(max(lines.count, 1)) + padding * 2)))

        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        ]

        for (index, text) in lines.enumerated() {
            let attributed = CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)!
            let line = CTLineCreateWithAttributedString(attributed)
            let baselineFromTop = padding + fontSize + CGFloat(index) * lineHeight
            context.textPosition = CGPoint(x: padding, y: CGFloat(height) - baselineFromTop)
            CTLineDraw(line, context)
        }

        return context.makeImage()!
    }
}
