//
//  TrialRunTests.swift
//  ClaspTests
//

import Testing
@testable import Clasp

struct TrialRunTests {
    private let action: ActionSpec = .menu(path: ["파일", "x"])

    @Test func availabilityOrder() {
        func a(_ action: ActionSpec?, _ id: String?, _ running: Bool, _ trusted: Bool) -> TrialRunPolicy.Availability {
            TrialRunPolicy.availability(action: action, bundleId: id, appRunning: running, accessibilityTrusted: trusted)
        }
        #expect(a(action, nil, true, true) == .noApp)
        #expect(a(nil, "b", true, true) == .noAction)
        #expect(a(action, "b", false, true) == .appNotRunning)
        #expect(a(action, "b", true, false) == .noAccessibility)
        #expect(a(action, "b", true, true) == .ready)
        #expect(a(action, "b", true, true).isReady)
    }

    @Test func appOpenTrialAllowsStoppedAppWithoutAccessibility() {
        #expect(TrialRunPolicy.availability(action: .activateApp, bundleId: nil,
                                            appRunning: false, accessibilityTrusted: false) == .noApp)
        #expect(TrialRunPolicy.availability(action: .activateApp, bundleId: "b",
                                            appRunning: false, accessibilityTrusted: false) == .ready)
        let outcome = TrialOutcome.from(.appActivated(AppActivation(pid: 5, disposition: .launched)))
        #expect(outcome.isSuccess)
        #expect(outcome.message == "실행됨 · 앱을 실행함")
    }

    @Test func incompleteEditHasNoAction() {
        var editor = ActionEditor()
        editor.kind = .menu
        editor.menuPath = ["파일", ""]  // 미완성
        #expect(TrialRunPolicy.availability(action: editor.action, bundleId: "b", appRunning: true, accessibilityTrusted: true) == .noAction)
        editor.menuPath = ["파일", "x"]
        #expect(TrialRunPolicy.availability(action: editor.action, bundleId: "b", appRunning: true, accessibilityTrusted: true) == .ready)
    }

    @Test func outcomeFromActionResult() {
        #expect(TrialOutcome.from(.success) == .executed)
        #expect(TrialOutcome.from(.skippedNotFrontmost) == .leftForeground)
        let f = ActionFailure(kind: .menuNotFound, message: "m", location: "2번째 단계")
        #expect(TrialOutcome.from(.failure(f)) == .failed(f.summary))
        #expect(TrialOutcome.executed.isSuccess)
        #expect(!TrialOutcome.activationTimeout.isSuccess)
        #expect(TrialOutcome.activationTimeout.message == "실패: 대상 앱이 2초 안에 앞으로 나오지 않음")
    }

    @Test func waitSucceedsWhenCheckBecomesTrue() async {
        let counter = Counter()
        let ok = await FrontmostWait.wait(timeout: .seconds(2), interval: .milliseconds(5)) { await counter.next() >= 3 }
        #expect(ok)
    }

    @Test func waitTimesOut() async {
        let ok = await FrontmostWait.wait(timeout: .milliseconds(40), interval: .milliseconds(5)) { false }
        #expect(!ok)
    }

    @Test func waitChecksOnceEvenWithZeroTimeout() async {
        let ok = await FrontmostWait.wait(timeout: .zero, interval: .milliseconds(5)) { true }
        #expect(ok)
    }
}

private actor Counter {
    var n = 0
    func next() -> Int { n += 1; return n }
}
