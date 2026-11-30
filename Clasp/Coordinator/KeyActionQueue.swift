//
//  KeyActionQueue.swift
//  Clasp
//

import Foundation

/// 키패드 동작을 순서대로 실행한다. 취소된 요청도 끝날 때까지 기다려 새 동작과 전송이 겹치지 않게 한다.
@MainActor
final class KeyActionQueue {
    private var tail: Task<Void, Never>?
    private var actions: [UUID: Task<Void, Never>] = [:]

    @discardableResult
    func enqueue(_ action: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let id = UUID()
        let previous = tail
        let task = Task { [weak self] in
            await previous?.value
            if !Task.isCancelled { await action() }
            self?.finished(id)
        }
        actions[id] = task
        tail = task
        return task
    }

    func cancelAll() {
        for task in actions.values { task.cancel() }
    }

    private func finished(_ id: UUID) {
        actions[id] = nil
        if actions.isEmpty { tail = nil }
    }
}
