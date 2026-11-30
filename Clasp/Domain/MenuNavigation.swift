//
//  MenuNavigation.swift
//  Clasp
//

import Foundation

/// 메뉴 접근 오류(AX 오류 코드 포함).
nonisolated struct MenuAccessError: Error, Sendable, Equatable {
    var code: Int32
    var attribute: String
}

/// 메뉴 트리를 추상화한 것. 실제 구현은 AX(AXMenuNavigator), 테스트는 가짜 트리.
nonisolated protocol MenuNavigator {
    associatedtype Node
    /// 메뉴 막대 항목들.
    func rootItems() throws -> [Node]
    func title(of node: Node) throws -> String
    /// 비활성이면 false. 속성이 없으면 활성으로 본다.
    func isEnabled(_ node: Node) throws -> Bool
    /// 이 항목의 하위 메뉴 항목들(하위 메뉴가 없으면 빈 배열).
    func children(of node: Node) throws -> [Node]
    /// 단축키 표기(없으면 nil). 덤프용.
    func shortcut(of node: Node) -> String?
}

nonisolated enum MenuLookupError: Error, Sendable, Equatable {
    case emptyPath
    /// step은 1부터.
    case notFound(step: Int, title: String, available: [String])
    case disabled(step: Int, title: String)
    case access(step: Int, title: String, error: MenuAccessError)

    var step: Int? {
        switch self {
        case .emptyPath: nil
        case .notFound(let s, _, _), .disabled(let s, _), .access(let s, _, _): s
        }
    }

    /// 사람이 읽는 형식. 예: `2번째 단계 "Export with Preset" 없음. 보이는 항목: [A, B]`
    var message: String {
        switch self {
        case .emptyPath:
            "메뉴 경로가 비어 있음"
        case .notFound(let step, let title, let available):
            "\(step)번째 단계 \"\(title)\" 없음. 보이는 항목: [\(available.joined(separator: ", "))]"
        case .disabled(let step, let title):
            "\(step)번째 단계 \"\(title)\" 비활성"
        case .access(let step, let title, let e):
            "\(step)번째 단계 \"\(title)\" AX 오류 \(e.code) (속성 \(e.attribute))"
        }
    }
}

nonisolated enum MenuTitle {
    static func trimmed(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

nonisolated enum MenuPathResolver {
    /// 제목 배열을 따라 메뉴 막대부터 내려가 마지막 항목을 돌려준다(누르지 않는다).
    /// 중간·마지막 항목이 비활성이면 .disabled.
    static func resolve<Nav: MenuNavigator>(
        path: [String], in nav: Nav
    ) -> Result<Nav.Node, MenuLookupError> {
        guard !path.isEmpty else { return .failure(.emptyPath) }
        var step = 1
        var title = MenuTitle.trimmed(path[0])
        do {
            var candidates = try nav.rootItems()
            var matched: Nav.Node?
            for (index, component) in path.enumerated() {
                step = index + 1
                title = MenuTitle.trimmed(component)
                var found: Nav.Node?
                var available: [String] = []
                for node in candidates {
                    let candidateTitle = MenuTitle.trimmed(try nav.title(of: node))
                    guard !candidateTitle.isEmpty else { continue }
                    if candidateTitle == title, found == nil { found = node }
                    available.append(candidateTitle)
                }
                guard let node = found else {
                    return .failure(.notFound(step: step, title: title, available: available))
                }
                guard try nav.isEnabled(node) else {
                    return .failure(.disabled(step: step, title: title))
                }
                matched = node
                if index < path.count - 1 { candidates = try nav.children(of: node) }
            }
            guard let matched else { return .failure(.emptyPath) }
            return .success(matched)
        } catch let e as MenuAccessError {
            return .failure(.access(step: step, title: title, error: e))
        } catch {
            return .failure(.access(step: step, title: title, error: MenuAccessError(code: -1, attribute: "\(error)")))
        }
    }
}

#if DEBUG
nonisolated enum MenuDumper {
    /// 메뉴 트리를 들여쓰기 줄 목록으로 만든다. 줄 형식: `<들여쓰기>제목 [비활성] [단축키]`.
    /// 구분선(빈 제목)은 `---`. 깊이·개수 상한으로 무한 순회를 막는다.
    static func lines<Nav: MenuNavigator>(
        of nav: Nav, maxDepth: Int = 8, maxNodes: Int = 3000
    ) -> [String] {
        var out: [String] = []
        var count = 0

        func walk(_ nodes: [Nav.Node], depth: Int) {
            for node in nodes {
                guard count < maxNodes else { return }
                count += 1
                let indent = String(repeating: "  ", count: depth)
                let title = (try? nav.title(of: node)) ?? "?"
                if title.isEmpty {
                    out.append(indent + "---")
                    continue
                }
                var line = indent + title
                if (try? nav.isEnabled(node)) == false { line += " [비활성]" }
                if let s = nav.shortcut(of: node) { line += " [\(s)]" }
                out.append(line)
                if depth + 1 < maxDepth, let kids = try? nav.children(of: node), !kids.isEmpty {
                    walk(kids, depth: depth + 1)
                }
            }
        }

        do {
            walk(try nav.rootItems(), depth: 0)
        } catch let e as MenuAccessError {
            out.append("메뉴 막대를 읽지 못함: AX 오류 \(e.code) (속성 \(e.attribute))")
        } catch {
            out.append("메뉴 막대를 읽지 못함: \(error)")
        }
        if count >= maxNodes { out.append("... (항목 \(maxNodes)개에서 중단)") }
        return out
    }
}
#endif
