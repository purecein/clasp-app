import Testing
@testable import ClaspDevice

@MainActor
struct TerminationLEDTests {
    @Test func attemptsEveryKeyWithSteadyOffAndReportsOnlyConfirmedKeys() async {
        var attempts: [Int] = []
        var confirmed: [Int] = []
        await SayoDevice6x4F.writeTerminationLEDs(keyCount: 24, onConfirmed: { confirmed.append($0) }) { key, state in
            attempts.append(key)
            #expect(state.color == RGB(red: 0, green: 0, blue: 0))
            #expect(state.effect == .steady)
            if key == 0 || key == 12 { throw KeypadDeviceError.echoMissing }
        }
        #expect(attempts == Array(0..<24))
        #expect(confirmed == (0..<24).filter { $0 != 0 && $0 != 12 })
    }

    @Test func cancellationStopsSubsequentWrites() async {
        let run = Task {
            var attempts: [Int] = []
            var confirmed: [Int] = []
            await SayoDevice6x4F.writeTerminationLEDs(keyCount: 24, onConfirmed: { confirmed.append($0) }) { key, _ in
                attempts.append(key)
                withUnsafeCurrentTask { $0?.cancel() }
            }
            #expect(attempts == [0])
            #expect(confirmed == [0])
        }
        await run.value
    }
}
