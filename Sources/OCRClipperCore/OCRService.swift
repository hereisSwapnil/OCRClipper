import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum OCRServiceError: Error, LocalizedError, Equatable {
    case unreadableImage(String)
    case recognitionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unreadableImage(let path):
            return "Could not read an image at \(path)"
        case .recognitionFailed(let reason):
            return "Text recognition failed: \(reason)"
        }
    }
}

/// Offline OCR backed by Apple's Vision framework.
public enum OCRService {
    /// Recognizes text in an image file and returns it in reading order.
    public static func recognizeText(at url: URL) throws -> String {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw OCRServiceError.unreadableImage(url.path)
        }

        let lines = try recognizeLines(at: url, fallbackImage: image)
        return TextLayout.assemble(lines)
    }

    /// Recognizes text in an image and returns it in reading order.
    public static func recognizeText(in image: CGImage) throws -> String {
        let lines = try recognizeLines(in: image)
        return TextLayout.assemble(lines)
    }

    /// Runs Vision's accurate text recognizer and returns raw observations.
    public static func recognizeLines(in image: CGImage) throws -> [TextLine] {
        let preparedImage = prepareImageForVision(image)
        guard let temporaryURL = temporaryPNGURL(for: preparedImage) else {
            throw OCRServiceError.recognitionFailed("Could not encode image for text recognition")
        }
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        return try recognizeLines(at: temporaryURL, fallbackImage: preparedImage)
    }

    private static func recognizeLines(at url: URL, fallbackImage: CGImage) throws -> [TextLine] {
        let request = makeTextRequest(usesCPUOnly: false)

        do {
            try VNImageRequestHandler(url: url, options: [:]).perform([request])
        } catch {
            // Retry on CPU with an ImageIO-encoded PNG if Vision's GPU/ANE path
            // fails (e.g. CRImageReaderError on certain regions/formats).
            // Interactive selections can be very short or narrow even when the
            // source PNG is valid. Vision's image reader rejects some of those
            // dimensions, so the retry must use the same preparation path as
            // in-memory images instead of retrying the original pixels.
            let preparedFallback = prepareImageForVision(fallbackImage)
            guard let fallbackURL = temporaryPNGURL(for: preparedFallback) else {
                throw OCRServiceError.recognitionFailed(error.localizedDescription)
            }
            defer { try? FileManager.default.removeItem(at: fallbackURL) }
            let fallbackRequest = makeTextRequest(usesCPUOnly: true)
            do {
                try VNImageRequestHandler(url: fallbackURL, options: [:]).perform([fallbackRequest])
                return extractLines(from: fallbackRequest.results ?? [])
            } catch {
                throw OCRServiceError.recognitionFailed(error.localizedDescription)
            }
        }

        return extractLines(from: request.results ?? [])
    }

    private static func makeTextRequest(usesCPUOnly: Bool) -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.usesCPUOnly = usesCPUOnly
        if #available(macOS 13.0, *) {
            request.automaticallyDetectsLanguage = true
        }
        return request
    }

    private static func extractLines(from observations: [VNRecognizedTextObservation]) -> [TextLine] {
        observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let text = candidate.string
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return TextLine(text: text, boundingBox: observation.boundingBox)
        }
    }

    /// Upscales very small captures so Vision's text detector has enough pixels to work with.
    private static func prepareImageForVision(_ image: CGImage) -> CGImage {
        let minDimension = 64
        let width = image.width
        let height = image.height
        guard width > 0, height > 0, (width < minDimension || height < minDimension) else {
            return image
        }

        let scale = max(Double(minDimension) / Double(width), Double(minDimension) / Double(height))
        let targetWidth = max(minDimension, Int(ceil(Double(width) * scale)))
        let targetHeight = max(minDimension, Int(ceil(Double(height) * scale)))
        return normalizeToSRGB(image, width: targetWidth, height: targetHeight) ?? image
    }

    private static func normalizeToSRGB(_ image: CGImage, width: Int? = nil, height: Int? = nil) -> CGImage? {
        let targetWidth = width ?? image.width
        let targetHeight = height ?? image.height
        guard targetWidth > 0, targetHeight > 0 else { return nil }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        // Vision is most reliable with an explicit 32-bit little-endian BGRA
        // buffer. The previous premultiplied-last layout was accepted for some
        // PNGs but rejected for valid in-memory CGImages on current macOS.
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue
            | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let context = CGContext(
            data: nil,
            width: targetWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        return context.makeImage()
    }

    private static func temporaryPNGURL(for image: CGImage) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ocr-\(UUID().uuidString).png")
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        do {
            try (data as Data).write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
