//
//  PluginManagerTests.swift
//  ClaspTests
//

import Foundation
import Testing
@testable import Clasp

@MainActor
struct PluginManagerTests {
    private func info(_ major: String, _ minor: String, _ revision: String) -> String {
        "    VERSION = { major = \(major), minor = \(minor), revision = \(revision) },"
    }

    @Test func parsesOnlyOneVersionRowInL1Format() throws {
        let valid = info("0", "2", "7")
        let version = try #require(PluginVersion(info: "return {\r\n\(valid)\r\n}"))
        #expect(version.description == "0.2.7")
        #expect(PluginVersion(info: "\tVERSION={major=0,minor=2,revision=7},\t") == version)
        for invalid in [
            "", "\(valid)\n\(valid)", "-- \(valid)", info("00", "2", "7"), info("-1", "2", "7"),
            info("0", "02", "7"), info("0", "2", "7.0"), String(valid.dropLast()),
            "VERSION = { minor = 2, major = 0, revision = 7 },", "\(valid) -- comment"
        ] {
            #expect(PluginVersion(info: invalid) == nil)
        }
    }

    @Test func comparesVersionsNumericallyAndDeterminesAllStatuses() throws {
        let bundled = try #require(PluginVersion(info: info("0", "10", "0")))
        let lower = try #require(PluginVersion(info: info("0", "9", "99")))
        let higher = try #require(PluginVersion(info: info("0", "10", "1")))
        let large = try #require(PluginVersion(info: info("18446744073709551616", "0", "0")))
        #expect(large > higher)
        #expect(PluginStatus(bundled: bundled, installed: nil) == .notInstalled)
        #expect(PluginStatus(bundled: bundled, installed: lower) == .updateAvailable)
        #expect(PluginStatus(bundled: bundled, installed: bundled) == .installed)
        #expect(PluginStatus(bundled: bundled, installed: higher) == .differentVersion)
    }

