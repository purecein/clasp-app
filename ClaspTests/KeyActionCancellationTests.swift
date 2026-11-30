//
//  KeyActionCancellationTests.swift
//  ClaspTests
//

import Testing
@testable import Clasp

@MainActor
struct KeyActionCancellationTests {
    private static let first = KeyCombo(key: "a", modifiers: [])
    private static let second = KeyCombo(key: "b", modifiers: [])
    private static let fresh = KeyCombo(key: "c", modifiers: [])

    @Test(arguments: [0, 5_000])
    func cancellationDropsRemainingStepsAndQueuedAction(delay: Int) async {
        let queue = KeyActionQueue()
        let steps = [KeyStep(combo: Self.first, delayMs: 0), KeyStep(combo: Self.second, delayMs: delay)]
        var sent: [KeyCombo] = []
        var restart: Task<Void, Never>?
        var sequenceResult: ActionResult?

        func interruptAndRestart() {
            queue.cancelAll()
            restart = queue.enqueue { sent.append(Self.fresh) }
        }

        let running = queue.enqueue {
            sequenceResult = await ActionExecutor.runKeySequence(steps, stillFrontmost: { true }) { combo in
                sent.append(combo)
                if combo == Self.first {
                    if delay == 0 {
                        interruptAndRestart()
                    } else {
                        // The main actor can run this when the sequence suspends for its next step.
                        Task { interruptAndRestart() }
                    }
                }
                return .success
            }
        }
        let queued = queue.enqueue { sent.append(Self.first) }

        await running.value
        await queued.value
        await restart?.value
        #expect(sequenceResult == .failure(.init(kind: .cancelled, message: "", location: "2/2번째 단계 앞")))
        #expect(sent == [Self.first, Self.fresh])
    }

    @Test func cancellationBeforeQueueStartsSendsNothing() async {
        let queue = KeyActionQueue()
        let pending = queue.enqueue { Issue.record("취소된 대기 동작이 실행됨") }
        queue.cancelAll()
        await pending.value
    }

    @Test func sequenceChecksForegroundBeforeEachStep() async {
        let steps = [KeyStep(combo: Self.first, delayMs: 0), KeyStep(combo: Self.second, delayMs: 0)]
        var sent: [KeyCombo] = []
        let result = await ActionExecutor.runKeySequence(steps, stillFrontmost: { sent.isEmpty }) {
            sent.append($0)
            return .success
        }
        #expect(result == .failure(.init(kind: .leftForeground, message: "남은 단계를 보내지 않음", location: "2/2번째 단계 앞")))
        #expect(sent == [Self.first])
    }
}
