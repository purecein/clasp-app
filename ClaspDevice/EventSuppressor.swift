//
//  EventSuppressor.swift
//  ClaspDevice
//

import CoreGraphics
import Darwin
import Dispatch
import Foundation
import OSLog
import Synchronization

/// D1: 키패드에서 온 키 이벤트만 CGEventTap으로 버린다.
///
/// 비공개 심볼(CGEventCopyIOHIDEvent, IOHIDEventGetSenderID)은 이 파일 안에서만 dlsym으로 찾는다.
/// 하나라도 없으면 탭을 만들지 않고(= 차단 없이 모든 이벤트 통과) status가 .symbolsMissing이 된다.
///
/// 동시성: 탭의 run loop source를 메인 런루프(common modes)에 등록하므로 탭 콜백은 메인 스레드에서 불린다.
/// 그래도 콜백은 스레드 안전한 TapContext(Mutex 보호)만 만지고, 생명주기(start/stop)는 메인 액터다.
@MainActor
public final class EventSuppressor {
    public enum Status: Sendable, Equatable {
        /// 차단 중(탭 동작)
        case active
        /// 꺼짐(start 전, 또는 stop 후)
        case off
        /// CGEvent.tapCreate가 nil을 돌려줌(보통 손쉬운 사용 권한 없음)
        case tapCreationFailed
        /// 비공개 심볼을 찾지 못해 차단 기능을 끈 상태
        case symbolsMissing
    }

    public enum TapLocation: Sendable {
        case hid
        case session
    }

    public private(set) var status: Status = .off

    private let store: KeypadIDStore
    private let location: TapLocation
    private var context: TapContext?
    /// 탭 콜백 refcon으로 넘긴 context의 +1 참조(stop에서 해제).
    private var retainedRefcon: Unmanaged<TapContext>?
    private var runLoopSource: CFRunLoopSource?
    private var tapPort: CFMachPort?

    public init(store: KeypadIDStore, location: TapLocation = .hid) {
        self.store = store
        self.location = location
    }

    /// 진단 로그 켬/끔. 켜면 키 이벤트마다 input 로그 한 줄. 탭이 있을 때만 의미가 있다.
    public var diagnosticsEnabled: Bool = false {
        didSet { context?.setDiagnostics(diagnosticsEnabled) }
    }

    /// 보낸 장치를 알 수 없어 통과시킨 이벤트 수(설계 7장).
    public var unknownSenderCount: Int { context?.unknownSenderCount ?? 0 }

    public func start() {
        guard status != .active else { return }
        stop()

        guard let symbols = PrivateHIDSymbols.load() else {
            status = .symbolsMissing
            Logger.input.warning("비공개 심볼(CGEventCopyIOHIDEvent/IOHIDEventGetSenderID)을 찾지 못함. 입력 차단을 끈 채 동작")
            return
        }

        let context = TapContext(store: store, symbols: symbols, diagnostics: diagnosticsEnabled)
        let refcon = Unmanaged.passRetained(context)
        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)

        guard let port = CGEvent.tapCreate(
            tap: location == .hid ? .cghidEventTap : .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: tapCallback,
            userInfo: refcon.toOpaque()
        ) else {
            refcon.release()
            status = .tapCreationFailed
            Logger.input.error("이벤트 탭 생성 실패(손쉬운 사용 권한 필요)")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        context.setPort(port)

        self.context = context
        self.retainedRefcon = refcon
        self.tapPort = port
        self.runLoopSource = source
        status = .active
        Logger.input.info("이벤트 탭 시작 location=\(self.location == .hid ? "cghidEventTap" : "cgSessionEventTap", privacy: .public)")
    }

    /// 탭 비활성화, run loop source 제거, CFMachPort invalidate, refcon 해제.
    public func stop() {
        if let port = tapPort {
            CGEvent.tapEnable(tap: port, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
            CFMachPortInvalidate(port)
            Logger.input.info("이벤트 탭 중지 (알 수 없는 sender로 통과한 이벤트 \(self.context?.unknownSenderCount ?? 0, privacy: .public)개)")
        }
        context?.setPort(nil)
        runLoopSource = nil
        tapPort = nil
        retainedRefcon?.release()
        retainedRefcon = nil
        context = nil
        status = .off
    }
}

// MARK: - 비공개 심볼 (이 파일 안에서만)

private struct PrivateHIDSymbols: Sendable {
    typealias CopyIOHIDEvent = @convention(c) (CGEvent) -> UnsafeMutableRawPointer?
    typealias GetSenderID = @convention(c) (UnsafeMutableRawPointer) -> UInt64

    let copyIOHIDEvent: CopyIOHIDEvent
    let getSenderID: GetSenderID

