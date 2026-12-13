import SwiftUI

struct JunkView: View {
    @ObservedObject var vm: JunkViewModel

    var body: some View {
        VStack(spacing: 0) {
            if !vm.scanned && !vm.scanning {
                EmptyStateView(
                    icon: "sparkles",
                    title: "Dọn rác hệ thống",
                    message: "Quét bộ nhớ đệm, nhật ký, dữ liệu Xcode, thư mục Tải về và Thùng rác. Bạn sẽ xem từng thư mục và tự chọn mục cần xóa.",
                    buttonTitle: "Bắt đầu quét", action: vm.scan)
            } else {
                HSplitView {
                    categoryList.frame(minWidth: 280, idealWidth: 320, maxWidth: 400)
                    detail.frame(minWidth: 420)
                }
                ActionBar(count: vm.selection.count, size: vm.selectedSize, permanent: $vm.permanent,
                          busy: vm.removing, action: vm.removeSelected)
            }
        }
        .navigationTitle("Dọn rác hệ thống")
        .toolbar {
            ToolbarItem {
                Button { vm.scan() } label: { Label("Quét lại", systemImage: "arrow.clockwise") }
                    .disabled(vm.scanning || vm.removing)
            }
        }
        .reportAlert($vm.report)
    }

    private var categoryList: some View {
        VStack(spacing: 0) {
            List(selection: $vm.currentCategory) {
                ForEach(vm.categories) { cat in
                    let items = vm.items[cat.id] ?? []
                    let sel = vm.selectedCount(in: cat.id)
                    HStack(spacing: 10) {
                        Toggle("", isOn: Binding(
                            get: { !items.isEmpty && sel == items.count },
                            set: { vm.setCategory(cat.id, selected: $0) }))
                            .labelsHidden().toggleStyle(.checkbox).disabled(items.isEmpty)
                        Image(systemName: cat.icon).frame(width: 20).foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cat.title)
                            Text(sel > 0 ? "Đã chọn \(sel)/\(items.count)" : "\(items.count) mục")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if vm.scanningCategory == cat.id {
                            ProgressView().controlSize(.small)
                        } else if vm.items[cat.id] != nil {
                            Text(Fmt.size(vm.total(cat.id))).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(cat.id)
                }
            }
            Divider()
            HStack {
                Text("Tổng cộng").font(.headline)
                Spacer()
                if vm.scanning { ProgressView().controlSize(.small) }
                Text(Fmt.size(vm.grandTotal)).font(.headline).monospacedDigit()
            }
            .padding(12)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let id = vm.currentCategory, let cat = vm.categories.first(where: { $0.id == id }) {
            let items = vm.items[id] ?? []
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cat.title).font(.title3.bold())
                        Text(cat.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Chọn tất cả") { vm.setCategory(id, selected: true) }.disabled(items.isEmpty)
                    Button("Bỏ chọn") { vm.setCategory(id, selected: false) }.disabled(items.isEmpty)
                }
                .padding(12)
                if let err = vm.errors[id] {
                    PermissionBanner(message: err).padding(.horizontal, 12).padding(.bottom, 8)
                }
                Divider()
                if vm.items[id] == nil {
                    ProgressView("Đang quét…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if items.isEmpty {
                    EmptyStateView(icon: "checkmark.circle", title: "Sạch sẽ", message: "Không có gì để dọn ở đây.")
                } else {
                    let maxSize = items.map(\.size).max() ?? 0
                    List(items) { e in
                        EntryRow(entry: e, checked: vm.selection.contains(e.url), maxSize: maxSize,
                                 showPath: cat.roots.count > 1) { vm.toggle(e.url) }
                    }
                }
            }
        } else {
            EmptyStateView(icon: "sidebar.left", title: "Chọn một mục", message: "Chọn một nhóm ở bên trái để xem chi tiết.")
        }
    }
}

struct PermissionBanner: View {
    let message: String
    var body: some View {
        HStack {
            Image(systemName: "lock.fill").foregroundStyle(.orange)
            Text(message).font(.callout)
            Spacer()
            Button("Mở cài đặt quyền") { FullDiskAccess.openSettings() }
        }
        .padding(10)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

enum FullDiskAccess {
    static func openSettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(u)
        }
    }
}
