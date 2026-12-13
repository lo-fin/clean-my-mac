import AppKit
import SwiftUI

struct FileIcon: View {
    let url: URL
    var size: CGFloat = 20
    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

struct EntryRow: View {
    let entry: FileEntry
    let checked: Bool
    var enabled = true
    var maxSize: Int64 = 0
    var showPath = false
    var onOpen: (() -> Void)?
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(get: { checked }, set: { _ in toggle() }))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .disabled(!enabled)
            FileIcon(url: entry.url)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).lineLimit(1).truncationMode(.middle)
                if showPath {
                    Text(Fmt.path(entry.url))
                        .font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            if maxSize > 0 {
                SizeBar(fraction: entry.size > 0 ? Double(entry.size) / Double(maxSize) : 0)
                    .frame(width: 90, height: 6)
            }
            Group {
                if entry.size < 0 {
                    ProgressView().controlSize(.mini)
                } else {
                    Text(Fmt.size(entry.size)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .frame(width: 80, alignment: .trailing)
            if let onOpen, entry.isDirectory {
                Button(action: onOpen) { Image(systemName: "chevron.right.circle") }
                    .buttonStyle(.borderless)
                    .help("Open Folder")
            }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([entry.url])
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Reveal in Finder")
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([entry.url]) }
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(entry.url.path, forType: .string)
            }
        }
    }
}

struct SizeBar: View {
    let fraction: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule().fill(color).frame(width: max(2, g.size.width * min(fraction, 1)))
            }
        }
    }
    private var color: Color {
        fraction > 0.5 ? .red : fraction > 0.2 ? .orange : .accentColor
    }
}

/// Thanh hành động phía dưới: tóm tắt lựa chọn + nút xóa có xác nhận.
struct ActionBar: View {
    let count: Int
    let size: Int64
    @Binding var permanent: Bool
    let busy: Bool
    var busyText: String?
    var buttonTitle = "Delete"
    let action: () -> Void

    @State private var confirming = false

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count) item(s) selected").font(.headline)
                Text(Fmt.size(size)).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            if busy {
                ProgressView().controlSize(.small)
                if let busyText { Text(busyText).foregroundStyle(.secondary) }
            }
            Toggle("Delete permanently (bypass Trash)", isOn: $permanent)
                .toggleStyle(.checkbox)
            Button(role: .destructive) {
                confirming = true
            } label: {
                Label(buttonTitle, systemImage: "trash").padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.large)
            .disabled(count == 0 || busy)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
        .alert("\(buttonTitle) \(count) item(s) (\(Fmt.size(size)))?", isPresented: $confirming) {
            Button(buttonTitle, role: .destructive, action: action)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(permanent
                 ? "Selected items will be PERMANENTLY DELETED and cannot be recovered."
                 : "Selected items will be moved to the Trash and can be restored if needed.")
        }
    }
}

extension View {
    func reportAlert(_ report: Binding<RemovalReport?>) -> some View {
        alert("Done", isPresented: Binding(get: { report.wrappedValue != nil },
                                               set: { if !$0 { report.wrappedValue = nil } })) {
            Button("OK") { report.wrappedValue = nil }
        } message: {
            Text(report.wrappedValue?.summary ?? "")
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var buttonTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 56)).foregroundStyle(.tint)
            Text(title).font(.title2.bold())
            Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420)
            if let buttonTitle, let action {
                Button(buttonTitle, action: action).buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
