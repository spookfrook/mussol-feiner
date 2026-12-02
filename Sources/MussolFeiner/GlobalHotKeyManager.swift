import Carbon
import Foundation

private func mussolHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return status }
    let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    manager.handle()
    return noErr
}

final class GlobalHotKeyManager {
    private let signature: OSType = 0x4D53464E // MSFN
    private var eventHandler: EventHandlerRef?
    private var reference: EventHotKeyRef?
    private var handler: (() -> Void)?

    deinit {
        unregister()
    }

    /// Registra Control + Option + M como toggle global.
    @discardableResult
    func register(handler: @escaping () -> Void) -> OSStatus {
        unregister()
        self.handler = handler

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            mussolHotKeyHandler,
            1,
            &eventType,
            pointer,
            &eventHandler
        )

        guard installStatus == noErr else { return installStatus }
        let hotKeyID = EventHotKeyID(signature: signature, id: 1)
        return RegisterEventHotKey(
            UInt32(kVK_ANSI_M),
            UInt32(controlKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &reference
        )
    }

    func unregister() {
        if let reference {
            UnregisterEventHotKey(reference)
            self.reference = nil
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    fileprivate func handle() {
        handler?()
    }
}
