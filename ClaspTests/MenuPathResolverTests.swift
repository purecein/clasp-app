//
//  MenuPathResolverTests.swift
//  ClaspTests
//

import Testing
@testable import Clasp

/// 추상 메뉴 트리(가짜). 실제 AX는 쓰지 않는다.
private struct FakeItem {
    var title: String
    var enabled = true
    var shortcut: String?
    var children: [FakeItem] = []
}

private struct FakeNav: MenuNavigator {
    var roots: [FakeItem]
    var failOnChildrenOf: String?

    func rootItems() throws -> [FakeItem] { roots }
    func title(of node: FakeItem) throws -> String { node.title }
    func isEnabled(_ node: FakeItem) throws -> Bool { node.enabled }
    func children(of node: FakeItem) throws -> [FakeItem] {
        if node.title == failOnChildrenOf { throw MenuAccessError(code: -25204, attribute: "AXChildren") }
        return node.children
    }
    func shortcut(of node: FakeItem) -> String? { node.shortcut }
}

struct MenuPathResolverTests {
    private let tree = [
        FakeItem(title: "Apple"),
        FakeItem(title: "File", children: [
            FakeItem(title: "New"),
            FakeItem(title: ""),
            FakeItem(title: "Export with Preset", children: [
                FakeItem(title: "JPEG"),
                FakeItem(title: "Print", enabled: false),
            ]),
            FakeItem(title: "Close", enabled: false, shortcut: "⌘W"),
        ]),
    ]

    @Test func findsNestedItem() throws {
        let nav = FakeNav(roots: tree)
        let node = try MenuPathResolver.resolve(path: ["File", "Export with Preset", "JPEG"], in: nav).get()
        #expect(node.title == "JPEG")
    }

    @Test func trimsEveryStepAndResolvesTheFirstMatchingTitle() throws {
        let nav = FakeNav(roots: [
            FakeItem(title: " File\t", children: [
                FakeItem(title: "\nPresets ", children: [
                    FakeItem(title: "\t Save  Copy \n"),
                    FakeItem(title: "Save  Copy"),
                ]),
            ]),
        ])
        let savedPath = ["File", "Presets", "Save  Copy"]
        let typedPath = ["\tFile\n", " Presets\t", "\nSave  Copy "]

        for path in [savedPath, typedPath] {
            let node = try MenuPathResolver.resolve(path: path, in: nav).get()
            #expect(node.title == "\t Save  Copy \n")
        }
        let differentInteriorSpacing = MenuPathResolver.resolve(path: ["File", "Presets", "Save Copy"], in: nav)
        #expect(differentInteriorSpacing.failureValue == .notFound(
            step: 3, title: "Save Copy", available: ["Save  Copy", "Save  Copy"]
        ))
    }

    @Test func blankStepDoesNotMatchSeparators() {
        let nav = FakeNav(roots: [
            FakeItem(title: "File", children: [FakeItem(title: ""), FakeItem(title: " \t\n")]),
        ])
        let result = MenuPathResolver.resolve(path: ["File", "\t "], in: nav)
        #expect(result.failureValue == .notFound(step: 2, title: "", available: []))
    }

    @Test func notFoundReportsStepAndAvailableTitles() {
        let nav = FakeNav(roots: tree)
        let r = MenuPathResolver.resolve(path: ["File", "Export with Preset", "PNG"], in: nav)
        guard case .failure(let e) = r else { Issue.record("성공하면 안 됨"); return }
        #expect(e == .notFound(step: 3, title: "PNG", available: ["JPEG", "Print"]))
        #expect(e.message == "3번째 단계 \"PNG\" 없음. 보이는 항목: [JPEG, Print]")
    }

    @Test func firstStepNotFoundListsMenuBar() {
        let r = MenuPathResolver.resolve(path: ["Edit"], in: FakeNav(roots: tree))
        #expect(r.failureValue == .notFound(step: 1, title: "Edit", available: ["Apple", "File"]))
    }

    @Test func separatorsAreNotListed() {
        let r = MenuPathResolver.resolve(path: ["File", "Nope"], in: FakeNav(roots: tree))
        #expect(r.failureValue == .notFound(step: 2, title: "Nope",
                                            available: ["New", "Export with Preset", "Close"]))
    }

    @Test func disabledLastItem() {
        let r = MenuPathResolver.resolve(path: ["File", "Close"], in: FakeNav(roots: tree))
        #expect(r.failureValue == .disabled(step: 2, title: "Close"))
    }

    @Test func disabledIntermediateItemStopsBeforeDescending() {
        var t = tree
        t[1].enabled = false
        let r = MenuPathResolver.resolve(path: ["File", "New"], in: FakeNav(roots: t))
        #expect(r.failureValue == .disabled(step: 1, title: "File"))
    }

    @Test func accessErrorKeepsStepAndCode() {
        let nav = FakeNav(roots: tree, failOnChildrenOf: "File")
        let r = MenuPathResolver.resolve(path: ["File", "New"], in: nav)
        #expect(r.failureValue == .access(step: 1, title: "File",
                                          error: MenuAccessError(code: -25204, attribute: "AXChildren")))
    }

    @Test func emptyPath() {
        #expect(MenuPathResolver.resolve(path: [], in: FakeNav(roots: tree)).failureValue == .emptyPath)
    }

    #if DEBUG
    @Test func dumpIndentsAndMarksDisabledAndShortcut() {
        let lines = MenuDumper.lines(of: FakeNav(roots: tree))
        #expect(lines == [
            "Apple",
            "File",
            "  New",
            "  ---",
            "  Export with Preset",
            "    JPEG",
            "    Print [비활성]",
            "  Close [비활성] [⌘W]",
        ])
    }

    @Test func dumpDepthLimit() {
        let lines = MenuDumper.lines(of: FakeNav(roots: tree), maxDepth: 2)
        #expect(!lines.contains("    JPEG"))
    }
    #endif
}

private extension Result {
    var failureValue: Failure? {
        if case .failure(let e) = self { return e }
        return nil
    }
}
