import SwiftUI

struct ClipboardHistoryView: View {
    @ObservedObject var module: ClipboardModule
    @ObservedObject var session: ClipboardSession
    let paste: (ClipboardEntry, Bool) -> Void
    @FocusState private var searching: Bool

    var body: some View {
        let entries = module.results(for: session.query)
        let selected = session.selection.selected(in: entries)
        VStack(spacing: 14) {
            searchBar
            if entries.isEmpty {
                emptyState
                Spacer(minLength: 0)
            } else {
                cardStack(entries, selectedID: selected?.id)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.clear)
        .preferredColorScheme(.dark)
        .onAppear {
            searching = false
            session.searchFocused = false
            if session.selection.id == nil {
                session.selection.id = entries.first?.id
            }
        }
        .onChange(of: session.searchFocusToken) { _, _ in
            searching = session.searchFocused
        }
        .onChange(of: searching) { _, focused in
            session.searchFocused = focused
        }
        .onChange(of: selected?.id) { _, id in
            if session.selection.id == nil {
                session.selection.id = id
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
            searchField
            if !session.query.isEmpty {
                Button {
                    session.query = ""
                    searching = true
                    session.focusSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 44)
        .background {
            ClipboardGlassBackground(shape: Capsule(), selected: false)
        }
        .overlay {
            Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
        .contentShape(Capsule())
        .onTapGesture {
            searching = true
            session.focusSearch()
        }
    }

    @ViewBuilder private var searchField: some View {
        if searching || session.searchFocused {
            TextField("Search clips, files or apps", text: $session.query)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .focused($searching)
        } else {
            Text(session.query.isEmpty ? "Press S to search" : session.query)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(session.query.isEmpty ? .white.opacity(0.42) : .white)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cardStack(_ entries: [ClipboardEntry], selectedID: UUID?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(entries) { entry in
                        ClipboardHistoryCard(
                            entry: entry,
                            selected: entry.id == selectedID,
                            onSelect: { session.selection.id = entry.id },
                            onPaste: { paste(entry, false) },
                            onTogglePin: { module.togglePin(id: entry.id) }
                        )
                        .id(entry.id)
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollClipDisabled()
            .onChange(of: selectedID) { _, id in
                guard let id else { return }
                proxy.scrollTo(id, anchor: .center)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: session.query.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
            Text(session.query.isEmpty ? "No clips yet" : "No matches")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
            Text(session.query.isEmpty ? "Copy text, images or files to get started." : "Try another search.")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 20)
        .background {
            ClipboardGlassBackground(
                shape: RoundedRectangle(cornerRadius: 18, style: .continuous),
                selected: false
            )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
    }
}
