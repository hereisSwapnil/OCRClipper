import Foundation

/// Tiny file logger so the background agent can be diagnosed without Console.app.
/// Never log recognized text or image paths: OCR content is private.
enum AppLogger {
    private static let logURL: URL = {
        let directory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("OCRClipper.log")
    }()

    private static let queue = DispatchQueue(label: "com.swapnil.ocrclipper.logger", qos: .utility)

    static func info(_ message: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(timestamp)] \(message)\n"
        queue.async {
            guard let data = line.data(using: .utf8) else { return }
            let manager = FileManager.default
            if manager.fileExists(atPath: logURL.path),
               let handle = try? FileHandle(forWritingTo: logURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? data.write(to: logURL, options: .atomic)
            }
        }
    }
}
