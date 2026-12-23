// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Opened straight from Downloads, macOS may run the app from a temporary, read-only copy.
// Permissions, Open at login, updates and restarting all need it to stay in one place, so
// offer to move it to Applications before Setup starts.

import AppKit

enum AppFolder {
    /// Running from macOS's temporary copy. (There's no official way to ask; the path says so.)
    static func isTemporary(_ path: String) -> Bool { path.contains("/AppTranslocation/") }
    static func isSettled(_ path: String) -> Bool {
        !isTemporary(path) && !path.hasPrefix("/Volumes/") && URL(fileURLWithPath: path).deletingLastPathComponent().pathComponents.contains("Applications")
    }
    static var temporary: Bool { isTemporary(Bundle.main.bundlePath) }

    static var shouldOffer: Bool {
        let d = UserDefaults.standard, path = Bundle.main.bundlePath
        guard !isSettled(path) else {
            d.removeObject(forKey: "moveTries"); d.removeObject(forKey: "moveDeclined")
            return false
        }
        // "Not Now" is an answer, except for the temporary copy, which can't keep a permission.
        // And never go round in circles.
        return d.integer(forKey: "moveTries") < 2 && (isTemporary(path) || !d.bool(forKey: "moveDeclined"))
    }

    /// Offer the move. True: it moved, and the copy in Applications is opening.
    static func offerToMove() -> Bool {
        let d = UserDefaults.standard, applications = URL(fileURLWithPath: "/Applications")
        _ = Updater.currentTeam
        let a = NSAlert()
        a.messageText = "Move InputParty to Applications?"
        a.informativeText = "It needs to stay in one place to keep its permission. It opens again from there by itself, and you can delete the copy you downloaded."
        a.addButton(withTitle: "Move to Applications")
        a.addButton(withTitle: "Not Now")
        a.window.preventsApplicationTerminationWhenModal = false   // moved by hand meanwhile: that copy asks this one to quit
        NSApp.activate()
        let yes = a.runModal() == .alertFirstButtonReturn
        // Dragged there in Finder meanwhile: that's the one to open, whatever the answer.
        let there = applications.appendingPathComponent("InputParty.app")
        if !FileManager.default.fileExists(atPath: Bundle.main.bundlePath), Updater.isOurs(there) { return Updater.relaunch(there) }
        guard yes else { d.set(true, forKey: "moveDeclined"); return false }
        d.set(d.integer(forKey: "moveTries") + 1, forKey: "moveTries")
        do {
            let app = try place(Bundle.main.bundleURL, in: applications)
            return Updater.relaunch(app)
        } catch {
            let sorry = NSAlert()
            sorry.messageText = "InputParty couldn't move itself"
            sorry.informativeText = "\((error as? Problem)?.message ?? error.localizedDescription)\n\nQuit it, drag it to Applications in Finder, and open it from there."
            sorry.window.preventsApplicationTerminationWhenModal = false
            sorry.runModal()
            return false
        }
    }

    struct Problem: Error { let message: String }

    /// Put a copy of `app` in `folder` and return where it is. A copy that's already there is
    /// used as it is if it's as new, or goes to the Trash if it's older.
    static func place(_ app: URL, in folder: URL, isOurs: (URL) -> Bool = Updater.isOurs) throws -> URL {
        let fm = FileManager.default
        let target = folder.appendingPathComponent("InputParty.app")
        let exists = fm.fileExists(atPath: target.path)
        if exists {
            guard isOurs(target) else { throw Problem(message: "There's already a different InputParty in Applications.") }
            if let there = version(target), let here = version(app), !Updates.isNewer(here, than: there) {
                unmark(target)   // or macOS may go on running that one from a temporary place
                return target
            }
        }
        // Copied beside its final place and checked there, so a full disk or a permission
        // problem shows up before anything is touched. Without the "downloaded" mark, or
        // macOS would run this one from a temporary copy too: you've already agreed to open it.
        let staged = folder.appendingPathComponent(".InputPartyMove-\(UUID().uuidString).app")
        defer { try? fm.removeItem(at: staged) }   // (gone already if all went well)
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = [app.path, staged.path]
        ditto.standardError = FileHandle.nullDevice
        try ditto.run(); ditto.waitUntilExit()
        guard ditto.terminationStatus == 0 else { throw Problem(message: "It isn't allowed to put things in Applications on this Mac.") }
        unmark(staged)
        guard isOurs(staged) else { throw Problem(message: "The copy didn't pass its signature check.") }
        var trashed: NSURL?
        if exists { try fm.trashItem(at: target, resultingItemURL: &trashed) }
        do { try fm.moveItem(at: staged, to: target) }
        catch {
            if let trashed { try? fm.moveItem(at: trashed as URL, to: target) }   // put the old one back
            throw error
        }
        return target
    }

    /// Takes the "downloaded" mark off the app and everything in it. (ditto's --noqtn doesn't.)
    private static func unmark(_ app: URL) {
        let inside = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for file in [app] + inside { removexattr(file.path, "com.apple.quarantine", XATTR_NOFOLLOW) }
    }

    private static func version(_ app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }
}
