import AppKit
import Foundation
import OCRClipperCore
import ServiceManagement

// Login item helpers used by the install/uninstall scripts and for diagnostics.
if CommandLine.arguments.count == 2 {
    switch CommandLine.arguments[1] {
    case "--login-item-status":
        print(SMAppService.mainApp.status.rawValue)
        exit(EXIT_SUCCESS)
    case "--register-login-item":
        do {
            try SMAppService.mainApp.register()
            print(SMAppService.mainApp.status.rawValue)
            exit(EXIT_SUCCESS)
        } catch {
            FileHandle.standardError.write(Data("Could not register login item: \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    case "--unregister-login-item":
        do {
            try SMAppService.mainApp.unregister()
            exit(EXIT_SUCCESS)
        } catch {
            FileHandle.standardError.write(Data("Could not unregister login item: \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    default:
        break
    }
}

// Headless mode used by tests and smoke checks: `OCRClipper --ocr <image.png>`.
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--ocr" {
    let imageURL = URL(fileURLWithPath: CommandLine.arguments[2])
    do {
        let text = try OCRService.recognizeText(at: imageURL)
        print(text)
        exit(EXIT_SUCCESS)
    } catch {
        FileHandle.standardError.write(Data("OCR failed: \(error.localizedDescription)\n".utf8))
        exit(EXIT_FAILURE)
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
