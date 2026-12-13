import SwiftUI

struct AppsView: View {
    @ObservedObject var vm: AppsViewModel
    @State private var confirmBatch = false

    var body: some View {
        HSplitView {
            appList.frame(minWidth: 320, idealWidth: 360, maxWidth: 460)
            detail.frame(minWidth: 460)
        }
        .navigationTitle("App Uninstaller")
        .toolbar {
            ToolbarItem {
                Button { vm.load() } label: { Label("Reload", systemImage: "arrow.clockwise") }
                    .disabled(vm.loading || vm.removing)
            }
        }
        .onAppear { if !vm.loaded { vm.load() } }
        .reportAlert($vm.report)
        .alert("Uninstall \(vm.checkedApps.count) app(s)?", isPresented: $confirmBatch) {
            Button("Uninstall", role: .destructive) { vm.uninstallChecked() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The selected apps and their leftover files (caches, preferences, data…) will be "
                 + (vm.permanent ? "PERMANENTLY DELETED." : "moved to the Trash.")
                 + "\n\n" + vm.checkedList.map(\.name).joined(separator: ", "))
        }
    }

    private var appList: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                TextField("Search apps…", text: $vm.search).textFieldStyle(.roundedBorder)
                HStack {
                    Picker("Sort", selection: $vm.sort) {
                        ForEach(AppSort.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 170)
                    Spacer()
                    Toggle("System Apps", isOn: $vm.showSystem).toggleStyle(.checkbox)
                }
            }
            .padding(10)
            Divider()
            if vm.loading {
                ProgressView("Scanning applications…").frame(maxWidth: .infinity, maxHeight: .infinity)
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
                                Text(app.isSystem ? "System App" : (app.version.map { "Version \($0)" } ?? ""))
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
                    Text("\(vm.checkedApps.count) app(s) checked").font(.headline)
                    Text(Fmt.size(vm.checkedSize) + " (excluding leftovers)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(role: .destructive) { confirmBatch = true } label: {
                    Label("Uninstall Checked", systemImage: "trash")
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
                    Label("This is a protected macOS system app and cannot be uninstalled.", systemImage: "lock.shield")
                        .foregroundStyle(.orange).padding(.bottom, 10)
                }
                Divider()
                HStack {
                    Text("Application Components").font(.headline)
                    Spacer()
                    Button("Select All") { vm.componentSelection = Set(vm.components.map(\.url)) }
                    Button("Deselect") { vm.componentSelection = [] }
                }
                .disabled(!app.canUninstall)
                .padding(.horizontal, 12).padding(.vertical, 8)
                if vm.loadingComponents {
                    ProgressView("Scanning related files…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let maxSize = vm.components.map(\.size).max() ?? 0
                    List(vm.components) { e in
                        EntryRow(entry: e, checked: vm.componentSelection.contains(e.url), enabled: app.canUninstall,
                                 maxSize: maxSize, showPath: true) { vm.toggleComponent(e.url) }
                    }
                }
                ActionBar(count: vm.componentSelection.count, size: vm.componentSelectedSize,
                          permanent: $vm.permanent, busy: vm.removing, busyText: vm.progressText,
                          buttonTitle: "Uninstall", action: vm.removeSelectedComponents)
            }
        } else {
            EmptyStateView(icon: "app.badge.checkmark", title: "Select an Application",
                           message: "Select an app on the left to inspect its bundle and leftover files (caches, preferences, data, logs…). Check multiple apps to batch uninstall.")
        }
    }
}