    @Test func installsThroughLinkedHomeAndRejectsLinksBelowIt() throws {
        try withFixture { root, _, source in
            let fm = FileManager.default
            let home = root.appending(path: "Home")
            let alias = root.appending(path: "LinkedHome")
            try fm.createDirectory(at: home, withIntermediateDirectories: false)
            try fm.createSymbolicLink(at: alias, withDestinationURL: home)

            let manager = PluginManager(home: alias, bundledURL: source)
            manager.perform(.install)
            #expect(manager.operationError == nil)
            #expect(manager.status == .installed)
            let installedInfo = PluginFiles(home: home).destination.appending(path: "Info.lua")
            #expect(try String(contentsOf: installedInfo, encoding: .utf8) == info("0", "2", "7"))

            manager.perform(.remove)
            #expect(manager.operationError == nil)
            #expect(manager.status == .notInstalled)
            let external = root.appending(path: "External")
            try fm.createDirectory(at: external, withIntermediateDirectories: false)
            try fm.moveItem(at: home.appending(path: "Library"), to: root.appending(path: "OriginalLibrary"))
            try fm.createSymbolicLink(at: home.appending(path: "Library"), withDestinationURL: external)

            #expect(throws: PluginError.self) {
                try PluginFiles(home: alias).withModules(create: true, ifMissing: ()) { _ in
                    Issue.record("Opened linked Library")
                }
            }
            #expect(try fm.contentsOfDirectory(atPath: external.path).isEmpty)
        }
    }

    @Test func neverCreatesModulesThroughAnAncestorSymlink() throws {
        try withFixture { root, files, _ in
            let external = root.appending(path: "External")
            try FileManager.default.createDirectory(at: external, withIntermediateDirectories: false)
            let support = files.modulesURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(at: support.appending(path: "Adobe"), withDestinationURL: external)

            #expect(throws: PluginError.self) {
                try files.withModules(create: true, ifMissing: ()) { _ in Issue.record("Opened a linked ancestor") }
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: external.path).isEmpty)
        }
    }

    @Test func rejectsModulesAndPluginSymlinksEvenIfDangling() throws {
        try withFixture { root, files, _ in
            let target = root.appending(path: "missing")
            let fm = FileManager.default
            try fm.createDirectory(at: files.modulesURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.createSymbolicLink(at: files.modulesURL, withDestinationURL: target)
            #expect(throws: PluginError.self) {
                try files.withModules(create: true, ifMissing: ()) { _ in Issue.record("Opened linked Modules") }
            }
            try fm.removeItem(at: files.modulesURL)
            try fm.createDirectory(at: files.modulesURL, withIntermediateDirectories: false)
            try fm.createSymbolicLink(at: files.destination, withDestinationURL: target)
            try files.withModules(create: false, ifMissing: ()) { modules in
                #expect(throws: PluginError.self) { _ = try files.openPlugin(in: modules) }
            }
            #expect(!fm.fileExists(atPath: target.path))
        }
    }

    @Test func installsUpdatesAndRemovesOnlyManagedPlugin() throws {
        try withFixture { root, files, source in
            let manager = PluginManager(home: root, bundledURL: source)
            manager.refresh()
            #expect(manager.status == .notInstalled)
            #expect(!FileManager.default.fileExists(atPath: files.modulesURL.path))

            manager.perform(.install)
            #expect(manager.status == .installed)
            #expect(manager.operationError == nil)
            let sibling = files.modulesURL.appending(path: "Other.lrplugin")
            try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: false)
            let nested = source.appending(path: "Scripts")
            try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: false)
            try Data("return true".utf8).write(to: nested.appending(path: "Example.lua"))
            try Data(info("0", "2", "8").utf8).write(to: source.appending(path: "Info.lua"))

            manager.refresh()
            #expect(manager.status == .updateAvailable)
            manager.perform(.update)
            #expect(manager.status == .installed)
            #expect(manager.installedVersion?.description == "0.2.8")
            #expect(manager.operationError == nil)
            #expect(try String(contentsOf: files.destination.appending(path: "Scripts/Example.lua"), encoding: .utf8) == "return true")

            let external = root.appending(path: "preserve.txt")
            try Data("preserve".utf8).write(to: external)
            try FileManager.default.createSymbolicLink(at: files.destination.appending(path: "external"), withDestinationURL: external)
            manager.perform(.remove)
            #expect(manager.status == .notInstalled)
            #expect(manager.operationError == nil)
            #expect(try String(contentsOf: external, encoding: .utf8) == "preserve")
            #expect(try FileManager.default.contentsOfDirectory(atPath: files.modulesURL.path) == ["Other.lrplugin"])
        }
    }

    @Test func failedStagedCopyKeepsInstalledPluginAndCleansStage() throws {
        try withFixture { root, files, source in
            let manager = PluginManager(home: root, bundledURL: source)
            manager.perform(.install)
            try Data(info("0", "2", "8").utf8).write(to: source.appending(path: "Info.lua"))
            try FileManager.default.createSymbolicLink(at: source.appending(path: "unexpected"), withDestinationURL: root)

            manager.perform(.update)
            #expect(manager.operationError != nil)
            #expect(manager.status == .updateAvailable)
            #expect(manager.installedVersion?.description == "0.2.7")
            #expect(try FileManager.default.contentsOfDirectory(atPath: files.modulesURL.path) == [PluginFiles.name])
        }
    }

    @Test func rejectsLinkedInfoAndAllowsRemovalOfMalformedInstall() throws {
        try withFixture { root, files, source in
            let manager = PluginManager(home: root, bundledURL: source)
            manager.perform(.install)
            let installedInfo = files.destination.appending(path: "Info.lua")
            try FileManager.default.removeItem(at: installedInfo)
            try FileManager.default.createSymbolicLink(at: installedInfo, withDestinationURL: source.appending(path: "Info.lua"))
            manager.refresh()
            #expect(manager.status == nil)
            #expect(manager.statusError != nil)
            #expect(manager.canRemove)

            manager.perform(.remove)
            #expect(manager.status == .notInstalled)
            #expect(manager.operationError == nil)
            #expect(try String(contentsOf: source.appending(path: "Info.lua"), encoding: .utf8) == info("0", "2", "7"))
        }
    }

    private func withFixture(_ body: (URL, PluginFiles, URL) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "ClaspPluginTests-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let source = root.appending(path: "Bundled.lrplugin")
        try fm.createDirectory(at: source, withIntermediateDirectories: false)
        try Data(info("0", "2", "7").utf8).write(to: source.appending(path: "Info.lua"))
        try body(root, PluginFiles(home: root), source)
    }
}
