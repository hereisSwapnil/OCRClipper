import CoreGraphics
import XCTest
@testable import OCRClipperCore

final class TextLayoutTests: XCTestCase {
    /// Builds a normalized Vision-style box using a top-origin offset for readability.
    private func box(x: CGFloat, top: CGFloat, width: CGFloat = 0.3, height: CGFloat = 0.1) -> CGRect {
        CGRect(x: x, y: 1 - top - height, width: width, height: height)
    }

    func testEmptyInputReturnsEmptyString() {
        XCTAssertEqual(TextLayout.assemble([]), "")
    }

    func testSingleLineIsTrimmed() {
        let line = TextLine(text: "  Hello OCR  ", boundingBox: box(x: 0.1, top: 0.2))
        XCTAssertEqual(TextLayout.assemble([line]), "Hello OCR")
    }

    func testLinesAreOrderedTopToBottom() {
        let bottom = TextLine(text: "Second", boundingBox: box(x: 0.1, top: 0.5))
        let top = TextLine(text: "First", boundingBox: box(x: 0.1, top: 0.2))
        let middle = TextLine(text: "Middle", boundingBox: box(x: 0.1, top: 0.35))

        XCTAssertEqual(
            TextLayout.assemble([bottom, top, middle]),
            "First\nMiddle\nSecond"
        )
    }

    func testFragmentsOnTheSameRowAreJoinedLeftToRight() {
        let right = TextLine(text: "World", boundingBox: box(x: 0.45, top: 0.2, width: 0.25))
        let left = TextLine(text: "Hello", boundingBox: box(x: 0.1, top: 0.2, width: 0.25))
        let slightJitter = TextLine(text: "Again", boundingBox: box(x: 0.78, top: 0.204, width: 0.18))

        XCTAssertEqual(
            TextLayout.assemble([right, slightJitter, left]),
            "Hello World Again"
        )
    }

    func testBlankLinesAreIgnored() {
        let blank = TextLine(text: "   ", boundingBox: box(x: 0.1, top: 0.2))
        let visible = TextLine(text: "Kept", boundingBox: box(x: 0.1, top: 0.4))
        let empty = TextLine(text: "", boundingBox: box(x: 0.1, top: 0.6))

        XCTAssertEqual(TextLayout.assemble([blank, visible, empty]), "Kept")
    }

    func testCloselyStackedLinesStaySeparate() {
        let first = TextLine(text: "One", boundingBox: box(x: 0.1, top: 0.2, height: 0.08))
        let second = TextLine(text: "Two", boundingBox: box(x: 0.1, top: 0.29, height: 0.08))

        XCTAssertEqual(TextLayout.assemble([second, first]), "One\nTwo")
    }
}
