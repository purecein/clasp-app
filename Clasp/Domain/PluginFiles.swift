//
//  PluginFiles.swift
//  Clasp
//

import Darwin
import Foundation

/// D12의 고정 경로만 관리한다. 홈을 정규화한 뒤 그 아래 구성 요소는 링크를 따라가지 않고 열고,
/// 이후 읽기·교체·삭제는 열린 디렉터리를 기준으로 수행한다.
struct PluginFiles {
    static let name = "ClaspLR.lrplugin"
    private static let modulesComponents = ["Library", "Application Support", "Adobe", "Lightroom", "Modules"]
    private static let baseDirectoryFlags = O_RDONLY | O_DIRECTORY | O_CLOEXEC
    private static let directoryFlags = baseDirectoryFlags | O_NOFOLLOW

    private let home: URL

    init(home: URL) {
        self.home = home
    }

    var modulesURL: URL {
        Self.modulesComponents.reduce(home) { $0.appending(path: $1, directoryHint: .isDirectory) }
    }

    var destination: URL { modulesURL.appending(path: Self.name, directoryHint: .isDirectory) }

    func withModules<T>(create: Bool, ifMissing: T, _ body: (Int32) throws -> T) throws -> T {
        let components = home.pathComponents
        guard home.isFileURL, components.first == "/",
              components.dropFirst().allSatisfy({ $0 != "." && $0 != ".." }) else {
            throw PluginError.unsafePath
        }
        // Foundation can preserve macOS aliases such as /var when resolving a URL.
        guard let resolvedHome = realpath(home.path, nil) else {
            if errno == ENOENT, !create { return ifMissing }
            throw Self.systemError()
        }
        defer { free(resolvedHome) }
        var directory = open(resolvedHome, Self.baseDirectoryFlags | O_NOFOLLOW_ANY)
        guard directory >= 0 else {
            if errno == ENOENT, !create { return ifMissing }
            throw Self.systemError()
        }
        defer { close(directory) }

        for name in Self.modulesComponents {
            var next = openat(directory, name, Self.directoryFlags)
            if next < 0, errno == ENOENT {
                if !create { return ifMissing }
                if mkdirat(directory, name, 0o755) < 0, errno != EEXIST { throw Self.systemError() }
                next = openat(directory, name, Self.directoryFlags)
            }
            guard next >= 0 else { throw Self.systemError() }
            close(directory)
            directory = next
        }
        return try body(directory)
    }

    func openPlugin(in modules: Int32) throws -> Int32? {
        let descriptor = openat(modules, Self.name, Self.directoryFlags)
        if descriptor >= 0 { return descriptor }
        if errno == ENOENT { return nil }
        throw Self.systemError()
    }

    func version(in directory: Int32, source: String) throws -> PluginVersion {
        let descriptor = openat(directory, "Info.lua", O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else {
            if errno == ENOENT { throw PluginError.unreadableVersion(source) }
            throw Self.systemError()
        }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? file.close() }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0 else { throw Self.systemError() }
        guard metadata.st_mode & S_IFMT == S_IFREG else { throw PluginError.unsafePath }
        guard let data = try file.readToEnd(),
              let info = String(data: data, encoding: .utf8),
              let version = PluginVersion(info: info) else {
            throw PluginError.unreadableVersion(source)
        }
        return version
    }

    /// 새 사본을 같은 볼륨에 준비한다. 업데이트의 교환 시점까지 기존 폴더가 유지된다.
    /// 제거도 먼저 전용 임시 폴더로 이동해 설치 위치에서 한 번에 사라지게 한다.
    /// 반환값은 커밋 후 정리 성공 여부다.
    func replace(in modules: Int32, source: URL?, installed: Int32?) throws -> Bool {
        let stagingName = ".ClaspLR-\(UUID().uuidString)"
        guard mkdirat(modules, stagingName, 0o700) == 0 else { throw Self.systemError() }
        let staging = openat(modules, stagingName, Self.directoryFlags)
        guard staging >= 0 else { throw Self.systemError() }
        defer { close(staging) }

        do {
            if let source {
                let bundle = open(source.path, Self.directoryFlags)
                guard bundle >= 0 else { throw Self.systemError() }
                defer { close(bundle) }
                try copyDirectory(bundle, to: staging, name: Self.name)
                if let installed { try verifyEntry(installed, in: modules) }
                let flags = installed == nil ? RENAME_EXCL : RENAME_SWAP
                guard renameatx_np(staging, Self.name, modules, Self.name, UInt32(flags)) == 0 else {
                    throw Self.systemError()
                }
            } else {
                guard let installed else { throw PluginError.staleStatus }
                try verifyEntry(installed, in: modules)
                guard renameatx_np(modules, Self.name, staging, Self.name, UInt32(RENAME_EXCL)) == 0 else {
                    throw Self.systemError()
                }
            }
        } catch {
            if !cleanStage(staging, named: stagingName, in: modules) {
                throw PluginError.cleanupFailedAfterError(error.localizedDescription)
            }
            throw error
        }
        return cleanStage(staging, named: stagingName, in: modules)
    }

