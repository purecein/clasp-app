//
//  PluginManager.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Foundation
import Observation
import OSLog

struct PluginVersion: Comparable, CustomStringConvertible {
    private let components: [String]

    init?(info: String) {
        let pattern = #/^[ \t]*VERSION[ \t]*=[ \t]*\{[ \t]*major[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*,[ \t]*minor[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*,[ \t]*revision[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*\}[ \t]*,[ \t]*$/#
        let rows = info.split(whereSeparator: \.isNewline).filter {
            $0.prefixMatch(of: #/^[ \t]*VERSION[ \t]*=/#) != nil
        }
        guard rows.count == 1, let match = rows[0].wholeMatch(of: pattern) else { return nil }
        components = [String(match.1), String(match.2), String(match.3)]
    }

    var description: String { components.joined(separator: ".") }

    static func < (lhs: Self, rhs: Self) -> Bool {
        for (left, right) in zip(lhs.components, rhs.components) where left != right {
            return (left.count, left) < (right.count, right)
        }
        return false
    }
}

enum PluginStatus: Equatable {
    case notInstalled, installed, updateAvailable, differentVersion

    init(bundled: PluginVersion, installed: PluginVersion?) {
        guard let installed else {
            self = .notInstalled
            return
        }
        if installed < bundled {
            self = .updateAvailable
        } else {
            self = installed == bundled ? .installed : .differentVersion
        }
    }

    var title: String {
        switch self {
        case .notInstalled: "미설치"
        case .installed: "설치됨"
        case .updateAvailable: "새 버전 있음"
        case .differentVersion: "다른 버전"
        }
    }
}

enum PluginError: LocalizedError {
    case missingBundle, unreadableVersion(String), unsafePath, staleStatus, finderFailed, cleanupFailed
    case cleanupFailedAfterError(String)

    var errorDescription: String? {
        switch self {
        case .missingBundle: "Clasp 번들에서 플러그인을 찾을 수 없습니다."
        case .unreadableVersion(let source): "\(source) Info.lua의 버전을 읽을 수 없습니다."
        case .unsafePath: "설치 경로에 심볼릭 링크 또는 예상하지 않은 파일이 있습니다."
        case .staleStatus: "설치 상태가 바뀌었습니다. 표시된 상태를 확인한 뒤 다시 시도하세요."
        case .finderFailed: "Finder에서 설치 폴더를 열 수 없습니다."
        case .cleanupFailed: "플러그인 변경은 반영됐지만 임시 폴더를 정리하지 못했습니다."
        case .cleanupFailedAfterError(let reason): "\(reason) 임시 폴더를 정리하지 못했습니다."
        }
    }
}

@MainActor
@Observable
final class PluginManager {
    static let lightroomBundleID = "com.adobe.LightroomClassicCC7"
    static let location = "~/Library/Application Support/Adobe/Lightroom/Modules"

    private let files: PluginFiles
    private let bundledURL: URL?
    private var pendingRestart: Set<NSRunningApplication> = []
    private(set) var lightroomIsRunning = false
    private(set) var status: PluginStatus?
    private(set) var bundledVersion: PluginVersion?
    private(set) var installedVersion: PluginVersion?
    private(set) var canRemove = false
    private(set) var statusError: String?
    private(set) var operationError: String?
    var needsRestart: Bool { !pendingRestart.isEmpty }

    enum Operation: String {
        case install = "설치"
        case update = "업데이트"
        case remove = "제거"
        case openFolder = "Finder에서 열기"
    }

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
         bundledURL: URL? = Bundle.main.url(forResource: "ClaspLR", withExtension: "lrplugin")) {
        files = PluginFiles(home: home)
        self.bundledURL = bundledURL
    }

