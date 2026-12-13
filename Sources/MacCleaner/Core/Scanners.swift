import Foundation

// MARK: - Rác hệ thống

struct JunkCategory: Identifiable, Sendable {
    let id: String
    let title: String
    let icon: String
    let detail: String
    let roots: [URL]
    /// Tự đánh dấu chọn sau khi quét (chỉ với các loại an toàn)
    let preselect: Bool

    static func all() -> [JunkCategory] {
        let u = Paths.inHome
        return [
            .init(id: "caches", title: "Application Caches", icon: "internaldrive",
                  detail: "~/Library/Caches", roots: [u("Library/Caches")], preselect: true),
            .init(id: "logs", title: "System & App Logs", icon: "doc.text",
                  detail: "~/Library/Logs", roots: [u("Library/Logs")], preselect: true),
            .init(id: "derived", title: "Xcode DerivedData", icon: "hammer",
                  detail: "~/Library/Developer/Xcode/DerivedData",
                  roots: [u("Library/Developer/Xcode/DerivedData")], preselect: true),
            .init(id: "simcache", title: "Simulator Caches", icon: "iphone",
                  detail: "~/Library/Developer/CoreSimulator/Caches",
                  roots: [u("Library/Developer/CoreSimulator/Caches")], preselect: true),
            .init(id: "archives", title: "Xcode Archives", icon: "archivebox",
                  detail: "~/Library/Developer/Xcode/Archives",
                  roots: [u("Library/Developer/Xcode/Archives")], preselect: false),
            .init(id: "devicesupport", title: "Xcode Device Support", icon: "cable.connector",
                  detail: "iOS/watchOS/tvOS/visionOS DeviceSupport",
                  roots: ["iOS", "watchOS", "tvOS", "visionOS"].map { u("Library/Developer/Xcode/\($0) DeviceSupport") },
                  preselect: false),
            .init(id: "devtools", title: "Developer Tool Caches", icon: "terminal",
                  detail: "~/.npm, ~/.gradle/caches, ~/.cache, ~/.pub-cache…",
                  roots: [u(".npm"), u(".gradle/caches"), u(".cache"), u(".pub-cache"), u(".cocoapods/repos")],
                  preselect: false),
            .init(id: "savedstate", title: "Saved Application State", icon: "macwindow.on.rectangle",
                  detail: "~/Library/Saved Application State",
                  roots: [u("Library/Saved Application State")], preselect: false),
            .init(id: "downloads", title: "Downloads", icon: "arrow.down.circle",
                  detail: "~/Downloads", roots: [u("Downloads")], preselect: false),
            .init(id: "trash", title: "Trash", icon: "trash",
                  detail: "~/.Trash (permanently deleted)", roots: [Paths.trash], preselect: false),
        ]
    }
}

// MARK: - Ứng dụng

struct AppInfo: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let bundleName: String?
    let bundleID: String?
    let version: String?
    let isSystem: Bool
    var size: Int64 = -1

    var canUninstall: Bool {
        !isSystem && bundleID != Bundle.main.bundleIdentifier
    }
}

