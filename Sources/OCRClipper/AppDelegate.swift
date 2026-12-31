import AppKit
import CoreGraphics
import OCRClipperCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let captureService = ScreenCaptureService()
    private let hotKeyManager = HotKeyManager()
    private let ocrQueue = DispatchQueue(label: "com.swapnil.ocrclipper.ocr", qos: .userInitiated)

    private var statusItem: NSStatusItem!
    private var captureItem: NSMenuItem!
    private var permissionItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!

    private var isCapturing = false
    private var hotKeyAvailable = false
    private var baseStatusTitle = ""
    private var feedbackWorkItem: DispatchWorkItem?
    private var permissionTimer: Timer?
    private var permissionRequestInFlight = false
    private var lastKnownPermission: Bool?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        let version = ProcessInfo.processInfo.operatingSystemVersionString
        AppLogger.info("OCRClipper launched (\(version))")

        configureStatusItem()
        configureLoginItemOnFirstLaunch()
        refreshLaunchAtLoginItem()

        hotKeyManager.onPressed = { [weak self] in self?.startCapture() }
        hotKeyAvailable = hotKeyManager.register()
        if hotKeyAvailable {
            AppLogger.info("Registered global hot key Option+O")
        } else {
            AppLogger.info("Global hot key Option+O is unavailable; use the menu bar item instead")
            showFeedback("Hotkey unavailable", duration: 4.0)
        }

        refreshPermissionItem()
        if !CGPreflightScreenCaptureAccess() {
            AppLogger.info("Screen recording permission is missing at launch")
            requestScreenRecordingPermission()
        }

        prewarmOCR()
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        hotKeyManager.unregister()
        AppLogger.info("OCRClipper terminated")
    }

    // MARK: - Status item and menu

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            if let image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "OCR Clipper") {
                image.isTemplate = true
                button.image = image
                button.imagePosition = .imageLeading
            } else {
                baseStatusTitle = "OCR"
                button.title = baseStatusTitle
            }
            button.toolTip = "OCR Clipper — press ⌥O to capture text"
            button.setAccessibilityLabel("OCR Clipper")
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        captureItem = NSMenuItem(title: "Capture Text   ⌥O", action: #selector(captureFromMenu), keyEquivalent: "")
        captureItem.target = self
        menu.addItem(captureItem)
        menu.addItem(.separator())

        permissionItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        permissionItem.target = self
        menu.addItem(permissionItem)

        launchAtLoginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchAtLoginItem.target = self
        menu.addItem(launchAtLoginItem)

        let restartItem = NSMenuItem(title: "Restart OCR Clipper", action: #selector(restartApp), keyEquivalent: "")
        restartItem.target = self
        menu.addItem(restartItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit OCR Clipper", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        updateCaptureItem()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshPermissionItem()
        refreshLaunchAtLoginItem()
        updateCaptureItem()
    }

    private func updateCaptureItem() {
        if isCapturing {
            captureItem.title = "Select an area…"
            captureItem.isEnabled = false
        } else {
            captureItem.title = hotKeyAvailable ? "Capture Text   ⌥O" : "Capture Text (⌥O unavailable)"
            captureItem.isEnabled = true
        }
    }

    private func showFeedback(_ message: String, duration: TimeInterval) {
        feedbackWorkItem?.cancel()
        guard let button = statusItem.button else { return }
        button.title = "  \(message)"

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.statusItem.button?.title = self.baseStatusTitle
        }
        feedbackWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }

    // MARK: - Screen recording permission

    private func refreshPermissionItem(announceGain: Bool = false) {
        let granted = CGPreflightScreenCaptureAccess()
        let previous = lastKnownPermission
        lastKnownPermission = granted

        if granted {
            stopPermissionPolling()
            permissionItem.title = "Screen Recording: Allowed"
            permissionItem.action = nil
            permissionItem.isEnabled = false
            if announceGain, previous == false {
                AppLogger.info("Screen recording permission granted")
                showFeedback("Ready", duration: 2.0)
            }
        } else {
            permissionItem.title = "Grant Screen Recording…"
            permissionItem.action = #selector(permissionItemClicked)
            permissionItem.isEnabled = true
            if announceGain, previous == true {
                AppLogger.info("Screen recording permission is no longer available")
                showFeedback("Screen permission needed", duration: 3.0)
            }
        }
    }

    private func requestScreenRecordingPermission() {
        guard !CGPreflightScreenCaptureAccess() else {
            refreshPermissionItem()
            return
        }
        startPermissionPolling()
        guard !permissionRequestInFlight else { return }
        permissionRequestInFlight = true

        AppLogger.info("Requesting screen recording permission")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let granted = CGRequestScreenCaptureAccess()
            AppLogger.info("Screen recording permission prompt finished (granted=\(granted))")
            DispatchQueue.main.async {
                self?.permissionRequestInFlight = false
                self?.refreshPermissionItem(announceGain: true)
            }
        }
    }

    private func startPermissionPolling() {
        guard permissionTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshPermissionItem(announceGain: true)
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    private func stopPermissionPolling() {
        permissionTimer?.invalidate()
        permissionTimer = nil
    }

    private func openScreenRecordingSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ScreenCapture"
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) {
                AppLogger.info("Opened Screen Recording settings")
                return
            }
        }
        AppLogger.info("Could not open Screen Recording settings")
    }

    @objc private func permissionItemClicked() {
        requestScreenRecordingPermission()
        openScreenRecordingSettings()
        showFeedback("Allow Screen Recording", duration: 3.5)
    }

    // MARK: - Capture and OCR

    @objc private func captureFromMenu() {
        startCapture()
    }

    private func startCapture() {
        guard !isCapturing else { return }
        guard CGPreflightScreenCaptureAccess() else {
            AppLogger.info("Capture blocked: screen recording permission is not granted")
            requestScreenRecordingPermission()
            openScreenRecordingSettings()
            showFeedback("Allow Screen Recording", duration: 3.5)
            return
        }

        isCapturing = true
        updateCaptureItem()
        AppLogger.info("Starting interactive region capture")

        captureService.captureInteractive { [weak self] outcome in
            self?.handleCapture(outcome)
        }
    }

    private func handleCapture(_ outcome: CaptureOutcome) {
        switch outcome {
        case .cancelled:
            isCapturing = false
            updateCaptureItem()
            AppLogger.info("Capture cancelled")

        case .failed(let message):
            isCapturing = false
            updateCaptureItem()
            AppLogger.info("Capture failed: \(message)")
            showFeedback("Capture failed", duration: 3.0)

        case .captured(let imageURL):
            ocrQueue.async { [weak self] in
                let result: Result<String, Error>
                do {
                    result = .success(try OCRService.recognizeText(at: imageURL))
                } catch {
                    result = .failure(error)
                }
                try? FileManager.default.removeItem(at: imageURL)
                DispatchQueue.main.async {
                    self?.finishCapture(result)
                }
            }
        }
    }

    private func finishCapture(_ result: Result<String, Error>) {
        isCapturing = false
        updateCaptureItem()

        switch result {
        case .failure(let error):
            AppLogger.info("OCR failed: \(error.localizedDescription)")
            showFeedback("OCR failed", duration: 3.0)

        case .success(let rawText):
            let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                AppLogger.info("OCR finished but found no text")
                showFeedback("No text found", duration: 2.5)
                return
            }

            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            if pasteboard.setString(text, forType: .string) {
                AppLogger.info("Copied \(text.count) characters to the clipboard")
                showFeedback("Copied", duration: 2.0)
            } else {
                AppLogger.info("Could not write OCR result to the clipboard")
                showFeedback("Clipboard failed", duration: 3.0)
            }
        }
    }

    /// Loads Vision's recognizer in the background so the first real capture is quick.
    private func prewarmOCR() {
        ocrQueue.async {
            let started = Date()
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            if let context = CGContext(
                data: nil,
                width: 16,
                height: 16,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
                context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
                if let image = context.makeImage() {
                    _ = try? OCRService.recognizeText(in: image)
                }
            }
            let elapsed = String(format: "%.2f", Date().timeIntervalSince(started))
            AppLogger.info("OCR engine prewarm finished in \(elapsed)s")
        }
    }

    // MARK: - Launch at login

    private func configureLoginItemOnFirstLaunch() {
        let defaults = UserDefaults.standard
        let key = "didConfigureLoginItem"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }

        let service = SMAppService.mainApp
        guard service.status != .enabled, service.status != .requiresApproval else { return }
        do {
            try service.register()
            AppLogger.info("Registered OCRClipper as a login item")
        } catch {
            AppLogger.info("Automatic login item registration failed: \(error.localizedDescription)")
        }
    }

    private func refreshLaunchAtLoginItem() {
        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLoginItem.title = "Launch at Login"
            launchAtLoginItem.state = .on
        case .requiresApproval:
            launchAtLoginItem.title = "Launch at Login (approve in Settings…)"
            launchAtLoginItem.state = .mixed
        default:
            launchAtLoginItem.title = "Launch at Login"
            launchAtLoginItem.state = .off
        }
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
            return
        }

        do {
            if service.status == .enabled {
                try service.unregister()
                AppLogger.info("Disabled launch at login")
            } else {
                try service.register()
                AppLogger.info("Enabled launch at login")
            }
        } catch {
            AppLogger.info("Launch at login update failed: \(error.localizedDescription)")
            showFeedback("Login item failed", duration: 3.0)
        }
        refreshLaunchAtLoginItem()
    }

    // MARK: - App control

    @objc private func restartApp() {
        let bundlePath = Bundle.main.bundleURL.path
        AppLogger.info("Restarting OCRClipper")

        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = ["-c", "sleep 0.8; /usr/bin/open -n \"$1\"", "ocrclipper-relaunch", bundlePath]
        do {
            try helper.run()
        } catch {
            AppLogger.info("Restart helper failed: \(error.localizedDescription)")
            showFeedback("Restart failed", duration: 3.0)
            return
        }
        NSApp.terminate(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
