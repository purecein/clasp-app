//
//  MenuTree.swift
//  Clasp
//

import Foundation

/// 앱 메뉴에서 고르기(제안 ①)용 메뉴 트리 노드. 순수 값(AX와 무관).
/// `path`는 메뉴 막대부터 이 항목까지 앞뒤 공백을 뺀 제목 배열이다.
nonisolated struct MenuTreeNode: Sendable, Equatable, Identifiable {
    /// 형제 사이 위치로 만든 식별자(제목이 같은 항목이 있어도 겹치지 않는다). 예: "1.3.2"
    var id: String
    var title: String
    var path: [String]
    var enabled: Bool
    var shortcut: String?
    var children: [MenuTreeNode]
    /// 하위 메뉴를 읽다가 AX 오류가 난 항목(하위 항목이 빠졌을 수 있다)
    var readFailed = false
    /// 동작으로 고를 수 있는가(아니면 이유는 `unselectableReason`)
    var selectable: Bool
    var unselectableReason: String?

    /// List(children:)용. 하위 항목이 없으면 nil.
    var optionalChildren: [MenuTreeNode]? { children.isEmpty ? nil : children }
}

nonisolated struct MenuTreeResult: Sendable, Equatable {
    var roots: [MenuTreeNode] = []
    /// 막대 자체를 읽지 못했을 때의 이유(roots는 비어 있음)
    var error: String?
    /// 개수 상한에서 읽기를 멈췄는가
    var truncated = false
    /// 하위 항목을 읽지 못한 항목 수
    var readFailures = 0

    /// 고를 수 있는 항목 수
    var selectableCount: Int {
        func count(_ nodes: [MenuTreeNode]) -> Int { nodes.reduce(0) { $0 + ($1.selectable ? 1 : 0) + count($1.children) } }
        return count(roots)
    }
}

/// 메뉴 트리 읽기(순수). 경로 규칙은 `MenuPathResolver`와 같다:
/// - 제목은 앞뒤 공백을 빼서 비교한다. 공백을 빼면 빈 제목인 항목은 목록에서 뺀다.
/// - 같은 단계에 공백을 뺀 제목이 둘 이상이면 두 번째부터 그 항목과 하위 항목을 고를 수 없다.
/// - 메뉴 막대 항목(1단계)과 하위 메뉴가 있는 항목은 누르는 대상이 아니라 고를 수 없다.
/// - 비활성 항목은 고를 수 있다(선택 상태 등에 따라 실행할 때는 활성일 수 있다). 지금 비활성임을 표시만 한다.
nonisolated enum MenuTreeBuilder {
    static func build<Nav: MenuNavigator>(of nav: Nav, maxDepth: Int = 8, maxNodes: Int = 3000) -> MenuTreeResult {
        var result = MenuTreeResult()
        var count = 0

        func walk(
            _ nodes: [Nav.Node], parentPath: [String], idPrefix: String, ancestorIsDuplicate: Bool
        ) -> [MenuTreeNode] {
            var out: [MenuTreeNode] = []
            var seenTitles: Set<String> = []
            for (index, node) in nodes.enumerated() {
                guard count < maxNodes else { result.truncated = true; break }
                let title = (try? nav.title(of: node)) ?? ""
                let trimmedTitle = MenuTitle.trimmed(title)
                guard !trimmedTitle.isEmpty else { continue }
                count += 1
                let depth = parentPath.count
                let path = parentPath + [trimmedTitle]
                let duplicate = !seenTitles.insert(trimmedTitle).inserted
                let hasDuplicateInPath = ancestorIsDuplicate || duplicate
                let enabled = (try? nav.isEnabled(node)) ?? true
                var children: [MenuTreeNode] = []
                var readFailed = false
                if depth + 1 < maxDepth {
                    do {
                        children = walk(
                            try nav.children(of: node), parentPath: path, idPrefix: "\(idPrefix)\(index).",
                            ancestorIsDuplicate: hasDuplicateInPath
                        )
                    } catch {
                        readFailed = true
                        result.readFailures += 1
                    }
                }
                var reason: String?
                if depth == 0 {
                    reason = "메뉴 막대 항목"
                } else if hasDuplicateInPath {
                    reason = "같은 제목이 앞에 있어 경로로 구분할 수 없음"
                } else if !children.isEmpty {
                    reason = "하위 메뉴가 있는 항목"
                }
                out.append(MenuTreeNode(
                    id: "\(idPrefix)\(index)", title: title, path: path, enabled: enabled,
                    shortcut: nav.shortcut(of: node), children: children, readFailed: readFailed,
                    selectable: reason == nil, unselectableReason: reason))
            }
            return out
        }

        do {
            result.roots = walk(try nav.rootItems(), parentPath: [], idPrefix: "", ancestorIsDuplicate: false)
        } catch let e as MenuAccessError {
            result.error = "메뉴 막대를 읽지 못함: AX 오류 \(e.code) (속성 \(e.attribute))"
        } catch {
            result.error = "메뉴 막대를 읽지 못함: \(error)"
        }
        return result
    }
}

/// 앱 메뉴에서 고르기 버튼의 사용 가능 여부와 안내(순수).
nonisolated enum MenuPickerPolicy {
    enum Availability: Sendable, Equatable {
        case ready
        case noApp
        case appNotRunning
        case noAccessibility

        var isReady: Bool { self == .ready }
        var message: String? {
            switch self {
            case .ready: nil
            case .noApp: "대상 앱을 먼저 고르세요"
            case .appNotRunning: "대상 앱이 실행 중일 때만 쓸 수 있습니다"
            case .noAccessibility: "손쉬운 사용 권한이 필요합니다"
            }
        }
    }

    static func availability(bundleId: String?, appRunning: Bool, accessibilityTrusted: Bool) -> Availability {
        guard bundleId != nil else { return .noApp }
        guard appRunning else { return .appNotRunning }
        guard accessibilityTrusted else { return .noAccessibility }
        return .ready
    }

    /// 읽은 시점의 안내. 대상 앱이 앞에 없었으면 앱이 뒤에 있을 때 채우지 않는 메뉴가 빠졌을 수 있다(P1b: Lightroom 파일 메뉴 4개).
    static func readNote(targetWasFrontmost: Bool) -> String {
        targetWasFrontmost
            ? "대상 앱이 앞에 있을 때 읽은 목록입니다."
            : "대상 앱이 앞에 없을 때 읽어서 지금 보이는 항목만 나옵니다(뒤에 있으면 일부 메뉴가 비어 있을 수 있음). 항목이 모자라면 대상 앱을 앞에 두고 읽으세요."
    }

    /// 지연 읽기 기다리는 시간(초). 설정 창에서 대상 앱을 앞으로 옮길 시간이다. 근거 없는 개발 중 값 [미확인].
    static let delayedReadSeconds = 5
}
