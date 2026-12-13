import Foundation

/// In-memory cache of folder listings (with computed sizes) for the Folder Analyzer.
/// A folder is read from disk once; afterwards it is only rescanned when something
/// inside it is cleaned (or the user presses Refresh).
@MainActor
final class FolderCache {
    static let shared = FolderCache()

    private struct Listing {
        var entries: [FileEntry]
        /// Direct children changed on disk: re-list, but reuse sizes that are still valid.
        var stale = false
    }

    private var store: [String: Listing] = [:]
    /// Bumped on every invalidation so in-flight size computations started earlier don't write outdated results.
    private(set) var generation = 0

    private static func key(_ url: URL) -> String { url.standardizedFileURL.path }

    /// Returns the folder's entries, from the cache when valid, otherwise read from disk.
    /// Directories whose size is not known yet have `size == -1`.
    func listing(for dir: URL) -> ([FileEntry], String?) {
        let k = Self.key(dir)
        if let c = store[k], !c.stale { return (c.entries, nil) }

        var (list, err) = DirectoryLister.list(dir, hideJunkMeta: false)
        if let old = store[k] {
            var known: [String: Int64] = [:]
            for e in old.entries where e.isDirectory && e.size >= 0 { known[e.url.path] = e.size }
            for i in list.indices where list[i].size < 0 {
                if let s = known[list[i].url.path] { list[i].size = s }
            }
        }
        store[k] = err == nil ? Listing(entries: list) : nil
        return (list, err)
    }

    /// Records a computed size for `url` inside the cached listing of `dir`.
    func setSize(_ size: Int64, of url: URL, in dir: URL, generation gen: Int) {
        let k = Self.key(dir)
        guard gen == generation, let i = store[k]?.entries.firstIndex(where: { $0.url == url }) else { return }
        store[k]?.entries[i].size = size
    }

    /// Drops the cached listing of `dir` so it is fully rescanned.
    func forget(_ dir: URL) {
        store[Self.key(dir)] = nil
    }

    /// Call after a clean. `removed` are the paths that were deleted; `changed` are folders whose
    /// contents changed in other ways (e.g. the Trash). Their cached subtrees are dropped, the containing
    /// folders are marked for re-listing, and the sizes along the path up to "/" are marked for recomputation.
    func invalidate(removed: [URL], changed: [URL] = []) {
        guard !removed.isEmpty || !changed.isEmpty else { return }
        generation += 1

        for u in removed {
            let p = Self.key(u)
            store = store.filter { k, _ in k != p && !k.hasPrefix(p + "/") }
            markPath(from: p, staleParent: true)
        }
        for d in changed {
            let p = Self.key(d)
            store[p]?.stale = true
            markPath(from: p, staleParent: false)
        }
    }

    /// Walks from `path` up to "/", resetting the size of each path component in its parent's listing.
    private func markPath(from path: String, staleParent: Bool) {
        var child = path
        while child != "/" && !child.isEmpty {
            let parent = (child as NSString).deletingLastPathComponent
            if let i = store[parent]?.entries.firstIndex(where: { Self.key($0.url) == child }) {
                store[parent]?.entries[i].size = -1
            }
            if staleParent && child == path { store[parent]?.stale = true }
            child = parent
        }
    }
}