    private func verifyEntry(_ installed: Int32, in modules: Int32) throws {
        var opened = stat()
        var current = stat()
        guard fstat(installed, &opened) == 0 else { throw Self.systemError() }
        guard fstatat(modules, Self.name, &current, AT_SYMLINK_NOFOLLOW) == 0 else {
            if errno == ENOENT { throw PluginError.staleStatus }
            throw Self.systemError()
        }
        guard opened.st_dev == current.st_dev, opened.st_ino == current.st_ino else {
            throw PluginError.staleStatus
        }
    }

    private func copyDirectory(_ source: Int32, to parent: Int32, name: String) throws {
        guard mkdirat(parent, name, 0o755) == 0 else { throw Self.systemError() }
        let destination = openat(parent, name, Self.directoryFlags)
        guard destination >= 0 else { throw Self.systemError() }
        defer { close(destination) }
        for child in try entries(in: source) { try copy(child, from: source, to: destination) }
    }

    private func copy(_ name: String, from source: Int32, to parent: Int32) throws {
        let input = openat(source, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard input >= 0 else { throw Self.systemError() }
        defer { close(input) }
        var metadata = stat()
        guard fstat(input, &metadata) == 0 else { throw Self.systemError() }
        switch metadata.st_mode & S_IFMT {
        case S_IFDIR:
            try copyDirectory(input, to: parent, name: name)
        case S_IFREG:
            let output = openat(parent, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
            guard output >= 0 else { throw Self.systemError() }
            defer { close(output) }
            guard fcopyfile(input, output, nil, copyfile_flags_t(COPYFILE_DATA)) == 0 else { throw Self.systemError() }
        default:
            throw PluginError.unsafePath
        }
    }

    private func cleanStage(_ staging: Int32, named name: String, in modules: Int32) -> Bool {
        do {
            var metadata = stat()
            guard fstat(staging, &metadata) == 0 else { return false }
            try remove(Self.name, from: staging, on: metadata.st_dev)
            return unlinkat(modules, name, AT_REMOVEDIR) == 0
        } catch {
            return false
        }
    }

    private func remove(_ name: String, from parent: Int32, on device: dev_t) throws {
        let descriptor = openat(parent, name, Self.directoryFlags)
        if descriptor < 0 {
            if errno == ENOENT { return }
            if errno == ENOTDIR || errno == ELOOP {
                // 링크는 그 자체만 지운다.
                guard unlinkat(parent, name, 0) == 0 else { throw Self.systemError() }
                return
            }
            throw Self.systemError()
        }
        defer { close(descriptor) }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0 else { throw Self.systemError() }
        guard metadata.st_dev == device else { throw PluginError.unsafePath }
        for child in try entries(in: descriptor) { try remove(child, from: descriptor, on: device) }
        guard unlinkat(parent, name, AT_REMOVEDIR) == 0 else { throw Self.systemError() }
    }

    private func entries(in directory: Int32) throws -> [String] {
        // fdopendir가 소유할 별도 디스크립터를 연다.
        let descriptor = openat(directory, ".", Self.directoryFlags)
        guard descriptor >= 0 else { throw Self.systemError() }
        guard let stream = fdopendir(descriptor) else {
            let error = Self.systemError()
            close(descriptor)
            throw error
        }
        defer { closedir(stream) }

        var children: [String] = []
        while true {
            errno = 0
            guard let entry = readdir(stream) else {
                if errno != 0 { throw Self.systemError() }
                break
            }
            let length = Int(entry.pointee.d_namlen)
            let name = withUnsafeBytes(of: &entry.pointee.d_name) {
                String(bytes: $0.prefix(length), encoding: .utf8)
            }
            guard let name else { throw PluginError.unsafePath }
            if name != "." && name != ".." { children.append(name) }
        }
        return children
    }

    static func systemError(_ code: Int32 = errno) -> any Error {
        if code == ELOOP || code == ENOTDIR { return PluginError.unsafePath }
        return NSError(domain: NSPOSIXErrorDomain, code: Int(code))
    }
}
