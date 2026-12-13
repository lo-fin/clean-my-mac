import SwiftUI

struct AppsView: View {
    @ObservedObject var vm: AppsViewModel
    @State private var confirmBatch = false

    var body: some View {
        HSplitView {
            appList.frame(minWidth: 320, idealWidth: 360, maxWidth: 460)
            detail.frame(minWidth: 460)
        }
        .navigationTitle("Gỡ cài đặt ứng dụng")
        .toolbar {
            ToolbarItem {
                Button { vm.load() } label: { Label("Tải lại", systemImage: "arrow.clockwise") }
                    .disabled(vm.loading || vm.removing)
            }
        }
        .onAppear { if !vm.loaded { vm.load() } }
        .reportAlert($vm.report)
        .alert("Gỡ \(vm.checkedApps.count) ứng dụng?", isPresented: $confirmBatch) {
            Button("Gỡ cài đặt", role: .destructive) { vm.uninstallChecked() }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Ứng dụng và các file còn sót (cache, cài đặt, dữ liệu…) sẽ được "
                 + (vm.permanent ? "XÓA VĨNH VIỄN." : "chuyển vào Thùng rác.")
                 + "\n\n" + vm.checkedList.map(\.name).joined(separator: ", "))
        }
    }

    private var appList: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                TextField("Tìm ứng dụng…", text: $vm.search).textFieldStyle(.roundedBorder)
                HStack {
                    Picker("Sắp xếp", selection: $vm.sort) {
                        ForEach(AppSort.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 170)
                    Spacer()
                    Toggle("App hệ thống", isOn: $vm.showSystem).toggleStyle(.checkbox)
                }
            }
            .padding(10)
            Divider()
            if vm.loading {
                ProgressView("Đang tìm ứng dụng…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $vm.selectedApp) {
                    ForEach(vm.visibleApps) { app in
                        HStack(spacing: 10) {
                            Toggle("", isOn: Binding(get: { vm.checkedApps.contains(app.url) },
                                                     set: { _ in vm.toggleCheck(app) }))
                                .labelsHidden().toggleStyle(.checkbox).disabled(!app.canUninstall)
                            FileIcon(url: app.url, size: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(app.name).lineLimit(1)
                                Text(app.isSystem ? "Ứng dụng hệ thống" : (app.version.map { "Phiên bản \($0)" } ?? ""))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if app.size < 0 {
                                ProgressView().controlSize(.mini)
                            } else {
                                Text(Fmt.size(app.size)).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                        .tag(app.url)
                    }
                }
            }
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Đã đánh dấu \(vm.checkedApps.count) app").font(.headline)
                    Text(Fmt.size(vm.checkedSize) + " (chưa gồm file sót)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(role: .destructive) { confirmBatch = true } label: {
                    Label("Gỡ đã đánh dấu", systemImage: "trash")
                }
                .buttonStyle(.borderedProminent).tint(.red)
                .disabled(vm.checkedApps.isEmpty || vm.removing)
            }
            .padding(12)
            .background(.bar)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let app = vm.current {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    FileIcon(url: app.url, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(.title2.bold())
                        if let bid = app.bundleID { Text(bid).font(.callout).foregroundStyle(.secondary).textSelection(.enabled) }
                        Text(Fmt.path(app.url)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(16)
                if app.isSystem {
                    Label("Đây là ứng dụng hệ thống của macOS, không thể gỡ bỏ.", systemImage: "lock.shield")
                        .foregroundStyle(.orange).padding(.bottom, 10)
                }
                Divider()
                HStack {
                    Text("Thành phần của ứng dụng").font(.headline)
                    Spacer()
                    Button("Chọn tất cả") { vm.componentSelection = Set(vm.components.map(\.url)) }
                    Button("Bỏ chọn") { vm.componentSelection = [] }
                }
                .disabled(!app.canUninstall)
                .padding(.horizontal, 12).padding(.vertical, 8)
                if vm.loadingComponents {
                    ProgressView("Đang tìm file liên quan…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let maxSize = vm.components.map(\.size).max() ?? 0
                    List(vm.components) { e in
                        EntryRow(entry: e, checked: vm.componentSelection.contains(e.url), enabled: app.canUninstall,
                                 maxSize: maxSize, showPath: true) { vm.toggleComponent(e.url) }
                    }
                }
                ActionBar(count: vm.componentSelection.count, size: vm.componentSelectedSize,
                          permanent: $vm.permanent, busy: vm.removing, busyText: vm.progressText,
                          buttonTitle: "Gỡ bỏ", action: vm.removeSelectedComponents)
            }
        } else {
            EmptyStateView(icon: "app.badge.checkmark", title: "Chọn một ứng dụng",
                           message: "Chọn ứng dụng bên trái để xem app và các file liên quan (cache, cài đặt, dữ liệu, log…). Đánh dấu ô vuông để gỡ nhiều app cùng lúc.")
        }
    }
}
