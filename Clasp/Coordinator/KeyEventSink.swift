//
//  KeyEventSink.swift
//  Clasp
//

import ClaspDevice
import OSLog

/// P4 임시 수신부: 키 이벤트를 input 로그에 Key ID와 행·열로 남긴다.
/// P6 Coordinator로 대체한다(키 → 바인딩 → 동작 실행).
@MainActor
final class KeyEventSink {
    private(set) var receivedCount = 0

    func handle(_ event: KeyEvent) {
        receivedCount += 1
        if let position = KeyLayout.position(ofKeyID: event.keyID) {
            Logger.input.info("키 누름 Key ID \(event.keyID, privacy: .public) (행 \(position.row, privacy: .public) 열 \(position.column, privacy: .public))")
        } else {
            Logger.input.warning("키 누름 Key ID \(event.keyID, privacy: .public) (행·열 없음)")
        }
    }
}
