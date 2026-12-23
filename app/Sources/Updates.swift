// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Checks GitHub for a newer release. Reads only the public "latest release" page;
// sends nothing about you or your Mac.

import AppKit
import Security

enum Updates {
    static let releasesPage = URL(string: "https://github.com/gourneau/inputparty/releases/latest")!
    private static let api = URL(string: "https://api.github.com/repos/gourneau/inputparty/releases/latest")!

    static var current: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// GitHub answered, but not with a release (too many checks from one network, say).
    struct Refused: Error {}
    struct Release { let version: String; let page: URL; let zip: URL? }

    /// Calls back on the main thread: the newer release, nil if up to date, or an error.
    static func check(_ done: @escaping (Result<Release?, Error>) -> Void) {
        var request = URLRequest(url: api, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("InputParty", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, error in
            let result: Result<Release?, Error>
            if let error {
                result = .failure(error)
            } else if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                result = .failure(Refused())
            } else if let data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = json["tag_name"] as? String {
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                let page = (json["html_url"] as? String).flatMap(URL.init(string:)) ?? releasesPage
                let zip = (json["assets"] as? [[String: Any]])?
                    .first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
                    .flatMap { ($0["browser_download_url"] as? String).flatMap(URL.init(string:)) }
                result = .success(isNewer(version, than: current) ? Release(version: version, page: page, zip: zip) : nil)
            } else {
                result = .failure(URLError(.cannotParseResponse))
            }
            DispatchQueue.main.async { done(result) }
        }.resume()
    }

    /// "1.10.0" is newer than "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}

/// The whole update flow, shown in Settings → General: check, download with
/// progress, then install and relaunch (or show the download in Finder).
final class Updater: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = Updater()

    enum State: Equatable {
        case idle, checking, upToDate, failed(String)
        case available(Updates.Release)
        case downloading(Updates.Release, received: Int64, total: Int64)
        case downloaded(Updates.Release, zip: URL)
        case installing
        static func == (a: State, b: State) -> Bool { String(describing: a) == String(describing: b) }
    }

    @Published private(set) var state = State.idle
    @Published private(set) var lastChecked: Date? = UserDefaults.standard.object(forKey: "lastUpdateCheck")
        .map { Date(timeIntervalSince1970: $0 as? Double ?? 0) }

    var available: Updates.Release? {
        switch state {
        case .available(let r), .downloading(let r, _, _), .downloaded(let r, _): r
        default: nil
        }
    }

    private var session: URLSession?
    private var task: URLSessionDownloadTask?

    // MARK: Check

