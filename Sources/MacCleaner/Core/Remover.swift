import Foundation

/// Chặn xóa các đường dẫn quan trọng của hệ thống / người dùng.
enum Safety {
    static let protectedPaths: Set<String> = {
        let h = Paths.home.standardizedFileURL.path
        var s: Set<String> = [
            "/", "/System", "/Library", "/Applications", "/Applications/Utilities", "/Users", "/usr",
            "/bin", "/sbin", "/private", "/etc", "/var", "/tmp", "/opt", "/Volumes", "/cores", "/dev",
            "/usr/local", "/opt/homebrew", h,
        ]
        let homeSubs = [
            "Library", "Documents", "Desktop", "Downloads", "Pictures", "Movies", "Music", "Public",
            "Applications", ".Trash", ".ssh", ".config",
        ]
        let libSubs = [
            "Caches", "Application Support", "Preferences", "Containers", "Group Containers", "Logs",
            "Developer", "Mobile Documents", "Keychains", "Mail", "Messages", "Saved Application State",
            "LaunchAgents", "Cookies", "HTTPStorages", "WebKit", "Application Scripts", "Fonts",
            "Developer/Xcode", "Developer/Xcode/DerivedData", "Developer/Xcode/Archives",
            "Developer/CoreSimulator", "Developer/CoreSimulator/Caches",
        ]
        for x in homeSubs { s.insert(h + "/" + x) }
        for x in libSubs {
            s.insert(h + "/Library/" + x)
            s.insert("/Library/" + x)
        }
        return s
    }()

    private static let blockedPrefixes = [
        "/System/", "/bin/", "/sbin/", "/private/etc/", "/private/var/db/", "/usr/bin/", "/usr/lib/",
        "/usr/libexec/", "/usr/sbin/", "/usr/share/", "/dev/",
        Paths.home.path + "/Library/Keychains/",
    ]

    static func canDelete(_ url: URL) -> Bool {
        let p = url.standardizedFileURL.path
        if protectedPaths.contains(p) { return false }
        if blockedPrefixes.contains(where: { p.hasPrefix($0) }) { return false }
        if url.standardizedFileURL.pathComponents.count < 3 { return false }
        // Không tự xóa chính app này
        if p == Bundle.main.bundleURL.standardizedFileURL.path { return false }
        return true
    }
}

struct RemovalReport: Identifiable {
    struct Failure: Identifiable {
        let id = UUID()
        let path: String
        let reason: String
    }

    let id = UUID()
    var removedCount = 0
    var freed: Int64 = 0
    var failures: [Failure] = []
    var movedToTrash = true

    var summary: String {
        var s = "Removed \(removedCount) item(s), freed \(Fmt.size(freed))."
        if movedToTrash { s += "\nItems were moved to the Trash." }
        if !failures.isEmpty {
            s += "\n\nFailed to remove \(failures.count) item(s):"
            for f in failures.prefix(6) { s += "\n• \(f.path) — \(f.reason)" }
            if failures.count > 6 { s += "\n• …" }
        }
        return s
    }
}

enum Remover {
    /// Xóa danh sách mục. Mặc định chuyển vào Thùng rác; mục cần quyền admin sẽ hỏi mật khẩu.
    static func remove(_ items: [(URL, Int64)], permanently: Bool) -> RemovalReport {
        let fm = FileManager.default
        var report = RemovalReport(movedToTrash: !permanently)
        var needAdmin: [(URL, Int64)] = []
        let trashPath = Paths.trash.path + "/"

        for (url, size) in items {
            guard Safety.canDelete(url) else {
                report.failures.append(.init(path: Fmt.path(url), reason: "Protected path"))
                continue
            }
            guard fm.fileExists(atPath: url.path) || isBrokenSymlink(url) else { continue }
            do {
                // Mục đã nằm trong Thùng rác thì xóa hẳn.
                if permanently || url.path.hasPrefix(trashPath) {
                    try fm.removeItem(at: url)
                } else {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                }
                report.removedCount += 1
                report.freed += size
            } catch {
                if isPermissionError(error) {
                    needAdmin.append((url, size))
                } else {
                    report.failures.append(.init(path: Fmt.path(url), reason: error.localizedDescription))
                }
            }
        }

        if !needAdmin.isEmpty {
            let ok = adminRemove(needAdmin.map(\.0), permanently: permanently)
            for (url, size) in needAdmin {
                if ok && !fm.fileExists(atPath: url.path) {
                    report.removedCount += 1
                    report.freed += size
                } else {
                    report.failures.append(.init(path: Fmt.path(url), reason: "Permission denied (administrator privileges required)"))
                }
            }
        }
        return report
    }

    private static func isBrokenSymlink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain,
           [NSFileWriteNoPermissionError, NSFileReadNoPermissionError].contains(ns.code) { return true }
        if let u = ns.userInfo[NSUnderlyingErrorKey] as? NSError, u.domain == NSPOSIXErrorDomain,
           u.code == Int(EPERM) || u.code == Int(EACCES) { return true }
        return false
    }

    private static func appleScriptString(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// Dùng AppleScript để hệ thống hỏi mật khẩu quản trị.
    private static func adminRemove(_ urls: [URL], permanently: Bool) -> Bool {
        let script: String
        if permanently {
            let args = urls.map { "quoted form of " + appleScriptString($0.path) }.joined(separator: " & \" \" & ")
            script = "do shell script \"/bin/rm -rf \" & \(args) with administrator privileges"
        } else {
            let list = urls.map { "(POSIX file \(appleScriptString($0.path)) as alias)" }.joined(separator: ", ")
            script = "set theItems to {\(list)}\ntell application \"Finder\" to delete theItems"
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", script]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus == 0
        } catch {
            return false
        }
    }
}
