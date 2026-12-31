import Carbon
import Foundation

/// Registers a system-wide Option+O hot key using the Carbon hot key API.
/// Carbon hot keys work in background agents and do not need Accessibility access.
final class HotKeyManager {
    private static let signature: OSType = 0x4F435243 // 'OCRC'

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    /// Called on the main queue whenever the hot key is pressed.
    var onPressed: (() -> Void)?

    @discardableResult
    func register() -> Bool {
        guard hotKeyRef == nil else { return true }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyCallback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
        guard installStatus == noErr else {
            AppLogger.info("Hot key handler install failed (status \(installStatus))")
            return false
        }

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_O),
            UInt32(optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else {
            AppLogger.info("Hot key registration failed (status \(status))")
            if let handlerRef {
                RemoveEventHandler(handlerRef)
                self.handlerRef = nil
            }
            return false
        }

        hotKeyRef = reference
        return true
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
    }

    fileprivate func hotKeyPressed() {
        DispatchQueue.main.async { [weak self] in
            self?.onPressed?()
        }
    }

    deinit {
        unregister()
    }
}

private let hotKeyCallback: EventHandlerUPP = { _, _, userData -> OSStatus in
    guard let userData else { return noErr }
    let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    manager.hotKeyPressed()
    return noErr
}
