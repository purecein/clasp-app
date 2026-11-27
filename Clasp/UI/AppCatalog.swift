//
//  AppCatalog.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog
import UniformTypeIdentifiers

/// 대상 앱 목록의 항목(설계 8.3). 저장은 bundleId와 name(6.1 app).
nonisolated struct AppEntry: Sendable, Equatable, Identifiable, Hashable {
    var bundleId: String
    var name: String
    var path: String
    var id: String { bundleId }
    var ref: AppRef { AppRef(bundleId: bundleId, name: name) }
}

/// 대상 앱 목록(설계 8.3). 목록을 열 때 이 Mac의 앱으로 만든다.
///  1. 실행 중인 앱: NSWorkspace.runningApplications 중 일반 앱(activationPolicy .regular)
///  2. 설치된 앱 전체: Spotlight(NSMetadataQuery, kMDItemContentTypeTree == com.apple.application-bundle, 로컬 컴퓨터 범위).
///     폴더를 직접 훑지 않고 시스템 색인이 아는 앱을 묻는다. /Applications/<하위 폴더>/, ~/Applications, /System/Applications 포함.
///     근거: LaunchServices에는 "설치된 앱 전체"를 돌려주는 공개 API가 없다(LSCopyAllApplicationURLs 없음, 번들 ID나 콘텐츠 유형을
///     알아야 조회 가능). NSWorkspace.urlsForApplications(toOpen:)은 유형별 조회라 전체를 얻지 못한다. Spotlight가 꺼져 있거나
///     색인에 없는 앱은 목록에 안 나오며 그때는 실행 중 목록과 "다른 앱 선택…"을 쓴다.
///  3. "다른 앱 선택…": NSOpenPanel
/// 색인 결과 중 앱 안에 들어 있는 앱(경로에 ".app/")과 백그라운드 전용 앱(LSBackgroundOnly)은 뺀다. 폴링하지 않고 열 때 한 번만 조회한다.
@MainActor
@Observable
final class AppCatalog {
    private(set) var running: [AppEntry] = []
    private(set) var installed: [AppEntry] = []
    private(set) var loading = false

    @ObservationIgnored private var query: NSMetadataQuery?
    @ObservationIgnored private var finishObserver: (any NSObjectProtocol)?

    /// 목록을 열 때 부른다.
    func refresh() {
        refreshRunning()
        startInstalledQuery()
    }

    func refreshRunning() {
        let own = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        running = NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier, id != own, seen.insert(id).inserted,
                  let url = app.bundleURL else { return nil }
            return AppEntry(bundleId: id, name: app.localizedName ?? url.deletingPathExtension().lastPathComponent, path: url.path)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func startInstalledQuery() {
        guard query == nil else { return }
        let q = NSMetadataQuery()
        q.predicate = NSPredicate(format: "kMDItemContentTypeTree == 'com.apple.application-bundle'")
        q.searchScopes = [NSMetadataQueryLocalComputerScope]
        finishObserver = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: q, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.queryFinished() }
        }
        query = q
        loading = true
        if !q.start() {
            Logger.ui.error("설치 앱 조회(Spotlight)를 시작하지 못함")
            finishQuery()
        }
    }

    private func queryFinished() {
        guard let q = query else { return }
        q.disableUpdates()
        let paths = (q.results as? [NSMetadataItem])?.compactMap { $0.value(forAttribute: kMDItemPath as String) as? String } ?? []
        finishQuery()
        Task {
            let entries = await Task.detached { Self.entries(fromPaths: paths) }.value
            self.installed = entries
            Logger.ui.info("설치 앱 조회: 색인 \(paths.count, privacy: .public)개 중 목록 \(entries.count, privacy: .public)개")
        }
    }

    private func finishQuery() {
        query?.stop()
        query = nil
        if let finishObserver { NotificationCenter.default.removeObserver(finishObserver) }
        finishObserver = nil
        loading = false
    }

    /// 경로 목록 -> 앱 항목(중복 bundleId는 처음 것). Info.plist를 읽으므로 메인 밖에서 부른다.
    nonisolated static func entries(fromPaths paths: [String]) -> [AppEntry] {
        var seen = Set<String>()
        var result: [AppEntry] = []
        for path in paths where !path.contains(".app/") {
            guard let entry = entry(atPath: path), seen.insert(entry.bundleId).inserted else { continue }
            result.append(entry)
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    nonisolated static func entry(atPath path: String) -> AppEntry? {
        let url = URL(fileURLWithPath: path)
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return nil }
        let info = bundle.infoDictionary ?? [:]
        if (info["LSBackgroundOnly"] as? Bool) == true || (info["LSBackgroundOnly"] as? String) == "1" { return nil }
        let name = (bundle.localizedInfoDictionary?["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleDisplayName"] as? String)
            ?? (bundle.localizedInfoDictionary?["CFBundleName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return AppEntry(bundleId: id, name: name, path: path)
    }

    /// "다른 앱 선택…": 파일 선택 창에서 .app 지정. 취소하면 nil, 번들 ID를 못 읽으면 nil과 함께 이유를 돌려준다.
    func chooseOther() -> (entry: AppEntry?, problem: String?) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.message = "대상 앱(.app)을 고르세요"
        guard panel.runModal() == .OK, let url = panel.url else { return (nil, nil) }
        guard let entry = Self.entry(atPath: url.path) else {
            return (nil, "\(url.lastPathComponent): 번들 ID를 읽을 수 없는 앱이거나 백그라운드 전용 앱입니다")
        }
        return (entry, nil)
    }

    /// 설치 여부(칸의 "대상 앱 미설치" 표시용, 7장).
    static func isInstalled(bundleId: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) != nil
    }
}
