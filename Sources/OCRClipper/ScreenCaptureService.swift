import Foundation

enum CaptureOutcome {
    case captured(URL)
    case cancelled
    case failed(String)
}

/// Drives macOS's built-in interactive region selector (`screencapture -i`).
/// The selector is the same crosshair UI used by Cmd+Shift+4; Esc cancels it.
final class ScreenCaptureService {
    private let queue = DispatchQueue(label: "com.swapnil.ocrclipper.capture", qos: .userInitiated)
    private let tempDirectory: URL

    init() {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OCRClipper", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    /// Must be called on the main thread; `completion` is delivered on the main thread.
    func captureInteractive(completion: @escaping (CaptureOutcome) -> Void) {
        let outputURL = tempDirectory.appendingPathComponent("capture-\(UUID().uuidString).png")

        queue.async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", "-s", "-x", "-t", "png", outputURL.path]

            let errorPipe = Pipe()
            process.standardError = errorPipe
            process.standardOutput = Pipe()

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                AppLogger.info("Could not launch screencapture: \(error.localizedDescription)")
                DispatchQueue.main.async { completion(.failed("Could not start the screen capture tool.")) }
                return
            }

            let status = process.terminationStatus
            let fileSize = (try? FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? NSNumber)?.intValue ?? 0

            if status == 0, fileSize > 0 {
                DispatchQueue.main.async { completion(.captured(outputURL)) }
                return
            }

            try? FileManager.default.removeItem(at: outputURL)
            let stderr = String(
                data: errorPipe.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8
            )?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if stderr.isEmpty {
                AppLogger.info("Screen capture ended without an image (status \(status)); treating as cancelled")
            } else {
                AppLogger.info("Screen capture ended without an image (status \(status)): \(stderr)")
            }
            DispatchQueue.main.async { completion(.cancelled) }
        }
    }
}