    /// `userAsked` checks now; otherwise at most once a day, and only if allowed.
    func check(userAsked: Bool) {
        let d = UserDefaults.standard
        if !userAsked {
            guard Prefs.shared.checkUpdates,
                  Date().timeIntervalSince1970 - d.double(forKey: "lastUpdateCheck") > 86_400 else { return }
        }
        switch state {
        case .checking, .downloading, .installing: return
        default: break
        }
        let before = state   // an update already found or downloaded isn't lost by checking again
        state = .checking
        Updates.check { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let newer):
                d.set(Date().timeIntervalSince1970, forKey: "lastUpdateCheck")
                self.lastChecked = Date()
                if case .downloaded(let have, let zip) = before, FileManager.default.fileExists(atPath: zip.path),
                   newer.map({ !Updates.isNewer($0.version, than: have.version) }) ?? true {
                    self.state = before
                } else {
                    self.state = newer.map { .available($0) } ?? .upToDate
                }
            case .failure(let error):
                switch before {
                case .available, .downloaded: self.state = before; return
                default: if !userAsked { self.state = before; return }
                }
                self.state = .failed(error is Updates.Refused ? "GitHub couldn't answer just now. Try again later."
                                     : "Couldn't reach GitHub. Check your connection and try again.")
            }
        }
    }

    // MARK: Download

    func download() {
        guard case .available(let release) = state, let zip = release.zip else { return }
        var request = URLRequest(url: zip, timeoutInterval: 120)
        request.setValue("InputParty", forHTTPHeaderField: "User-Agent")
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
        self.session = session
        state = .downloading(release, received: 0, total: 0)
        task = session.downloadTask(with: request)
        task?.resume()
    }

    func cancel() {
        task?.cancel(); task = nil
        session?.invalidateAndCancel(); session = nil
        if let r = available { state = .available(r) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData _: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard case .downloading(let r, _, _) = state else { return }
        state = .downloading(r, received: totalBytesWritten, total: max(0, totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard case .downloading(let release, _, _) = state else { return }
        guard (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 else {
            state = .failed("The download didn't work. Try again, or get it from the release page.")
            return
        }
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let dest = downloads.appendingPathComponent("InputParty-\(release.version).zip")
        do {
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: location, to: dest)
            state = .downloaded(release, zip: dest)
        } catch {
            state = .failed("Couldn't save the download to your Downloads folder.")
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error, (error as? URLError)?.code != .cancelled {
            state = .failed("The download stopped: \(error.localizedDescription)")
        }
        self.session?.finishTasksAndInvalidate(); self.session = nil; self.task = nil
    }

    // MARK: Install

    /// Can we replace the running app where it is?
    var canInstallInPlace: Bool {
        let app = Bundle.main.bundleURL
        return FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path)
            && FileManager.default.isWritableFile(atPath: app.path)
    }

    /// Unzip, check the new app is really ours (same Developer ID and app ID), move
    /// the old one to the Trash, put the new one in its place, and relaunch.
    func installAndRelaunch() {
        guard case .downloaded(let release, let zip) = state else { return }
        state = .installing
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Updater.install(zip: zip)
            DispatchQueue.main.async {
                switch result {
                case .success(let app): Updater.relaunch(app)
                case .failure(let failure):
                    self.state = .downloaded(release, zip: zip)
                    self.lastError = failure.message
                }
            }
        }
    }

    @Published var lastError: String?

    struct InstallFailure: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    private static func install(zip: URL) -> Result<URL, InstallFailure> {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("InputPartyUpdate-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: work) }
        do {
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            unzip.arguments = ["-x", "-k", zip.path, work.path]
            try unzip.run(); unzip.waitUntilExit()
            guard unzip.terminationStatus == 0,
                  let newApp = try fm.contentsOfDirectory(at: work, includingPropertiesForKeys: nil)
                    .first(where: { $0.pathExtension == "app" }) else {
                return .failure(.init("The download doesn't contain the app."))
            }
            guard isOurs(newApp) else { return .failure(.init("The downloaded app isn't signed by InputParty's developer, so it wasn't installed.")) }
            let version = NSDictionary(contentsOf: newApp.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
            guard let version, Updates.isNewer(version, than: Updates.current) else {
                return .failure(.init("The download is version \(version ?? "unknown"), which isn't newer than this one, so it wasn't installed."))
            }
            let current = Bundle.main.bundleURL, folder = current.deletingLastPathComponent()
            let target = folder.appendingPathComponent(newApp.lastPathComponent)
            // Bring it next to the old one first: a full disk or a permission problem shows up
            // here, before anything is touched. The swap itself is then only renames.
            let staged = folder.appendingPathComponent(".InputPartyUpdate-\(UUID().uuidString).app")
            defer { try? fm.removeItem(at: staged) }   // (gone already if all went well)
            try fm.moveItem(at: newApp, to: staged)
            var trashed: [(from: URL, to: URL)] = []
            do {
                for old in target == current ? [current] : [current, target] where fm.fileExists(atPath: old.path) {
                    var to: NSURL?
                    try fm.trashItem(at: old, resultingItemURL: &to)
                    if let to { trashed.append((old, to as URL)) }
                }
                try fm.moveItem(at: staged, to: target)
            } catch {
                for t in trashed.reversed() { try? fm.moveItem(at: t.to, to: t.from) }   // put the old one back
                throw error
            }
            return .success(target)
        } catch {
            return .failure(.init("Couldn't install it here: \(error.localizedDescription). Use Show in Finder instead."))
        }
    }

    /// Signed with InputParty's Developer ID and app ID, and intact.
    static func isOurs(_ app: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        let team = (Bundle.main.infoDictionary?["TeamIdentifierHint"] as? String) ?? currentTeam ?? ""
        let text = "anchor apple generic and identifier \"com.gourneau.InputParty\" and certificate leaf[subject.OU] = \"\(team)\""
        var requirement: SecRequirement?
        guard !team.isEmpty, SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate), requirement) == errSecSuccess
    }

    /// This app's own signing team, so updates must come from the same developer.
    /// (Read at launch, as the app can be moved while it runs.)
    static let currentTeam: String? = {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(Bundle.main.bundleURL as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return nil }
        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }()

    /// Quit, and open `app` once we're really gone. (Opening it any sooner only brings
    /// the copy that's quitting to the front, and letting go of the dongle takes a moment.)
    /// If `app` can't be opened where it was (macOS's temporary copy can be gone by then),
    /// any copy of it macOS knows about will do. False if it couldn't even begin.
    @discardableResult
    static func relaunch(_ app: URL) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", """
            n=0; while /bin/kill -0 "$1" 2>/dev/null && [ $n -lt 150 ]; do sleep 0.1; n=$((n+1)); done
            sleep 0.3; /usr/bin/open "$0" || { sleep 1; /usr/bin/open "$0"; } || /usr/bin/open -b "$2"
            """, app.path, String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleIdentifier ?? "com.gourneau.InputParty"]
        do { try p.run() } catch { return false }   // don't quit with nothing to bring us back
        NSApp.terminate(nil)
        return true
    }
}
