//
//  NotebookView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import SwiftUI

enum NotebookSection: String, CaseIterable {
    case mistakes, words
}

struct NotebookView: View {
    @AppStorage("notebookSection") private var sectionRaw = NotebookSection.mistakes.rawValue

    private var section: Binding<NotebookSection> {
        Binding(
            get: { NotebookSection(rawValue: sectionRaw) ?? .mistakes },
            set: { sectionRaw = $0.rawValue }
        )
    }

    var body: some View {
        if section.wrappedValue == .mistakes {
            ContentView(section: section)
        } else {
            WordsListView(section: section)
        }
    }
}

struct NotebookSectionPicker: View {
    @Binding var section: NotebookSection

    var body: some View {
        Picker("Section", selection: $section) {
            Text("Mistakes").tag(NotebookSection.mistakes)
            Text("Words").tag(NotebookSection.words)
        }
        .pickerStyle(.segmented)
        .frame(width: 200)
    }
}
