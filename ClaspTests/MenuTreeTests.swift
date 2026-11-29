//
//  MenuTreeTests.swift
//  ClaspTests
//

import Testing
@testable import Clasp

private struct TItem: Sendable, Equatable {
    var title: String
    var enabled = true
    var shortcut: String?
    var children: [TItem] = []
    var failChildren = false
}

private struct TNav: MenuNavigator {
    var roots: [TItem]
    func rootItems() throws -> [TItem] { roots }
    func title(of node: TItem) throws -> String { node.title }
    func isEnabled(_ node: TItem) throws -> Bool { node.enabled }
    func children(of node: TItem) throws -> [TItem] {
        if node.failChildren { throw MenuAccessError(code: -25204, attribute: "AXChildren") }
        return node.children
    }
    func shortcut(of node: TItem) -> String? { node.shortcut }
}

/// 메뉴 트리 → 경로 규칙. 고른 경로는 MenuPathResolver가 그대로 찾아야 한다(제안 ①).
struct MenuTreeTests {
    private let tree = [
        TItem(title: "Apple"),
        TItem(title: "File", children: [
            TItem(title: "New", shortcut: "⌘N"),
            TItem(title: ""),  // 구분선
            TItem(title: "Export with Preset", children: [
                TItem(title: "JPEG", shortcut: "⌘J"),
                TItem(title: "Print", enabled: false),
                TItem(title: "JPEG"),  // 같은 제목(둘째)
            ]),
            TItem(title: "Close", enabled: false, shortcut: "⌘W"),
            TItem(title: " Padded "),
        ]),
        TItem(title: "Empty"),
    ]

    private func flatten(_ nodes: [MenuTreeNode]) -> [MenuTreeNode] { nodes.flatMap { [$0] + flatten($0.children) } }

    @Test func separatorsAreDropped() {
        let r = MenuTreeBuilder.build(of: TNav(roots: tree))
        let file = r.roots.first { $0.title == "File" }
        #expect(file?.children.map(\.title) == ["New", "Export with Preset", "Close", " Padded "])
    }

    @Test func pathIsTitlesFromMenuBar() {
        let r = MenuTreeBuilder.build(of: TNav(roots: tree))
        let print = flatten(r.roots).first { $0.title == "Print" }
        #expect(print?.path == ["File", "Export with Preset", "Print"])
    }

    @Test func selectabilityRules() {
        let all = flatten(MenuTreeBuilder.build(of: TNav(roots: tree)).roots)
        func node(_ t: String, nth: Int = 0) -> MenuTreeNode { all.filter { $0.title == t }[nth] }
        #expect(!node("File").selectable)  // 메뉴 막대 항목
        #expect(!node("Export with Preset").selectable)  // 하위 메뉴
        #expect(node("New").selectable)
        #expect(node("JPEG", nth: 0).selectable)
        #expect(!node("JPEG", nth: 1).selectable)  // 같은 제목의 둘째는 resolve가 첫째를 고른다
        #expect(node("Close").selectable)  // 비활성은 고를 수 있다
        #expect(!node("Close").enabled)
        #expect(node(" Padded ").selectable)
        #expect(node(" Padded ").path == ["File", "Padded"])
        #expect(!node("Empty").selectable)
        #expect(node("Empty").children.isEmpty)
    }

    /// 고를 수 있는 모든 항목의 경로가 resolve로 바로 그 항목을 찾는다(비활성은 마지막 단계에서 .disabled).
    @Test func everySelectablePathResolvesToItsItem() throws {
        let nav = TNav(roots: tree)
        let all = flatten(MenuTreeBuilder.build(of: nav).roots)
        let selectable = all.filter(\.selectable)
        #expect(selectable.count == 5)  // New, JPEG(첫째), Print, Close, Padded
        for node in selectable {
            let r = MenuPathResolver.resolve(path: node.path, in: nav)
            if node.enabled {
                let resolved = try r.get()
                #expect(resolved.title == node.title, "경로 \(node.path)")
                #expect(resolved.shortcut == node.shortcut, "경로 \(node.path)")
            } else {
                #expect(r == .failure(.disabled(step: node.path.count, title: node.title)), "경로 \(node.path)")
            }
        }
    }

