//
//  DiaryEntryView.swift
//  Red Pen
//

import SwiftUI
import SwiftData

struct DiaryEntryView: View {
    let entry: DiaryEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your entry")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(verbatim: entry.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard()

                VStack(alignment: .leading, spacing: 10) {
                    Label(entry.notes.isEmpty ? "Perfect, no mistakes!" : "Gochi's version",
                          systemImage: entry.notes.isEmpty ? "checkmark.seal.fill" : "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(entry.notes.isEmpty ? Color.green : Color.gochiRed)
                    Text(verbatim: entry.corrected)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button {
                            Speaker.shared.speak(entry.corrected)
                        } label: {
                            Label("Listen", systemImage: "speaker.wave.2.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .tint(Color.gochiRed)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard()

                if !entry.notes.isEmpty {
                    Text("What Gochi fixed")
                        .font(.headline)
                    ForEach(entry.notes, id: \.self) { note in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: note.original)
                                .strikethrough(color: .gochiRed)
                                .foregroundStyle(.secondary)
                            Text(verbatim: note.corrected)
                                .font(.headline)
                            Text(verbatim: note.why)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .softCard()
                    }
                }
            }
            .padding()
        }
        .background(NotebookPaper())
        .navigationTitle(Text(entry.createdAt, format: .dateTime.month(.wide).day().year()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Delete entry")
            }
        }
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete entry", role: .destructive) {
                modelContext.delete(entry)
                dismiss()
            }
        }
    }
}
