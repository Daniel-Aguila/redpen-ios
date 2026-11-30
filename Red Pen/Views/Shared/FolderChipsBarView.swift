//
//  FolderChipsBarView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/17/26.
//

import SwiftUI
import SwiftData

struct FolderChipsBar: View {
    let folders: [Folder]
    let selected: Folder?
    let count: (Folder?) -> Int
    let onSelect: (Folder?) -> Void
    var showsAdd = true
    var inset: CGFloat = 16

    @Environment(\.modelContext) private var modelContext
    @State private var showingNew = false
    @State private var editing: Folder? = nil

    private let chipBackground = Color(.secondarySystemGroupedBackground)

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip(String(localized: "All"), count: count(nil), isOn: selected == nil) {
                    onSelect(nil)
                }
                ForEach(folders) { folder in
                    chip("\(folder.emoji) \(folder.name)", count: count(folder), isOn: selected == folder) {
                        onSelect(folder)
                    }
                    .contextMenu {
                        Button {
                            editing = folder
                        } label: {
                            Label("Edit folder", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            if selected == folder { onSelect(nil) }
                            modelContext.delete(folder)
                        } label: {
                            Label("Delete folder", systemImage: "trash")
                        }
                    }
                }
                if showsAdd {
                    Button {
                        showingNew = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(chipBackground, in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(Color(.systemGray3),
                                                       style: StrokeStyle(lineWidth: 1, dash: [3]))
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New folder")
                }
            }
            .padding(.horizontal, inset)
            .padding(.vertical, 4)
        }
        .sheet(isPresented: $showingNew) {
            FolderEditorView { onSelect($0) }
        }
        .sheet(item: $editing) { folderToEdit in
            FolderEditorView(folder: folderToEdit)
        }
    }

    private func chip(_ title: String, count: Int, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(verbatim: title)
                if count > 0 {
                    Text(verbatim: "\(count)")
                        .fontWeight(.regular)
                        .foregroundStyle(isOn ? Color.white : Color.secondary)
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isOn ? Color.accentColor : chipBackground, in: Capsule())
            .overlay(
                Capsule().strokeBorder(isOn ? Color.accentColor : Color(.systemGray4), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