    @Test func trimsPickerPathsAndDisablesLaterDuplicateBranchesAndLeaves() throws {
        let nav = TNav(roots: [
            TItem(title: "\tFile ", children: [
                TItem(title: "\nPresets\t", children: [
                    TItem(title: "\t Save Copy \n"),
                    TItem(title: "Save Copy"),
                    TItem(title: " \t\n"),
                ]),
                TItem(title: "Presets", children: [TItem(title: "Other")]),
            ]),
        ])
        let file = try #require(MenuTreeBuilder.build(of: nav).roots.first)
        #expect(file.children.count == 2)
        let first = try #require(file.children.first)
        #expect(first.children.count == 2)
        let leaf = try #require(first.children.first)
        let duplicate = try #require(first.children.last)
        let laterBranch = try #require(file.children.last)
        let unreachableLeaf = try #require(laterBranch.children.first)

        #expect(leaf.selectable)
        #expect(leaf.path == ["File", "Presets", "Save Copy"])
        #expect(try MenuPathResolver.resolve(path: leaf.path, in: nav).get().title == leaf.title)
        #expect(duplicate.path == leaf.path)
        #expect(!duplicate.selectable)
        #expect(laterBranch.path == first.path)
        #expect(!laterBranch.selectable)
        #expect(!unreachableLeaf.selectable)
        #expect(unreachableLeaf.unselectableReason == duplicate.unselectableReason)
    }

    /// ActionEditor가 경로 제목의 앞뒤 공백을 잘라 저장하므로, 고른 경로는 잘려도 그대로여야 한다.
    @Test func selectedPathSurvivesActionEditorTrimming() {
        let all = flatten(MenuTreeBuilder.build(of: TNav(roots: tree)).roots)
        for node in all where node.selectable {
            var editor = ActionEditor()
            editor.kind = .menu
            editor.menuPath = node.path
            #expect(editor.action == .menu(path: node.path))
        }
    }

    @Test func childReadFailureIsRecordedNotFatal() {
        let t = [TItem(title: "File", children: [TItem(title: "A", failChildren: true), TItem(title: "B")])]
        let r = MenuTreeBuilder.build(of: TNav(roots: t))
        #expect(r.readFailures == 1)
        let a = flatten(r.roots).first { $0.title == "A" }
        #expect(a?.readFailed == true)
        #expect(flatten(r.roots).first { $0.title == "B" }?.selectable == true)
    }

    @Test func nodeLimitTruncates() {
        let kids = (0..<10).map { TItem(title: "i\($0)") }
        let r = MenuTreeBuilder.build(of: TNav(roots: [TItem(title: "M", children: kids)]), maxNodes: 5)
        #expect(r.truncated)
        #expect(flatten(r.roots).count == 5)
    }

    @Test func menuBarFailureGivesError() {
        struct Bad: MenuNavigator {
            func rootItems() throws -> [TItem] { throw MenuAccessError(code: -25212, attribute: "AXMenuBar") }
            func title(of node: TItem) throws -> String { "" }
            func isEnabled(_ node: TItem) throws -> Bool { true }
            func children(of node: TItem) throws -> [TItem] { [] }
            func shortcut(of node: TItem) -> String? { nil }
        }
        let r = MenuTreeBuilder.build(of: Bad())
        #expect(r.roots.isEmpty)
        #expect(r.error == "메뉴 막대를 읽지 못함: AX 오류 -25212 (속성 AXMenuBar)")
    }

    @Test func idsAreUniqueEvenWithSameTitles() {
        let all = flatten(MenuTreeBuilder.build(of: TNav(roots: tree)).roots)
        #expect(Set(all.map(\.id)).count == all.count)
    }

    @Test func pickerAvailabilityAndNote() {
        #expect(MenuPickerPolicy.availability(bundleId: nil, appRunning: false, accessibilityTrusted: true) == .noApp)
        #expect(MenuPickerPolicy.availability(bundleId: "a", appRunning: false, accessibilityTrusted: true) == .appNotRunning)
        #expect(MenuPickerPolicy.availability(bundleId: "a", appRunning: true, accessibilityTrusted: false) == .noAccessibility)
        #expect(MenuPickerPolicy.availability(bundleId: "a", appRunning: true, accessibilityTrusted: true) == .ready)
        #expect(MenuPickerPolicy.readNote(targetWasFrontmost: false).contains("지금 보이는 항목만"))
    }
}
