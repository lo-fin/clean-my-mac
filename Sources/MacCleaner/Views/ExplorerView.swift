import SwiftUI

struct ExplorerView: View {
    @ObservedObject var vm: ExplorerViewModel

    private let quickPlaces: [(String, String, URL)] = [
        ("Thư mục nhà", "house", Paths.home),
        ("Tải về", "arrow.down.circle", Paths.inHome("Downloads")),
        ("Tài liệu", "doc", Paths.inHome("Documents")),
        ("Desktop", "menubar.dock.rectangle", Paths.inHome("Desktop")),
        ("Thư viện", "building.columns", Paths.inHome("Library")),
        ("Ứng dụng", "square.grid.2x2", URL(fileURLWithPath: "/Applications")),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            if let err = vm.error {
                PermissionBanner(message: err).padding(.horizontal, 12).padding(.bottom, 8)
            }
            Divider()
            if vm.visible.isEmpty && vm.error == nil {
                EmptyStateView(icon: "folder", title: "Thư mục trống", message: "Không có mục nào trong thư mục này.")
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
        .navigationTitle("Phân tích thư mục")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { vm.back() } label: { Image(systemName: "chevron.left") }
                    .disabled(!vm.canGoBack).help("Quay lại")
                Button { vm.up() } label: { Image(systemName: "arrow.up") }
                    .disabled(!vm.canGoUp).help("Lên thư mục cha")
            }
            ToolbarItemGroup {
                Menu {
                    ForEach(quickPlaces, id: \.0) { p in
                        Button { vm.open(p.2) } label: { Label(p.0, systemImage: p.1) }
                    }
                    Divider()
                    Button("Chọn thư mục khác…") { vm.chooseFolder() }
                } label: {
                    Label("Đi tới", systemImage: "folder")
                }
                Button { vm.reload() } label: { Label("Làm mới", systemImage: "arrow.clockwise") }
            }
        }
        .onAppear { vm.startIfNeeded() }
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
                Text("\(vm.entries.count) mục • \(Fmt.size(vm.totalSize))").foregroundStyle(.secondary).monospacedDigit()
                if vm.loading {
                    ProgressView().controlSize(.small)
                    Text("Đang tính dung lượng…").foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Hiện file ẩn", isOn: $vm.showHidden).toggleStyle(.checkbox)
                Picker("Sắp xếp", selection: $vm.sort) {
                    ForEach(EntrySort.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                Button("Chọn tất cả") {
                    vm.selection = Set(vm.visible.map(\.url).filter(Safety.canDelete))
                }
                Button("Bỏ chọn") { vm.selection = [] }
            }
        }
        .padding(12)
    }
}
