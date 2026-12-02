//
//  WordDetailSheet.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import SwiftUI
import SwiftData

struct TappedWord: Identifiable {
    let id = UUID()
    let gloss: WordGloss
}

extension CourseStore {
    func courseWord(_ korean: String) -> CourseWord? {
        for unit in course.units {
            if let matchingWord = unit.vocabulary?.first(where: { $0.korean == korean }) { return matchingWord }
        }
        return nil
    }
}

enum WordForms {
    static let basic = ["polite", "past", "formal", "and"]
    static let more = ["formal_past", "future", "not", "but", "so", "because", "noun_form",
                       "shall_we", "lets", "please", "want"]

    static func label(_ formKey: String) -> String {
        switch formKey {
        case "polite": String(localized: "Polite", comment: "Verb form label")
        case "past": String(localized: "Past", comment: "Verb form label")
        case "formal": String(localized: "Formal", comment: "Verb form label")
        case "formal_past": String(localized: "Formal past", comment: "Verb form label")
        case "future": String(localized: "Future", comment: "Verb form label")
        case "not": String(localized: "Not", comment: "Verb form label: the negative form")
        case "and": String(localized: "And", comment: "Verb form label: joins two actions")
        case "but": String(localized: "But", comment: "Verb form label")
        case "so": String(localized: "So", comment: "Verb form label: gives a reason")
        case "because": String(localized: "Because", comment: "Verb form label")
        case "noun_form": String(localized: "Before a noun", comment: "Verb form label")
        case "shall_we": String(localized: "Shall we?", comment: "Verb form label")
        case "lets": String(localized: "Let's", comment: "Verb form label")
        case "please": String(localized: "Please", comment: "Verb form label: a polite request")
        case "want": String(localized: "Want to", comment: "Verb form label")
        default: formKey
        }
    }
}

