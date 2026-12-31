import XCTest
@testable import OCRClipperCore

final class OCRServiceTests: XCTestCase {
    func testRecognizesCleanRenderedText() throws {
        let image = TestImageRenderer.image(lines: ["Hello OCR 123"])
        let text = try OCRService.recognizeText(in: image)

        XCTAssertTrue(text.contains("Hello"), "Recognized text was: \(text)")
        XCTAssertTrue(text.uppercased().contains("OCR"), "Recognized text was: \(text)")
        XCTAssertTrue(text.contains("123"), "Recognized text was: \(text)")
    }

    func testRecognizesMultipleLinesInReadingOrder() throws {
        let image = TestImageRenderer.image(lines: ["First line", "Second line"])
        let text = try OCRService.recognizeText(in: image)

        let firstRange = try XCTUnwrap(text.range(of: "First"))
        let secondRange = try XCTUnwrap(text.range(of: "Second"))
        XCTAssertLessThan(firstRange.lowerBound, secondRange.lowerBound, "Recognized text was: \(text)")
        XCTAssertTrue(text.contains("\n"), "Expected separate lines, got: \(text)")
    }

    func testBlankImageProducesNoText() throws {
        let image = TestImageRenderer.image(lines: [])
        let text = try OCRService.recognizeText(in: image)

        XCTAssertEqual(text.trimmingCharacters(in: .whitespacesAndNewlines), "")
    }

    func testMissingFileThrows() {
        let missingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).png")

        XCTAssertThrowsError(try OCRService.recognizeText(at: missingURL))
    }

}
