import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct MacCleanerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup("Mac Cleaner") {
            ContentView()
        }
        .windowToolbarStyle(.unified)
    }
}

enum SidebarItem: String, CaseIterable, Identifiable {
    case junk, apps, explorer
    var id: String { rawValue }

    var title: String {
        switch self {
        case .junk: return "Dọn rác hệ thống"
        case .apps: return "Ứng dụng"
        case .explorer: return "Phân tích thư mục"
        }
    }

    var icon: String {
        switch self {
        case .junk: return "sparkles"
        case .apps: return "square.grid.2x2"
        case .explorer: return "folder"
        }
    }
}

struct ContentView: View {
    @State private var item: SidebarItem? = .junk
    @StateObject private var junk = JunkViewModel()
    @StateObject private var apps = AppsViewModel()
    @StateObject private var explorer = ExplorerViewModel()

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $item) { it in
                Label(it.title, systemImage: it.icon).tag(it)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Để quét đầy đủ, hãy cấp quyền Full Disk Access cho app.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Cấp quyền truy cập…") { FullDiskAccess.openSettings() }
                        .controlSize(.small)
                }
                .padding(12)
            }
        } detail: {
            switch item ?? .junk {
            case .junk: JunkView(vm: junk)
            case .apps: AppsView(vm: apps)
            case .explorer: ExplorerView(vm: explorer)
            }
        }
        .frame(minWidth: 1050, minHeight: 650)
    }
}
