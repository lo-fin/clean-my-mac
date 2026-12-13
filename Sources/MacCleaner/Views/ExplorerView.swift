import SwiftUI

struct ExplorerView: View {
    @ObservedObject var vm: ExplorerViewModel

    private let quickPlaces: [(String, String, URL)] = [
        ("Home", "house", Paths.home),
        ("Downloads", "arrow.down.circle", Paths.inHome("Downloads")),
        ("Documents", "doc", Paths.inHome("Documents")),
        ("Desktop", "menubar.dock.rectangle", Paths.inHome("Desktop")),
        ("Library", "building.columns", Paths.inHome("Library")),
        ("Applications", "square.grid.2x2", URL(fileURLWithPath: "/Applications")),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            if let err = vm.error {
                PermissionBanner(message: err).padding(.horizontal, 12).padding(.bottom, 8)
            }
            Divider()
            if vm.visible.isEmpty && vm.error == nil {
                EmptyStateView(icon: "folder", title: "Empty Folder", message: "There are no items in this folder.")
            } else {
                List(vm.visible) { e in
                    EntryRow(entry: e, checked: vm.selection.contains(e.url), enabled: Safety.canDelete(e.url),
                             maxSize: vm.maxSize, onOpen: { vm.open(e.url) }) { vm.toggle(e.url) }
                        .onTapGesture(count: 2) { if e.isDirectory { vm.open(e.url) } }
                }
            }
            ActionBar(count: vm.selection.count, size: vm.selectedSize, permanent: $vm.permanent,
                      busy: vm.removing, action: vm.removeSelected)
        }
        .navigationTitle("Folder Analyzer")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { vm.back() } label: { Image(systemName: "chevron.left") }
                    .disabled(!vm.canGoBack).help("Back")
                Button { vm.up() } label: { Image(systemName: "arrow.up") }
                    .disabled(!vm.canGoUp).help("Parent Folder")
            }
            ToolbarItemGroup {
                Menu {
                    ForEach(quickPlaces, id: \.0) { p in
                        Button { vm.open(p.2) } label: { Label(p.0, systemImage: p.1) }
                    }
                    Divider()
                    Button("Choose Folder…") { vm.chooseFolder() }
                } label: {
                    Label("Go To", systemImage: "folder")
                }
                Button { vm.reload(force: true) } label: { Label("Refresh", systemImage: "arrow.clockwise") }
            }
        }
        .onAppear { vm.appeared() }
        .reportAlert($vm.report)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(vm.breadcrumbs.enumerated()), id: \.offset) { i, u in
                        if i > 0 { Image(systemName: "chevron.compact.right").foregroundStyle(.tertiary) }
                        Button(u.path == "/" ? "Macintosh HD" : u.lastPathComponent) { vm.open(u) }
                            .buttonStyle(.borderless)
                            .fontWeight(i == vm.breadcrumbs.count - 1 ? .semibold : .regular)
                    }
                }
            }
            HStack {
                Text("\(vm.entries.count) items • \(Fmt.size(vm.totalSize))").foregroundStyle(.secondary).monospacedDigit()
                if vm.loading {
                    ProgressView().controlSize(.small)
                    Text("Calculating sizes…").foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Show Hidden Files", isOn: $vm.showHidden).toggleStyle(.checkbox)
                Picker("Sort", selection: $vm.sort) {
                    ForEach(EntrySort.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                Button("Select All") {
                    vm.selection = Set(vm.visible.map(\.url).filter(Safety.canDelete))
                }
                Button("Deselect") { vm.selection = [] }
            }
        }
        .padding(12)
    }
}
