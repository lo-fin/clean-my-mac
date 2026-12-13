import AppKit
import Foundation

// MARK: - Dọn rác

@MainActor
final class JunkViewModel: ObservableObject {
    let categories = JunkCategory.all()
    @Published var items: [String: [FileEntry]] = [:]
    @Published var errors: [String: String] = [:]
    @Published var selection: Set<URL> = []
    @Published var currentCategory: String? = "caches"
    @Published var scanning = false
    @Published var scanned = false
    @Published var scanningCategory: String?
    @Published var permanent = false
    @Published var removing = false
    @Published var report: RemovalReport?

    func total(_ id: String) -> Int64 { items[id]?.reduce(0) { $0 + max($1.size, 0) } ?? 0 }
    var grandTotal: Int64 { categories.reduce(0) { $0 + total($1.id) } }

    var selectedEntries: [FileEntry] { items.values.flatMap { $0 }.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedEntries.reduce(0) { $0 + max($1.size, 0) } }

    func selectedCount(in id: String) -> Int { items[id]?.filter { selection.contains($0.url) }.count ?? 0 }

    func toggle(_ url: URL) {
        if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
    }

    func setCategory(_ id: String, selected: Bool) {
        let urls = (items[id] ?? []).map(\.url)
        if selected { selection.formUnion(urls) } else { selection.subtract(urls) }
    }

    func scan() {
        guard !scanning else { return }
        scanning = true
        selection = []
        items = [:]
        errors = [:]
        Task {
            for cat in categories {
                scanningCategory = cat.id
                let roots = cat.roots
                let (entries, err) = await Task.detached { await DirectoryLister.listWithSizes(roots) }.value
                items[cat.id] = entries
                errors[cat.id] = err
                if cat.preselect { selection.formUnion(entries.map(\.url)) }
            }
            scanningCategory = nil
            scanning = false
            scanned = true
        }
    }

    func removeSelected() {
        let pairs = selectedEntries.map { ($0.url, max($0.size, 0)) }
        guard !pairs.isEmpty else { return }
        let perm = permanent
        removing = true
        Task {
            let rep = await Task.detached { Remover.remove(pairs, permanently: perm) }.value
            FolderCache.shared.invalidate(removed: pairs.map(\.0), changed: perm ? [] : [Paths.trash])
            let fm = FileManager.default
            for k in items.keys {
                items[k]?.removeAll { selection.contains($0.url) && !fm.fileExists(atPath: $0.url.path) }
            }
            selection = selection.filter { fm.fileExists(atPath: $0.path) }
            removing = false
            report = rep
        }
    }
}

// MARK: - Ứng dụng

enum AppSort: String, CaseIterable, Identifiable {
    case name = "Name", size = "Size"
    var id: String { rawValue }
}

@MainActor
final class AppsViewModel: ObservableObject {
    @Published var apps: [AppInfo] = []
    @Published var loading = false
    @Published var loaded = false
    @Published var search = ""
    @Published var sort: AppSort = .name
    @Published var showSystem = false
    @Published var selectedApp: URL? {
        didSet { if selectedApp != oldValue { loadComponents() } }
    }
    @Published var checkedApps: Set<URL> = []

    @Published var components: [FileEntry] = []
    @Published var componentSelection: Set<URL> = []
    @Published var loadingComponents = false

    @Published var permanent = false
    @Published var removing = false
    @Published var progressText: String?
    @Published var report: RemovalReport?

    private var componentTask: Task<Void, Never>?

    var visibleApps: [AppInfo] {
        var list = apps.filter { showSystem || !$0.isSystem }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(q) || ($0.bundleID ?? "").localizedCaseInsensitiveContains(q)
            }
        }
        if sort == .size { list.sort { $0.size > $1.size } }
        return list
    }

    var current: AppInfo? { apps.first { $0.url == selectedApp } }
    var checkedList: [AppInfo] { apps.filter { checkedApps.contains($0.url) } }
    var checkedSize: Int64 { checkedList.reduce(0) { $0 + max($1.size, 0) } }
    var componentSelectedSize: Int64 {
        components.filter { componentSelection.contains($0.url) }.reduce(0) { $0 + max($1.size, 0) }
    }

    func load() {
        guard !loading else { return }
        loading = true
        Task {
            let list = await Task.detached { AppScanner.listApps() }.value
            apps = list
            loading = false
            loaded = true
            checkedApps = checkedApps.filter { u in list.contains { $0.url == u } }
            await withTaskGroup(of: (URL, Int64).self) { g in
                for a in list { g.addTask { (a.url, SizeCalculator.size(of: a.url)) } }
                for await (u, s) in g {
                    if let i = apps.firstIndex(where: { $0.url == u }) { apps[i].size = s }
                }
            }
        }
    }

    func toggleCheck(_ app: AppInfo) {
        guard app.canUninstall else { return }
        if checkedApps.contains(app.url) { checkedApps.remove(app.url) } else { checkedApps.insert(app.url) }
    }

    func toggleComponent(_ url: URL) {
        if componentSelection.contains(url) { componentSelection.remove(url) } else { componentSelection.insert(url) }
    }

    func loadComponents() {
        componentTask?.cancel()
        components = []
        componentSelection = []
        guard let app = current else { loadingComponents = false; return }
        loadingComponents = true
        componentTask = Task {
            let res = await Task.detached { AppScanner.components(for: app) }.value
            guard !Task.isCancelled else { return }
            components = res
            componentSelection = app.canUninstall ? Set(res.map(\.url)) : []
            loadingComponents = false
        }
    }

    /// Gỡ các thành phần đã chọn của ứng dụng đang xem.
    func removeSelectedComponents() {
        guard let app = current, app.canUninstall else { return }
        let pairs = components.filter { componentSelection.contains($0.url) }.map { ($0.url, max($0.size, 0)) }
        run(apps: [app]) { _ in pairs }
    }

    /// Gỡ hoàn toàn các app đã đánh dấu (kèm file rác còn sót).
    func uninstallChecked() {
        let list = checkedList.filter(\.canUninstall)
        run(apps: list) { app in AppScanner.components(for: app).map { ($0.url, max($0.size, 0)) } }
    }

    private func run(apps targets: [AppInfo], items: @escaping @Sendable (AppInfo) -> [(URL, Int64)]) {
        guard !targets.isEmpty else { return }
        let perm = permanent
        removing = true
        Task {
            var total = RemovalReport(movedToTrash: !perm)
            for app in targets {
                progressText = "Uninstalling \(app.name)…"
                await quit(app)
                let (rep, removed) = await Task.detached {
                    let list = items(app)
                    return (Remover.remove(list, permanently: perm), list.map(\.0))
                }.value
                FolderCache.shared.invalidate(removed: removed, changed: perm ? [] : [Paths.trash])
                total.removedCount += rep.removedCount
                total.freed += rep.freed
                total.failures += rep.failures
            }
            progressText = nil
            removing = false
            report = total
            let fm = FileManager.default
            let gone = Set(targets.map(\.url).filter { !fm.fileExists(atPath: $0.path) })
            apps.removeAll { gone.contains($0.url) }
            checkedApps.subtract(gone)
            if let s = selectedApp, gone.contains(s) { selectedApp = nil } else { loadComponents() }
        }
    }

    private func quit(_ app: AppInfo) async {
        guard let bid = app.bundleID else { return }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bid)
        guard !running.isEmpty else { return }
        running.forEach { $0.terminate() }
        for _ in 0..<30 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            if running.allSatisfy(\.isTerminated) { return }
        }
        running.forEach { $0.forceTerminate() }
    }
}