    static func load() -> PrivateHIDSymbols? {
        let handle = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        guard let copy = dlsym(handle, "CGEventCopyIOHIDEvent"),
              let sender = dlsym(handle, "IOHIDEventGetSenderID") else {
            return nil
        }
        return PrivateHIDSymbols(
            copyIOHIDEvent: unsafeBitCast(copy, to: CopyIOHIDEvent.self),
            getSenderID: unsafeBitCast(sender, to: GetSenderID.self)
        )
    }

    /// IOHID 이벤트가 없으면 nil. 복사본(+1)은 여기서 해제한다.
    func senderID(of event: CGEvent) -> UInt64? {
        guard let hidEvent = copyIOHIDEvent(event) else { return nil }
        let id = getSenderID(hidEvent)
        Unmanaged<AnyObject>.fromOpaque(hidEvent).release()
        return id
    }
}

// MARK: - 탭 콜백

private struct PortBox: @unchecked Sendable {
    let port: CFMachPort
}

private final class TapContext: Sendable {
    let store: KeypadIDStore
    let symbols: PrivateHIDSymbols
    private let diagnostics: Mutex<Bool>
    private let unknownCount = Mutex(0)
    private let port = Mutex<PortBox?>(nil)

    init(store: KeypadIDStore, symbols: PrivateHIDSymbols, diagnostics: Bool) {
        self.store = store
        self.symbols = symbols
        self.diagnostics = Mutex(diagnostics)
    }

    func setDiagnostics(_ value: Bool) { diagnostics.withLock { $0 = value } }
    func setPort(_ value: CFMachPort?) { port.withLock { $0 = value.map(PortBox.init) } }
    var unknownSenderCount: Int { unknownCount.withLock { $0 } }

    func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            let reason = type == .tapDisabledByTimeout ? "timeout" : "userInput"
            Logger.input.error("이벤트 탭 비활성화 reason=\(reason, privacy: .public)")
            if let box = port.withLock({ $0 }) {
                CGEvent.tapEnable(tap: box.port, enable: true)
                if CGEvent.tapIsEnabled(tap: box.port) {
                    Logger.input.notice("이벤트 탭 재활성화 reason=\(reason, privacy: .public)")
                } else {
                    Logger.input.error("이벤트 탭 재활성화 실패 reason=\(reason, privacy: .public)")
                }
            } else {
                Logger.input.error("이벤트 탭 재활성화 실패 reason=\(reason, privacy: .public) port=missing")
            }
            return Unmanaged.passUnretained(event)
        case .keyDown, .keyUp, .flagsChanged:
            break
        default:
            return Unmanaged.passUnretained(event)
        }

        let diagnosticsStart = diagnostics.withLock { $0 } ? DispatchTime.now().uptimeNanoseconds : nil
        let sender = symbols.senderID(of: event)
        let ids = store.ids
        let verdict = SuppressionPolicy.evaluate(senderID: sender, ids: ids)
        if sender == nil || sender == 0 {
            unknownCount.withLock { $0 += 1 }
        }

        if verdict.drop {
            // 탭에는 독립적인 장치 판별 근거가 없으므로 모든 차단을 재현 시점과 대조할 수 있게 남긴다.
            Logger.input.notice("""
                이벤트 탭 차단 action=drop type=\(type.rawValue, privacy: .public) \
                sender=\(hex(sender), privacy: .public) \
                matchA=\(String(describing: verdict.matchA), privacy: .public) matchB=\(String(describing: verdict.matchB), privacy: .public)
                """)
        }

        if let diagnosticsStart {
            let callbackWorkNs = DispatchTime.now().uptimeNanoseconds - diagnosticsStart
            let timestamp = event.timestamp
            // CGEvent 타임스탬프는 부팅 기준 근사값이다. 비교할 수 없는 값은 미측정으로 남긴다.
            let eventAgeMs = timestamp > 0 && timestamp <= diagnosticsStart
                ? String((diagnosticsStart - timestamp) / 1_000_000) : "unknown"
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            Logger.input.info("""
                key type=\(type.rawValue, privacy: .public) keyCode=\(keyCode, privacy: .public) \
                sender=\(hex(sender), privacy: .public) \
                A.device=\(hex(ids.a.device), privacy: .public) A.events=\(hexList(ids.a.eventServices), privacy: .public) \
                B.device=\(hex(ids.b.device), privacy: .public) B.events=\(hexList(ids.b.eventServices), privacy: .public) \
                matchA=\(String(describing: verdict.matchA), privacy: .public) matchB=\(String(describing: verdict.matchB), privacy: .public) \
                action=\(verdict.drop ? "drop" : "pass", privacy: .public) \
                eventAgeMs=\(eventAgeMs, privacy: .public) callbackWorkNs=\(callbackWorkNs, privacy: .public)
                """)
        }
        return verdict.drop ? nil : Unmanaged.passUnretained(event)
    }
}

private let tapCallback: CGEventTapCallBack = { _, type, event, refcon in
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let context = Unmanaged<TapContext>.fromOpaque(refcon).takeUnretainedValue()
    return context.handle(type: type, event: event)
}
