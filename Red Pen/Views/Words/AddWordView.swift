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
    @Environment(ProStore.self) private var store
    @Query private var words: [Word]
    @Query(sort: \Folder.createdAt) private var folders: [Folder]

    @State private var korean = ""
    @State private var meaning = ""
    @State private var example = ""
    @State private var folder: Folder? = nil
    @State private var loaded = false
    @State private var isLookingUp = false
    @State private var lookupMessage: String?
    @State private var dictionarySource: String?
    @State private var exampleFromDictionary = ""
    @State private var showPaywall = false
    @FocusState private var koreanFocused: Bool

    private var isPlus: Bool { store.tier >= .plus }
    private var cleanKorean: String { korean.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanMeaning: String { meaning.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanExample: String { example.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasKoreanLetters: Bool {
        cleanKorean.contains { ("가"..."힣").contains($0) }
    }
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
                    if hasKoreanLetters {
                        dictionaryButton
                    }
                    if let lookupMessage {
                        Text(verbatim: lookupMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    TextField("Meaning", text: $meaning, axis: .vertical)
                } header: {
                    Text("Meaning")
                } footer: {
                    if let dictionarySource {
                        Text(verbatim: dictionarySource)
                    }
                }
                Section("Example sentence (optional)") {
                    TextField("Example", text: $example, prompt: Text(verbatim: "떡볶이를 좋아해요."), axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                if !folders.isEmpty {
                    Section {
                        Picker("Folder", selection: $folder) {
                            Text("No folder").tag(Folder?.none)
                            ForEach(folders) { folderOption in
                                Text(verbatim: "\(folderOption.emoji) \(folderOption.name)").tag(Folder?.some(folderOption))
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
            .sheet(isPresented: $showPaywall) {
                PaywallView(startOn: .plus)
            }
            .onChange(of: korean) {
                lookupMessage = nil
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.medium, .large])
    }

    private var dictionaryButton: some View {
        Button {
            if isPlus {
                lookUp()
            } else {
                showPaywall = true
            }
        } label: {
            HStack(spacing: 8) {
                Label("Fill in from the dictionary", systemImage: "character.book.closed")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if isLookingUp {
                    ProgressView()
                } else if !isPlus {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                    Text(verbatim: "Plus")
                        .font(.caption.weight(.bold))
                }
            }
            .foregroundStyle(isPlus ? Color.gochiRed : Color.secondary)
        }
        .disabled(isLookingUp)
    }

    private func lookUp() {
        let wordToLookUp = cleanKorean
        isLookingUp = true
        lookupMessage = nil
        Task {
            defer { isLookingUp = false }
            do {
                let lookupResult = try await KoreanDictionary.lookup(wordToLookUp)
                guard wordToLookUp == cleanKorean else { return }
                guard lookupResult.found,
                      let mainEntry = lookupResult.entries.first,
                      let mainSense = mainEntry.senses.first else {
                    lookupMessage = String(localized: "Not in the dictionary. Try the dictionary form, like 먹다.")
                    return
                }
                let dictionaryMeaning = mainSense.translatedWord.isEmpty
                    ? mainSense.translatedDefinition
                    : mainSense.translatedWord
                meaning = lookupResult.languageCode == "ja" ? withoutReadings(dictionaryMeaning) : dictionaryMeaning
                if cleanExample.isEmpty || cleanExample == exampleFromDictionary {
                    example = mainEntry.examples.first ?? ""
                    exampleFromDictionary = example
                }
                dictionarySource = lookupResult.source
            } catch {
                lookupMessage = error.localizedDescription
            }
        }
    }

    private func withoutReadings(_ japaneseMeaning: String) -> String {
        let pieces = japaneseMeaning.split(separator: "。").map { piece -> String in
            let trimmedPiece = piece.trimmingCharacters(in: .whitespaces)
            guard let openBracket = trimmedPiece.firstIndex(of: "【"),
                  let closeBracket = trimmedPiece.firstIndex(of: "】"),
                  openBracket < closeBracket else { return trimmedPiece }
            return String(trimmedPiece[trimmedPiece.index(after: openBracket)..<closeBracket])
        }
        return pieces.filter { !$0.isEmpty }.joined(separator: "、")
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
        word.example = cleanExample
        word.folder = folder
        if editing == nil { modelContext.insert(word) }
        dismiss()
    }
}