// MARK: - Phân tích thư mục

enum EntrySort: String, CaseIterable, Identifiable {
    case size = "Size", name = "Name", date = "Modified"
    var id: String { rawValue }
}

@MainActor
final class ExplorerViewModel: ObservableObject {
    @Published private(set) var current: URL = Paths.home
    @Published var entries: [FileEntry] = []
    @Published var selection: Set<URL> = []
    @Published var loading = false
    @Published var error: String?
    @Published var sort: EntrySort = .size
    @Published var showHidden = true
    @Published var permanent = false
    @Published var removing = false
    @Published var report: RemovalReport?

    private var backStack: [URL] = []
    private var task: Task<Void, Never>?
    private var taskGeneration = 0
    private var started = false

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoUp: Bool { current.path != "/" }

    var visible: [FileEntry] {
        var list = showHidden ? entries : entries.filter { !$0.name.hasPrefix(".") }
        switch sort {
        case .size: list.sort { $0.size > $1.size }
        case .name: list.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .date: list.sort { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
        }
        return list
    }

    var totalSize: Int64 { entries.reduce(0) { $0 + max($1.size, 0) } }
    var maxSize: Int64 { entries.map(\.size).max() ?? 0 }
    var selectedSize: Int64 { entries.filter { selection.contains($0.url) }.reduce(0) { $0 + max($1.size, 0) } }

    var breadcrumbs: [URL] {
        var list: [URL] = []
        var u = current.standardizedFileURL
        while true {
            list.insert(u, at: 0)
            if u.path == "/" { break }
            u = u.deletingLastPathComponent()
        }
        return list
    }

    /// Called when the view appears. Shows cached data instantly; only rescans what a clean invalidated.
    func appeared() {
        if !started {
            started = true
            reload()
        } else if !loading || taskGeneration != FolderCache.shared.generation {
            reload()
        }
    }

    func open(_ url: URL, recordHistory: Bool = true) {
        if recordHistory, url != current { backStack.append(current) }
        current = url.standardizedFileURL
        reload()
    }

    func back() {
        guard let u = backStack.popLast() else { return }
        open(u, recordHistory: false)
    }

    func up() { open(current.deletingLastPathComponent()) }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = current
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let u = panel.url { open(u) }
    }

    func toggle(_ url: URL) {
        if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
    }

    /// Shows the current folder, using cached listings/sizes where valid.
    /// `force` discards the cache for this folder and rescans it fully (Refresh button).
    func reload(force: Bool = false) {
        task?.cancel()
        let url = current
        let cache = FolderCache.shared
        if force { cache.forget(url) }
        let (list, err) = cache.listing(for: url)
        entries = list
        error = err
        let present = Set(list.map(\.url))
        selection = selection.filter { present.contains($0) }

        let pending = list.filter { $0.size < 0 }
        loading = !pending.isEmpty
        guard loading else { task = nil; return }
        let gen = cache.generation
        taskGeneration = gen
        task = Task {
            await withTaskGroup(of: (URL, Int64).self) { g in
                for e in pending {
                    g.addTask { (e.url, SizeCalculator.size(of: e.url)) }
                }
                for await (u, s) in g {
                    if Task.isCancelled { break }
                    if let i = entries.firstIndex(where: { $0.url == u }) { entries[i].size = s }
                    cache.setSize(s, of: u, in: url, generation: gen)
                }
            }
            if !Task.isCancelled { loading = false }
        }
    }

    func removeSelected() {
        let pairs = entries.filter { selection.contains($0.url) }.map { ($0.url, max($0.size, 0)) }
        guard !pairs.isEmpty else { return }
        let perm = permanent
        removing = true
        Task {
            let rep = await Task.detached { Remover.remove(pairs, permanently: perm) }.value
            FolderCache.shared.invalidate(removed: pairs.map(\.0), changed: perm ? [] : [Paths.trash])
            removing = false
            report = rep
            reload()
        }
    }
}