enum AppScanner {
    static func listApps() -> [AppInfo] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppInfo] = []

        func visit(_ dir: URL, depth: Int) {
            guard let items = try? fm.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
            else { return }
            for u in items {
                if u.pathExtension.lowercased() == "app" {
                    if seen.insert(u.resolvingSymlinksInPath().path).inserted, let info = makeInfo(u) {
                        result.append(info)
                    }
                } else if depth > 0, (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    visit(u, depth: depth - 1)
                }
            }
        }

        visit(URL(fileURLWithPath: "/Applications"), depth: 1)
        visit(Paths.inHome("Applications"), depth: 1)
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func makeInfo(_ url: URL) -> AppInfo? {
        let info = Bundle(url: url)?.infoDictionary
        let bid = info?["CFBundleIdentifier"] as? String
        let readOnly = (try? url.resolvingSymlinksInPath()
            .resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly) == true
        let isSystem = readOnly || url.resolvingSymlinksInPath().path.hasPrefix("/System/")
            || bid == "com.apple.Safari"
        return AppInfo(
            url: url,
            name: url.deletingPathExtension().lastPathComponent,
            bundleName: info?["CFBundleName"] as? String,
            bundleID: bid,
            version: info?["CFBundleShortVersionString"] as? String,
            isSystem: isSystem)
    }

    private static let userLibDirs = [
        "Application Support", "Caches", "Preferences", "Preferences/ByHost", "Containers",
        "Group Containers", "Saved Application State", "Logs", "HTTPStorages", "WebKit", "Cookies",
        "LaunchAgents", "Application Scripts",
    ]
    private static let systemDirs = [
        "/Library/Application Support", "/Library/Caches", "/Library/Preferences", "/Library/LaunchAgents",
        "/Library/LaunchDaemons", "/Library/PrivilegedHelperTools", "/Library/Logs",
    ]
    private static let strippedExtensions: Set<String> = ["plist", "savedstate", "binarycookies", "log"]

    /// Tìm file rác còn sót lại của ứng dụng. Phần tử đầu tiên là chính gói .app.
    static func components(for app: AppInfo) -> [FileEntry] {
        let fm = FileManager.default
        let bid = app.bundleID?.lowercased()
        let names = Set([app.name, app.bundleName].compactMap { $0?.lowercased() }.filter { $0.count >= 3 })

        func matches(_ fileName: String) -> Bool {
            let full = fileName.lowercased()
            var base = full
            let ext = (full as NSString).pathExtension
            if strippedExtensions.contains(ext) { base = (full as NSString).deletingPathExtension }
            if let bid, bid.count >= 5 {
                if base == bid || base.hasPrefix(bid + ".") || base.hasSuffix("." + bid)
                    || base.contains("." + bid + ".") { return true }
            }
            return names.contains(base)
        }

        let dirs = userLibDirs.map { Paths.inHome("Library/" + $0) } + systemDirs.map { URL(fileURLWithPath: $0) }
        var found: [URL] = []
        for d in dirs {
            guard let items = try? fm.contentsOfDirectory(at: d, includingPropertiesForKeys: nil, options: [])
            else { continue }
            found += items.filter { matches($0.lastPathComponent) }
        }

        // Thư mục theo nhà phát triển, vd: com.google.Chrome → Application Support/Google/Chrome
        if let bid, case let parts = bid.split(separator: "."), parts.count >= 3 {
            let vendor = String(parts[1])
            var productNames = names
            productNames.insert(String(parts[parts.count - 1]))
            let vendorParents = ["Application Support", "Caches", "Logs"].map { Paths.inHome("Library/" + $0) }
                + ["/Library/Application Support"].map { URL(fileURLWithPath: $0) }
            for parent in vendorParents {
                guard let items = try? fm.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil, options: [])
                else { continue }
                for v in items where v.lastPathComponent.lowercased() == vendor {
                    let subs = (try? fm.contentsOfDirectory(at: v, includingPropertiesForKeys: nil, options: [])) ?? []
                    found += subs.filter { productNames.contains($0.lastPathComponent.lowercased()) }
                }
            }
        }
        found = Array(Set(found.map(\.standardizedFileURL))).sorted { $0.path < $1.path }

        var entries = [FileEntry(url: app.url, name: app.url.lastPathComponent, isDirectory: true,
                                 modified: nil, size: app.size >= 0 ? app.size : SizeCalculator.size(of: app.url))]
        for u in found where u.standardizedFileURL != app.url.standardizedFileURL {
            let isDir = (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            entries.append(FileEntry(url: u, name: u.lastPathComponent, isDirectory: isDir,
                                     modified: nil, size: SizeCalculator.size(of: u)))
        }
        return entries
    }
}
