//
//  P1bTestConfig.swift
//  Clasp
//

import Foundation
import ClaspDevice
import OSLog

/// P1b 시험 설정 파일(~/Library/Application Support/Clasp/p1b-test.json). P6 이후 config.json으로 대체된다.
nonisolated struct P1bTestConfig: Codable, Sendable, Equatable {
    var items: [P1bTestItem]
}

nonisolated struct P1bTestItem: Codable, Sendable, Equatable {
    enum Kind: String, Codable, Sendable { case keystroke, menu }
    struct Combo: Codable, Sendable, Equatable {
        var key: String
        var modifiers: [String]
    }

    var name: String
    var bundleId: String
    var kind: Kind
    var keyCombo: Combo?
    var menuPath: [String]?

    func action() throws(P1bConfigError) -> P1bAction {
        switch kind {
        case .keystroke:
            guard let keyCombo else { throw .invalid("\(name): keyCombo 없음") }
            var mods: [KeyModifier] = []
            for m in keyCombo.modifiers {
                guard let mod = KeyModifier(name: m) else { throw .invalid("\(name): 알 수 없는 수정키 \"\(m)\"") }
                mods.append(mod)
            }
            return .keystroke(KeyCombo(key: keyCombo.key, modifiers: mods))
        case .menu:
            guard let menuPath, !menuPath.isEmpty else { throw .invalid("\(name): menuPath 없음") }
            return .menu(path: menuPath)
        }
    }
}

nonisolated enum P1bConfigError: Error, Equatable {
    case invalid(String)
}

nonisolated enum P1bTestConfigStore {
    static let lightroomPresetPlaceholder = "<프리셋명>"

    static var directoryURL: URL {
        URL.applicationSupportDirectory.appending(path: "Clasp", directoryHint: .isDirectory)
    }

    static var fileURL: URL {
        directoryURL.appending(path: "p1b-test.json", directoryHint: .notDirectory)
    }

    static let example = P1bTestConfig(items: [
        P1bTestItem(name: "Logic Pro ⌘B", bundleId: "com.apple.logic10", kind: .keystroke,
                    keyCombo: .init(key: "b", modifiers: ["cmd"]), menuPath: nil),
        P1bTestItem(name: "Logic Pro ⌥⌘E", bundleId: "com.apple.logic10", kind: .keystroke,
                    keyCombo: .init(key: "e", modifiers: ["cmd", "option"]), menuPath: nil),
        P1bTestItem(name: "Lightroom Classic ⌘⇧E", bundleId: "com.adobe.LightroomClassicCC7", kind: .keystroke,
                    keyCombo: .init(key: "e", modifiers: ["cmd", "shift"]), menuPath: nil),
        P1bTestItem(name: "Lightroom Classic 메뉴 Export with Preset", bundleId: "com.adobe.LightroomClassicCC7",
                    kind: .menu, keyCombo: nil, menuPath: ["File", "Export with Preset", lightroomPresetPlaceholder]),
    ])

    /// 파일을 읽는다. 없으면 예시를 만들어 쓰고 그 내용을 돌려준다. 파싱 오류는 문자열로.
    static func load() -> Result<P1bTestConfig, P1bTestConfigLoadError> {
        let fm = FileManager.default
        if !fm.fileExists(atPath: fileURL.path) {
            do {
                try fm.createDirectory(at: directoryURL, withIntermediateDirectories: true)
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                try encoder.encode(example).write(to: fileURL, options: .atomic)
                Logger.action.info("p1b-test.json 예시 생성: \(fileURL.path, privacy: .public)")
            } catch {
                return .failure(P1bTestConfigLoadError(message: "예시 파일 생성 실패: \(error.localizedDescription)"))
            }
        }
        do {
            let data = try Data(contentsOf: fileURL)
            return .success(try JSONDecoder().decode(P1bTestConfig.self, from: data))
        } catch {
            return .failure(P1bTestConfigLoadError(message: "p1b-test.json 읽기 실패: \(error)"))
        }
    }
}

nonisolated struct P1bTestConfigLoadError: Error, Sendable, Equatable {
    var message: String
}
