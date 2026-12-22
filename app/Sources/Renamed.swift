// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// The app was called Proteus Mac up to 1.15. Its app ID stayed the same, so macOS
// permissions, settings and updates carried over. This says so, once, to people who had
// it under the old name, and clears away a copy of the old app if one is still around.

import AppKit
import SwiftUI

enum Renamed {
    private static let key = "renameNotice"   // 0 or missing: not yet, 1: shown, 2: done with

    /// Call at launch. True if this is the first launch under the new name for someone who
    /// had the old one: worth opening a window for.
    static func atLaunch() -> Bool {
        let d = UserDefaults.standard
        let step = d.integer(forKey: key)
        // Things only an earlier run could have saved. (setupSeen is from 1.13; the others are older.)
        let hadIt = d.bool(forKey: "setupSeen") || d.object(forKey: "lastUpdateCheck") != nil
            || d.object(forKey: "stats.total") != nil || oldCopy() != nil
        if step == 0, !hadIt { d.set(2, forKey: key); return false }
        Live.shared.renamed = step < 2
        if step == 0 { d.set(1, forKey: key) }
        return step == 0
    }

    static func done() {
        UserDefaults.standard.set(2, forKey: key)
        Live.shared.renamed = false
    }

    /// The old app, if it's still next to this one or in an Applications folder.
    static func oldCopy() -> URL? {
        let me = Bundle.main.bundleURL.standardizedFileURL
        let folders = [me.deletingLastPathComponent(), URL(fileURLWithPath: "/Applications"),
                       FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        return folders.map { $0.appendingPathComponent("Proteus Mac.app").standardizedFileURL }.first {
            $0 != me && Bundle(url: $0)?.bundleIdentifier == Bundle.main.bundleIdentifier
        }
    }

    /// This copy is where apps belong. If it's still in Downloads, the old one is the only
    /// one installed, so it shouldn't go to the Trash yet.
    static func installed(insteadOf old: URL) -> Bool {
        let here = Bundle.main.bundleURL.standardizedFileURL.deletingLastPathComponent()
        let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").standardizedFileURL
        return here.path == "/Applications" || here.path == home.path || here.path == old.deletingLastPathComponent().path
    }
}

/// A leftover copy under the old name, and a way to clear it up. Opening it would quit this
/// one, and it doesn't know the newer kinds of remap. Shows nothing if there isn't one.
struct OldCopyRow: View {
    @State private var old = Renamed.oldCopy()
    @State private var problem: String?

    var body: some View {
        if let old {
            let ready = Renamed.installed(insteadOf: old)
            HStack {
                Text(ready ? "The old copy, Proteus Mac, is still in \(old.deletingLastPathComponent().lastPathComponent). You only need this one."
                     : "Move InputParty to your Applications folder and open it from there. Then you can remove the old copy, Proteus Mac.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer()
                if ready {
                    Button("Move It to the Trash") {
                        do { try FileManager.default.trashItem(at: old, resultingItemURL: nil); self.old = nil; problem = nil }
                        catch { problem = "Couldn't move it: \(error.localizedDescription)" }
                    }
                    .buttonStyle(.glass)
                } else {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
                        .buttonStyle(.glass)
                }
            }
            .font(.callout)
            if let problem { Text(problem).font(.callout).foregroundStyle(.orange) }
        }
    }
}

struct RenamedCard: View {
    @ObservedObject var live = Live.shared

    var body: some View {
        if live.renamed {
            VStack(alignment: .leading, spacing: 10) {
                Text("Proteus Mac is now InputParty").font(.headline)
                Text("Same app, with a name that fits all the controllers it works with. Your layers, remaps, settings and permissions came along.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if Renamed.oldCopy().map(Renamed.installed) ?? true { LoginToggle() }   // not while it's still in Downloads
                OldCopyRow()
                HStack {
                    Spacer()
                    Button("Got It") { Renamed.done() }.buttonStyle(.glassProminent)
                }
            }
            .font(.callout)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.fill.quinary, in: .rect(cornerRadius: 16))
        }
    }
}