struct WordDetailSheet: View {
    let gloss: WordGloss

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ProStore.self) private var store
    @Query private var savedWords: [Word]

    @State private var showPaywall = false
    @State private var dictionaryResult: DictionaryResult?
    @State private var dictionaryMessage: String?
    @State private var isLoadingDictionary = false

    private var isPlus: Bool { store.tier >= .plus }
    private var written: String {
        gloss.written.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }
    private var baseForm: String { gloss.baseForm ?? written }
    private var courseWord: CourseWord? { CourseStore.shared.courseWord(baseForm) }
    private var meaning: String { courseWord?.meaning ?? gloss.meaning ?? "" }
    private var wordForms: [String: String] { courseWord?.forms ?? [:] }
    private var isSaved: Bool { savedWords.contains { $0.korean == baseForm } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if !gloss.isName {
                        if let ending = gloss.ending { endingCard(ending) }
                        if !wordForms.isEmpty { formsCard }
                        if isPlus { dictionaryCard } else { lockRow }
                        addButton
                    }
                }
                .padding()
            }
            .background(NotebookPaper())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView(startOn: .plus)
            }
            .task(id: isPlus) { await loadDictionary() }
        }
        .presentationDetents([.medium, .large])
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: written)
                    .font(.system(size: 32, weight: .heavy))
                if gloss.isName {
                    Text("A name")
                        .foregroundStyle(.secondary)
                } else {
                    if baseForm != written {
                        Text("from \(baseForm)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(verbatim: meaning)
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Button {
                Speaker.shared.speak(written)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.title3)
                    .foregroundStyle(Color.gochiRed)
                    .frame(width: 48, height: 48)
                    .background(Color.gochiRed.opacity(0.1), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hear it")
        }
    }

    private func endingCard(_ ending: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: ending)
                .font(.headline)
                .foregroundStyle(Color.gochiRed)
            Text(verbatim: gloss.endingNote ?? "")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .softCard()
    }

    private var formsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Forms")
                .font(.headline)
            formGrid(WordForms.basic)
            if isPlus {
                formGrid(WordForms.more)
            }
        }
    }

    private func formGrid(_ formKeys: [String]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
            ForEach(formKeys.filter { wordForms[$0] != nil }, id: \.self) { formKey in
                Button {
                    Speaker.shared.speak(wordForms[formKey] ?? "")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: WordForms.label(formKey))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(verbatim: wordForms[formKey] ?? "")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(.systemBackground), in: .rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var lockRow: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                Text("All forms and dictionary")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(verbatim: "Plus")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding()
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private var dictionaryIsEnglishFallback: Bool {
        let appLanguage = Bundle.main.preferredLocalizations.first ?? "en"
        return appLanguage.hasPrefix("pt") || appLanguage.hasPrefix("de")
    }

    private var dictionaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dictionary")
                .font(.headline)

            if isLoadingDictionary {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let dictionaryResult, let mainEntry = dictionaryResult.entries.first {
                entryHeader(mainEntry)
                if let mainSense = mainEntry.senses.first {
                    senseView(mainSense, prominent: true)
                }
                if !mainEntry.examples.isEmpty {
                    examplesView(mainEntry.examples)
                }
                ForEach(Array(mainEntry.senses.dropFirst()), id: \.self) { sense in
                    senseView(sense, prominent: false)
                }
                ForEach(Array(dictionaryResult.entries.dropFirst())) { entry in
                    Divider()
                    entryHeader(entry)
                    ForEach(entry.senses, id: \.self) { sense in
                        senseView(sense, prominent: false)
                    }
                }
                Divider()
                if dictionaryIsEnglishFallback {
                    Text("Korea's national dictionary doesn't have your language yet, so this entry is in English.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(verbatim: dictionaryResult.source)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let entryURL = URL(string: mainEntry.webLink) {
                    Link(destination: entryURL) {
                        Text("Open the full entry")
                            .font(.caption.weight(.semibold))
                    }
                }
            } else if let dictionaryMessage {
                Text(verbatim: dictionaryMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .softCard()
    }

    private func entryHeader(_ entry: DictionaryResult.Entry) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: entry.word)
                .font(.subheadline.weight(.bold))
            Text(verbatim: entry.partOfSpeech)
                .font(.caption)
                .foregroundStyle(.secondary)
            if !entry.pronunciation.isEmpty {
                Text(verbatim: "[\(entry.pronunciation)]")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.primary)
    }

    private func senseView(_ sense: DictionaryResult.Sense, prominent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if !sense.translatedWord.isEmpty {
                Text(verbatim: sense.translatedWord)
                    .font(prominent ? .title3.weight(.bold) : .subheadline.weight(.semibold))
            }
            if !sense.translatedDefinition.isEmpty {
                Text(verbatim: sense.translatedDefinition)
                    .font(.subheadline)
            }
            Text(verbatim: sense.koreanDefinition)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func examplesView(_ examples: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Examples")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            ForEach(examples, id: \.self) { example in
                Button {
                    Speaker.shared.speak(example)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: example)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "speaker.wave.2")
                            .font(.caption)
                            .foregroundStyle(Color.gochiRed)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var addButton: some View {
        Button {
            guard !isSaved else { return }
            modelContext.insert(Word(korean: baseForm, meaning: meaning, source: .mine))
        } label: {
            Label(isSaved ? "In your words" : "Add to my words",
                  systemImage: isSaved ? "checkmark" : "plus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(isSaved ? .green : Color.gochiRed)
        .disabled(isSaved)
    }

    private func loadDictionary() async {
        guard isPlus, !gloss.isName, dictionaryResult == nil else { return }
        isLoadingDictionary = true
        dictionaryMessage = nil
        defer { isLoadingDictionary = false }
        do {
            let lookupResult = try await KoreanDictionary.lookup(baseForm)
            if lookupResult.found {
                dictionaryResult = lookupResult
            } else {
                dictionaryMessage = String(localized: "This word isn't in the dictionary.")
            }
        } catch {
            dictionaryMessage = error.localizedDescription
        }
    }
}

struct TappableKorean: View {
    let text: String
    let gloss: [WordGloss]?
    var font: Font = .title3.weight(.semibold)
    var spacing: CGFloat = 6
    let onTap: (WordGloss) -> Void

    var body: some View {
        if let gloss, !gloss.isEmpty {
            WordFlow(spacing: spacing) {
                ForEach(Array(gloss.enumerated()), id: \.offset) { _, wordGloss in
                    Button {
                        onTap(wordGloss)
                    } label: {
                        Text(verbatim: wordGloss.written)
                            .font(font)
                            .underline(true, pattern: .dot, color: .secondary.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            Text(verbatim: text)
                .font(font)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
