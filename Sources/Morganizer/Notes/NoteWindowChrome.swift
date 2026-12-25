import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Window

struct NoteWindowView: View {
    var body: some View {
        let m = NotesModel.shared
        HStack(spacing: 0) {
            if m.sidebar {
                NoteSidebar().frame(width: 190).transition(.move(edge: .leading).combined(with: .opacity))
                Rectangle().fill(Ink.hairline).frame(width: 1)
            }
            VStack(spacing: 0) {
                toolbar
                NoteEditor()
                bottom
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GlassSurface(radius: 16, tint: 0.72))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark).foregroundStyle(Ink.primary)
    }

    private var toolbar: some View {
        let m = NotesModel.shared, t = NoteWindow.shared.text
        return HStack(spacing: 2) {
            tool("sidebar.left", "Your notes (⌘\\)") { withAnimation(Motion.pick(Motion.smooth)) { m.sidebar.toggle() } }
            Spacer()
            if !m.current.viewOnly {
                tool("bold", "Bold (⌘B)") { t.toggle(.bold) }
                tool("italic", "Italic (⌘I)") { t.toggle(.italic) }
                tool("photo", "Add a picture") { NoteWindow.shared.addPicture() }
            }
            tool("square.and.pencil", "New note (⌘N)") { m.new() }
            Menu {
                Toggle("Show First Line in the Notch", isOn: Binding(get: { Activities.shared.taskPinned }, set: { on in withAnimation(Motion.pick(Motion.smooth)) { Activities.shared.taskPinned = on } }))
                if m.current.notesID != nil { Button("Open in Notes") { m.showInNotes() } }
                Button("Notes Settings…") { AppDelegate.shared?.openSettings(pane: .notes) }
            } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 28) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("More")
            tool("xmark", "Close (esc)") { NoteWindow.shared.hide() }
        }
        .padding(.horizontal, 10).frame(height: 44)
        .background(WindowDragArea())
    }

    private func tool(_ symbol: String, _ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: symbol).font(.system(size: 13, weight: .medium)) }
            .buttonStyle(IconButtonStyle(size: 28)).help(name).accessibilityLabel(name)
    }

    @ViewBuilder private var bottom: some View {
        let m = NotesModel.shared
        VStack(alignment: .leading, spacing: 8) {
            if !m.connected && !m.asked {
                Text("Save your notes to the Notes app? You'll have them on your iPhone too, if Notes uses iCloud.").fixedSize(horizontal: false, vertical: true)
                HStack { Button("Connect Notes") { m.connect() }.buttonStyle(ChipButtonStyle(prominent: true)).fixedSize(); Button("Not Now") { m.asked = true }.buttonStyle(ChipButtonStyle()) }
            } else if m.state == .refused {
                Text("Morganizer isn't allowed to use Notes yet. This note is safe on this Mac.").fixedSize(horizontal: false, vertical: true)
                HStack { Button("Open System Settings") { m.openPermission() }.buttonStyle(ChipButtonStyle(prominent: true)); Button("Try Again") { m.retry() }.buttonStyle(ChipButtonStyle()) }
            } else if m.state == .changed {
                Text("This note was also changed in Notes.").fixedSize(horizontal: false, vertical: true)
                HStack { Button("Use That One") { Task { await m.useTheirs() } }.buttonStyle(ChipButtonStyle(prominent: true)); Button("Save Mine as a New Note") { m.keepMine() }.buttonStyle(ChipButtonStyle()) }
            } else if m.current.viewOnly {
                HStack {
                    Text("Edit this one in Notes, so nothing in it is lost.").fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Open in Notes") { m.showInNotes() }.buttonStyle(ChipButtonStyle(prominent: true))
                }
            } else {
                HStack(spacing: 5) {
                    if m.state == .failed { Text("Couldn't reach Notes. Safe on this Mac."); Button("Try Again") { m.retry() }.buttonStyle(ChipButtonStyle()) }
                    else { Text(status) }
                    Spacer()
                }
                .frame(minHeight: 18)
            }
        }
        .font(.system(size: 12)).foregroundStyle(Ink.secondary)
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(WindowDragArea())
    }

    private var status: String {
        let m = NotesModel.shared
        if m.state == .saving { return "Saving to Notes…" }
        if m.current.html.isEmpty { return "Paste or drop a picture anywhere" }
        return m.connected && m.current.notesID != nil && !m.current.dirty ? "Saved in Notes" : "Saved on this Mac"
    }
}

struct NoteSidebar: View {
    var body: some View {
        let m = NotesModel.shared
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Ink.secondary)
                TextField("Search titles", text: Binding(get: { m.search }, set: { m.search = $0 })).textFieldStyle(.plain).font(.system(size: 12.5))
            }
            .padding(.horizontal, 9).frame(height: 28).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.fill))
            .padding(8)
            if Activities.shared.privacy {
                message("Hidden while Privacy is on")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        row(m.current.title, date: m.current.edited, selected: true) {}
                        ForEach(m.local) { d in
                            row(d.title, date: d.edited, selected: false) { m.open(local: d.id) }
                                .contextMenu { Button("Delete", role: .destructive) { m.delete(local: d.id) } }
                        }
                        ForEach(m.found.filter { $0.id != m.current.notesID }) { r in
                            row(r.name.isEmpty ? "New note" : r.name, date: Date(timeIntervalSince1970: r.date), selected: false) { Task { await m.open(r) } }
                        }
                    }
                    .padding(.horizontal, 6)
                }
                if m.loading && m.rows.isEmpty { HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Asking Notes…") }.font(.system(size: 11.5)).foregroundStyle(Ink.secondary).padding(10) }
                else if !m.connected && m.asked { Button("Connect Notes") { m.connect() }.buttonStyle(ChipButtonStyle()).padding(10) }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color.white.opacity(0.03))
    }

    private func message(_ s: String) -> some View { Text(s).font(.system(size: 12)).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).padding().frame(maxHeight: .infinity) }

    private func row(_ title: String, date: Date, selected: Bool, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Text(Calendar.current.isDateInToday(date) ? date.formatted(date: .omitted, time: .shortened) : date.formatted(.dateTime.day().month())).font(.system(size: 11)).foregroundStyle(Ink.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 9).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(selected ? 0.14 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