    func refresh() {
        refreshRunningApps()
        status = nil
        statusError = nil
        canRemove = false
        var versionError: Error?
        do {
            bundledVersion = try loadBundledVersion()
        } catch {
            bundledVersion = nil
            versionError = error
            logFailure("번들 버전 확인", path: bundledURL?.path ?? PluginFiles.name, error: error)
        }
        do {
            installedVersion = try files.withModules(create: false, ifMissing: nil) { modules in
                guard let plugin = try files.openPlugin(in: modules) else { return nil }
                defer { close(plugin) }
                canRemove = true
                return try files.version(in: plugin, source: "설치본")
            }
        } catch {
            installedVersion = nil
            statusError = error.localizedDescription
            logFailure("설치 상태 확인", path: files.destination.path, error: error)
        }
        if let versionError {
            statusError = [versionError.localizedDescription, statusError].compactMap { $0 }.joined(separator: " ")
        }
        if statusError == nil, let bundledVersion {
            status = PluginStatus(bundled: bundledVersion, installed: installedVersion)
            Logger.ui.info("플러그인 상태: \(self.files.destination.path, privacy: .public) · \(self.status?.title ?? "", privacy: .public)")
        }
    }

    func refreshRunningApps() {
        let running = runningApps()
        lightroomIsRunning = !running.isEmpty
        pendingRestart.formIntersection(running)
    }

    func perform(_ operation: Operation) {
        operationError = nil
        let path = operation == .openFolder ? files.modulesURL.path : files.destination.path
        do {
            switch operation {
            case .openFolder:
                try files.withModules(create: true, ifMissing: ()) { _ in
                    guard NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path) else {
                        throw PluginError.finderFailed
                    }
                }
            case .install, .update, .remove:
                let runningBefore = runningApps()
                let cleanedUp = try changePlugin(operation)
                pendingRestart.formUnion(runningBefore)
                pendingRestart.formUnion(runningApps())
                if !cleanedUp { throw PluginError.cleanupFailed }
            }
            Logger.ui.info("플러그인 \(operation.rawValue, privacy: .public) 성공: \(path, privacy: .public)")
        } catch {
            operationError = "\(operation.rawValue) 실패 · \(error.localizedDescription)"
            logFailure(operation.rawValue, path: path, error: error)
        }
        refresh()
    }

    private func changePlugin(_ operation: Operation) throws -> Bool {
        let source: URL?
        let bundled: PluginVersion?
        if operation == .remove {
            source = nil
            bundled = nil
        } else {
            source = bundledURL
            bundled = try loadBundledVersion()
        }
        let result: Bool? = try files.withModules(create: operation == .install, ifMissing: nil) { modules in
            let installed = try files.openPlugin(in: modules)
            defer { if let installed { close(installed) } }
            switch operation {
            case .install:
                guard installed == nil else { throw PluginError.staleStatus }
            case .update:
                guard let installed, let bundled,
                      try files.version(in: installed, source: "설치본") < bundled else {
                    throw PluginError.staleStatus
                }
            case .remove:
                guard installed != nil else { throw PluginError.staleStatus }
            case .openFolder:
                throw PluginError.staleStatus
            }
            return try files.replace(in: modules, source: source, installed: installed)
        }
        guard let result else { throw PluginError.staleStatus }
        return result
    }

    private func loadBundledVersion() throws -> PluginVersion {
        guard let bundledURL else { throw PluginError.missingBundle }
        let descriptor = open(bundledURL.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else { throw PluginError.missingBundle }
        defer { close(descriptor) }
        return try files.version(in: descriptor, source: "Clasp 번들")
    }

    private func runningApps() -> Set<NSRunningApplication> {
        Set(NSRunningApplication.runningApplications(withBundleIdentifier: Self.lightroomBundleID)
            .filter { !$0.isTerminated })
    }

    private func logFailure(_ operation: String, path: String, error: Error) {
        Logger.ui.error("플러그인 \(operation, privacy: .public) 실패: \(path, privacy: .public) · \(error.localizedDescription, privacy: .public)")
    }
}
