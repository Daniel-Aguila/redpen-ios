//
//  AddWordView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import SwiftUI
import SwiftData

struct AddWordView: View {
    var initialFolder: Folder? = nil
    var editing: Word? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var words: [Word]
    @Query(sort: \Folder.createdAt) private var folders: [Folder]

    @State private var korean = ""
    @State private var meaning = ""
    @State private var example = ""
    @State private var folder: Folder? = nil
    @State private var loaded = false
    @FocusState private var koreanFocused: Bool

    private var cleanKorean: String { korean.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanMeaning: String { meaning.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDuplicate: Bool {
        words.contains { $0.korean == cleanKorean && $0.id != editing?.id }
    }
    private var canSave: Bool { !cleanKorean.isEmpty && !cleanMeaning.isEmpty && !isDuplicate }

    var body: some View {
        NavigationStack {
            Form {
                Section("Korean") {
                    TextField("Korean", text: $korean, prompt: Text(verbatim: "떡볶이"))
                        .font(.title3.weight(.semibold))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($koreanFocused)
                    if isDuplicate {
                        Text("This word is already in your list.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Meaning") {
                    TextField("Meaning", text: $meaning)
                }
                Section("Example sentence (optional)") {
                    TextField("Example", text: $example, prompt: Text(verbatim: "떡볶이를 좋아해요."))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                if !folders.isEmpty {
                    Section {
                        Picker("Folder", selection: $folder) {
                            Text("No folder").tag(Folder?.none)
                            ForEach(folders) { f in
                                Text(verbatim: "\(f.emoji) \(f.name)").tag(Folder?.some(f))
                            }
                        }
                    }
                }
            }
            .navigationTitle(editing == nil ? Text("Add a word") : Text("Edit word"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? String(localized: "Add") : String(localized: "Save")) { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.medium, .large])
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let editing {
            korean = editing.korean
            meaning = editing.meaning
            example = editing.example
            folder = editing.folder
        } else {
            folder = initialFolder
            koreanFocused = true
        }
    }

    private func save() {
        let word = editing ?? Word(korean: cleanKorean, meaning: cleanMeaning, source: .mine)
        word.korean = cleanKorean
        word.meaning = cleanMeaning
        word.example = example.trimmingCharacters(in: .whitespacesAndNewlines)
        word.folder = folder
        if editing == nil { modelContext.insert(word) }
        dismiss()
    }
}
