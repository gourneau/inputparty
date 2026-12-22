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
        if step == 0, !d.bool(forKey: "setupSeen") { d.set(2, forKey: key); return false }   // never had the old one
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
}

struct RenamedCard: View {
    @ObservedObject var live = Live.shared
    @State private var old = Renamed.oldCopy()
    @State private var problem: String?

    var body: some View {
        if live.renamed {
            VStack(alignment: .leading, spacing: 10) {
                Text("Proteus Mac is now InputParty").font(.headline)
                Text("Same app, with a name that fits all the controllers it works with. Your layers, remaps, settings and permissions came along.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                LoginToggle()
                if let old {
                    HStack {
                        Text("The old copy is still in \(old.deletingLastPathComponent().lastPathComponent). You only need this one.")
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Move It to the Trash") {
                            do { try FileManager.default.trashItem(at: old, resultingItemURL: nil); self.old = nil; problem = nil }
                            catch { problem = "Couldn't move it: \(error.localizedDescription)" }
                        }
                        .buttonStyle(.glass)
                    }
                }
                if let problem { Text(problem).font(.callout).foregroundStyle(.orange) }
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
