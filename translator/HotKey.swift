//
//  HotKey.swift
//  translator
//

import Carbon.HIToolbox

/// A system-wide keyboard shortcut. Carbon's hot key API is still the supported way to do this in a
/// sandboxed app: it needs no Accessibility permission because the app never sees other keystrokes.
@MainActor
final class HotKey {

    private static let signature: OSType = 0x54524E53 // "TRNS"
    private static var nextID: UInt32 = 1

    let id: UInt32
    private let action: () -> Void
    // Written only in init, then read once in deinit.
    nonisolated(unsafe) private var hotKeyRef: EventHotKeyRef?
    nonisolated(unsafe) private var handlerRef: EventHandlerRef?

    /// Returns nil if the shortcut cannot be registered, for example because it is already taken.
    init?(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        self.action = action

        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var pressedID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &pressedID)
            let hotKey = Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
            // Carbon delivers application events on the main thread.
            return MainActor.assumeIsolated {
                guard pressedID.signature == HotKey.signature, pressedID.id == hotKey.id else {
                    return OSStatus(eventNotHandledErr)
                }
                hotKey.action()
                return noErr
            }
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)

        let registered = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), EventHotKeyID(signature: Self.signature, id: id),
                                             GetApplicationEventTarget(), 0, &hotKeyRef)
        guard installed == noErr, registered == noErr else { return nil }
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}
