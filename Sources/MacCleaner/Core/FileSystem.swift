import Foundation

/// Một file/thư mục hiển thị trong danh sách.
struct FileEntry: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let isDirectory: Bool
    let modified: Date?
    /// -1 = đang tính
    var size: Int64
}

enum Fmt {
    static func size(_ bytes: Int64) -> String {
        if bytes < 0 { return "…" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func path(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let p = url.path
        return p.hasPrefix(home) ? "~" + p.dropFirst(home.count) : p
    }
}

enum Paths {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static func inHome(_ rel: String) -> URL { home.appendingPathComponent(rel) }
    static let trash = inHome(".Trash")
}

enum SizeCalculator {
    private static let keys: Set<URLResourceKey> = [
        .isRegularFileKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey,
    ]

    /// Tổng dung lượng thực chiếm trên đĩa của file/thư mục (không theo symlink).
    static func size(of url: URL) -> Int64 {
        guard let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return 0 }
        if v.isSymbolicLink == true { return 0 }
        if v.isDirectory != true { return fileSize(url) }

        guard let en = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total: Int64 = 0
        var counter = 0
        for case let f as URL in en {
            counter += 1
            if counter % 500 == 0, Task.isCancelled { break }
            total += fileSize(f)
        }
        return total
    }

    static func fileSize(_ url: URL) -> Int64 {
        guard let v = try? url.resourceValues(forKeys: keys), v.isRegularFile == true else { return 0 }
        return Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
    }
}

enum DirectoryLister {
    private static let ignored: Set<String> = [".DS_Store", ".localized"]

    /// Liệt kê nhanh các mục con (thư mục có size = -1, cần tính sau).
    static func list(_ dir: URL, hideJunkMeta: Bool = true) -> ([FileEntry], String?) {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: keys, options: [])
            let entries: [FileEntry] = urls.compactMap { u in
                if hideJunkMeta, ignored.contains(u.lastPathComponent) { return nil }
                let v = try? u.resourceValues(forKeys: Set(keys))
                let isDir = v?.isDirectory == true && v?.isSymbolicLink != true
                return FileEntry(
                    url: u, name: u.lastPathComponent, isDirectory: isDir,
                    modified: v?.contentModificationDate,
                    size: isDir ? -1 : SizeCalculator.fileSize(u))
            }
            return (entries, nil)
        } catch {
            let ns = error as NSError
            if ns.code == NSFileReadNoSuchFileError || ns.code == NSFileNoSuchFileError {
                return ([], nil)
            }
            if ns.code == NSFileReadNoPermissionError {
                return ([], "Không có quyền đọc \(Fmt.path(dir)). Hãy cấp quyền Full Disk Access cho app.")
            }
            return ([], error.localizedDescription)
        }
    }

    /// Liệt kê và tính đầy đủ dung lượng các mục con của nhiều thư mục gốc.
    static func listWithSizes(_ roots: [URL]) async -> ([FileEntry], String?) {
        var all: [FileEntry] = []
        var err: String?
        for r in roots {
            let (e, er) = list(r)
            all += e
            if err == nil { err = er }
        }
        let sized = await computeSizes(all)
        return (sized.sorted { $0.size > $1.size }, err)
    }

    static func computeSizes(_ entries: [FileEntry]) async -> [FileEntry] {
        await withTaskGroup(of: FileEntry.self) { group in
            for e in entries {
                group.addTask {
                    var c = e
                    if c.size < 0 { c.size = SizeCalculator.size(of: c.url) }
                    return c
                }
            }
            var out: [FileEntry] = []
            for await e in group { out.append(e) }
            return out
        }
    }
}
