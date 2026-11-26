//
//  AXMenuNavigator.swift
//  Clasp
//

import ApplicationServices

/// AX 기반 메뉴 탐색: 메뉴 막대 -> AXMenuBarItem -> AXMenu -> AXMenuItem -> (AXMenu -> ...).
nonisolated struct AXMenuNavigator: MenuNavigator {
    typealias Node = AXUIElement
    private let app: AXUIElement

    init(pid: pid_t) {
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, ActionExecutor.axTimeoutSeconds)
    }

    func rootItems() throws -> [AXUIElement] {
        guard let bar = try element(app, kAXMenuBarAttribute) else {
            throw MenuAccessError(code: AXError.noValue.rawValue, attribute: kAXMenuBarAttribute)
        }
        return try elements(bar, kAXChildrenAttribute)
    }

    func title(of node: AXUIElement) throws -> String {
        try string(node, kAXTitleAttribute) ?? ""
    }

    func isEnabled(_ node: AXUIElement) throws -> Bool {
        guard let v = try value(node, kAXEnabledAttribute) else { return true }
        return (v as? Bool) ?? true
    }

    func children(of node: AXUIElement) throws -> [AXUIElement] {
        for child in try elements(node, kAXChildrenAttribute) {
            if try string(child, kAXRoleAttribute) == kAXMenuRole {
                return try elements(child, kAXChildrenAttribute)
            }
        }
        return []
    }

    func shortcut(of node: AXUIElement) -> String? {
        guard let char = (try? string(node, kAXMenuItemCmdCharAttribute)) ?? nil, !char.isEmpty else { return nil }
        let mods = ((try? value(node, kAXMenuItemCmdModifiersAttribute)) ?? nil) as? Int ?? 0
        // 비트: 1 shift, 2 option, 4 control, 8 command 없음
        var s = ""
        if mods & 4 != 0 { s += "⌃" }
        if mods & 2 != 0 { s += "⌥" }
        if mods & 1 != 0 { s += "⇧" }
        if mods & 8 == 0 { s += "⌘" }
        return s + char
    }

    // MARK: AX 헬퍼

    private func value(_ el: AXUIElement, _ attribute: String) throws -> CFTypeRef? {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(el, attribute as CFString, &v)
        switch err {
        case .success: return v
        case .noValue, .attributeUnsupported: return nil
        default: throw MenuAccessError(code: err.rawValue, attribute: attribute)
        }
    }

    private func string(_ el: AXUIElement, _ attribute: String) throws -> String? {
        try value(el, attribute) as? String
    }

    private func element(_ el: AXUIElement, _ attribute: String) throws -> AXUIElement? {
        guard let v = try value(el, attribute), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        let child = unsafeDowncast(v, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(child, ActionExecutor.axTimeoutSeconds)
        return child
    }

    private func elements(_ el: AXUIElement, _ attribute: String) throws -> [AXUIElement] {
        guard let array = try value(el, attribute) as? [AXUIElement] else { return [] }
        for child in array { AXUIElementSetMessagingTimeout(child, ActionExecutor.axTimeoutSeconds) }
        return array
    }
}
