//
//  WordsListView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.

import SwiftUI
import SwiftData

struct WordsListView: View {
    @Binding var section: NotebookSection
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Word.createdAt, order: .reverse) private var words: [Word]
    @Query(sort: \Folder.createdAt) private var folders: [Folder]

    @State private var selectedFolder: Folder? = nil
    @State private var searchText = ""
    @State private var showingAdd = false
    @State private var editing: Word? = nil
    @State private var editMode: EditMode = .inactive
    @State private var selection = Set<Word.ID>()
    @State private var showingDeleteConfirm = false

    private var isSelecting: Bool { editMode.isEditing }

    private var inFolder: [Word] {
        guard let selectedFolder else { return words }
        return words.filter { $0.folder == selectedFolder }
    }

    private var filtered: [Word] {
        guard !searchText.isEmpty else { return inFolder }
        return inFolder.filter {
            $0.korean.localizedStandardContains(searchText) ||
            $0.meaning.localizedStandardContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            styledList
                .confirmationDialog("Delete \(selection.count) words?",
                                    isPresented: $showingDeleteConfirm,
                                    titleVisibility: .visible) {
                    Button("Delete", role: .destructive) { deleteSelected() }
                }
                .sheet(isPresented: $showingAdd) {
                    AddWordView(initialFolder: selectedFolder)
                }
                .sheet(item: $editing) { w in
                    AddWordView(editing: w)
                }
                .onChange(of: folders) {
                    if let current = selectedFolder, !folders.contains(current) {
                        selectedFolder = nil
                    }
                }
        }
    }

    private var styledList: some View {
        wordList
            .environment(\.editMode, $editMode)
            .navigationTitle("Words")
            .navigationBarTitleDisplayMode(.inline)
            .paperBackground()
            .hardTopEdge()
            .listStyle(.plain)
            .contentMargins(.bottom, 88, for: .scrollContent)
            .searchable(text: $searchText, prompt: "Search in Korean or English")
            .overlay { emptyOverlay }
            .overlay(alignment: .bottomTrailing) {
                if !isSelecting { addButton }
            }
            .overlay(alignment: .bottom) {
                if isSelecting { selectionBar }
            }
            .toolbar { toolbarItems }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            if !isSelecting {
                NotebookSectionPicker(section: $section)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if !words.isEmpty {
                Button(isSelecting ? String(localized: "Done") : String(localized: "Select")) {
                    withAnimation {
                        editMode = isSelecting ? .inactive : .active
                        selection.removeAll()
                    }
                }
            }
        }
    }

    private var wordList: some View {
        List(selection: $selection) {
            if searchText.isEmpty && !isSelecting {
                PageTitle(marked: "단어", subtitle: "Your words")
                    .onPaper()
                    .listRowInsets(EdgeInsets(top: 0, leading: 36, bottom: 4, trailing: 20))
            }

            if !words.isEmpty && !isSelecting {
                folderChips
            }

            if searchText.isEmpty && !words.isEmpty && filtered.isEmpty {
                emptyFolderNote
            }

            ForEach(filtered) { w in row(w) }
        }
    }

    private var folderChips: some View {
        FolderChipsBar(
            folders: folders.filter(\.showsInWords),
            selected: selectedFolder,
            count: { f in
                f == nil ? words.count : words.filter { $0.folder == f }.count
            },
            onSelect: { selectedFolder = $0 }
        )
        .onPaper()
        .listRowInsets(EdgeInsets())
    }

    private var emptyFolderNote: some View {
        VStack(spacing: 8) {
            Image(systemName: "folder")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No words in this folder yet")
                .font(.headline)
            Text("Press and hold a word to move it here, or add a new one.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .onPaper()
        .listRowInsets(EdgeInsets(top: 8, leading: 32, bottom: 0, trailing: 32))
    }

    @ViewBuilder
    private var emptyOverlay: some View {
        if words.isEmpty {
            ContentUnavailableView {
                Label("No words yet", systemImage: "rectangle.on.rectangle.angled")
            } description: {
                Text("Finish a lesson to collect its words, or add your own.")
            } actions: {
                Button("Add a word") { showingAdd = true }
                    .buttonStyle(.borderedProminent)
            }
        } else if !searchText.isEmpty && filtered.isEmpty {
            ContentUnavailableView.search(text: searchText)
        }
    }

    private var addButton: some View {
        Button {
            showingAdd = true
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Color.accentColor, in: Circle())
                .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        }
        .accessibilityLabel("Add a word")
        .padding(.trailing, 20)
        .padding(.bottom, 16)
    }

    private var selectionBar: some View {
        HStack {
            Button(selection.count == filtered.count ? String(localized: "Deselect All") : String(localized: "Select All")) {
                if selection.count == filtered.count {
                    selection.removeAll()
                } else {
                    selection = Set(filtered.map(\.id))
                }
            }
            Spacer()
            Menu {
                Button("No folder") { moveSelected(to: nil) }
                ForEach(folders) { f in
                    Button {
                        moveSelected(to: f)
                    } label: {
                        Text(verbatim: "\(f.emoji) \(f.name)")
                    }
                }
            } label: {
                Text("Move").fontWeight(.semibold)
            }
            .disabled(selection.isEmpty || folders.isEmpty)
            Spacer()
            Button(role: .destructive) {
                showingDeleteConfirm = true
            } label: {
                Text("Delete (\(selection.count))")
                    .fontWeight(.semibold)
            }
            .disabled(selection.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.bar, in: .rect(cornerRadius: 20))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func row(_ w: Word) -> some View {
        rowTapTarget(w)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 10, leading: 28, bottom: 10, trailing: 28))
            .listRowBackground(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 16)
            )
            .swipeActions {
                Button(role: .destructive) {
                    modelContext.delete(w)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
            .contextMenu {
                Button {
                    withAnimation {
                        editMode = .active
                        selection = [w.id]
                    }
                } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
                Button {
                    editing = w
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Menu {
                    Button("No folder") { w.folder = nil }
                    ForEach(folders) { f in
                        Button {
                            w.folder = f
                        } label: {
                            Text(verbatim: "\(f.emoji) \(f.name)")
                        }
                    }
                } label: {
                    Label("Move to folder", systemImage: "folder")
                }
                .disabled(folders.isEmpty)
                Button(role: .destructive) {
                    modelContext.delete(w)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
    }

    @ViewBuilder
    private func rowTapTarget(_ w: Word) -> some View {
        if isSelecting {
            rowText(w)
        } else {
            HStack(spacing: 4) {
                Button {
                    editing = w
                } label: {
                    rowText(w)
                }
                .buttonStyle(.plain)

                Button {
                    Speaker.shared.speak(w.korean)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.gochiRed)
                        .frame(width: 44, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Hear it")
            }
        }
    }

    private func rowText(_ w: Word) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: w.korean)
                    .font(.headline)
                    .lineLimit(1)
                Text(verbatim: w.meaning)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if w.source == .mine {
                Text("Mine")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
            }
        }
        .contentShape(Rectangle())
    }

    private func moveSelected(to folder: Folder?) {
        for w in words where selection.contains(w.id) {
            w.folder = folder
        }
        selection.removeAll()
        withAnimation { editMode = .inactive }
    }

    private func deleteSelected() {
        for w in words where selection.contains(w.id) {
            modelContext.delete(w)
        }
        selection.removeAll()
        withAnimation { editMode = .inactive }
    }
}
