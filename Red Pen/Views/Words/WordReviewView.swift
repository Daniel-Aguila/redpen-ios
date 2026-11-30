//
//  WordReviewView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import SwiftUI
import SwiftData

struct WordReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ProgressStore.self) private var progress
    @Environment(ProStore.self) private var store
    @Query private var words: [Word]
    @AppStorage("newWordsPerDay") private var newWordsPerDay = 10
    @AppStorage("maxReviewsPerDay") private var maxReviewsPerDay = 100
    @AppStorage("autoplayWord") private var autoplayWord = true
    @AppStorage("hideGochi") private var hideGochi = false

    @State private var queue: [Word] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var started = false
    @State private var hop = 0

    private var current: Word? { index < queue.count ? queue[index] : nil }
    var folder: Folder? = nil

    var body: some View {
        VStack(spacing: 0) {
            header
            if let word = current {
                ScrollView {
                    card(word)
                        .padding(.vertical)
                        .padding(.trailing)
                        .padding(.leading, NotebookPaper.marginX + 10)
                        .id(index)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .opacity))
                }
                footer
            } else {
                doneView
            }
        }
        .background(NotebookPaper())
        .sensoryFeedback(.success, trigger: hop)
        .onAppear(perform: start)
        .onDisappear { Speaker.shared.stop() }
        .task(id: index) {
            guard autoplayWord, let word = current else { return }
            try? await Task.sleep(for: .milliseconds(250))
            Speaker.shared.speak(word.korean)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: Double(min(index, queue.count)), total: Double(max(queue.count, 1)))
                .tint(Color.gochiRed)
        }
        .padding()
    }

    private func card(_ word: Word) -> some View {
        Button {
            if revealed {
                Speaker.shared.speak(word.korean)
            } else {
                withAnimation(.snappy) { revealed = true }
            }
        } label: {
            VStack(spacing: 14) {
                Text(verbatim: word.korean)
                    .font(.system(size: 44, weight: .bold))
                    .multilineTextAlignment(.center)
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Color.gochiRed)
                if revealed {
                    Text(verbatim: word.meaning)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                    if !word.example.isEmpty {
                        Divider().frame(width: 120)
                        Text(verbatim: word.example)
                            .font(.body)
                            .multilineTextAlignment(.center)
                        Text(verbatim: word.exampleMeaning)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    Text("Tap to see the meaning")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 300)
            .padding()
            .softCard()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var footer: some View {
        if revealed {
            HStack(spacing: 10) {
                rateButton("Again", .again, tint: Color.gochiRed, prominent: false)
                rateButton("Good", .good, tint: .green, prominent: true)
                rateButton("Easy", .easy, tint: .blue, prominent: false)
            }
            .padding()
        } else {
            Button {
                withAnimation(.snappy) { revealed = true }
            } label: {
                Text("Show meaning").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.gochiRed)
            .padding()
        }
    }

    @ViewBuilder
    private func rateButton(_ title: LocalizedStringKey, _ rating: Rating, tint: Color, prominent: Bool) -> some View {
        let label = Text(title).frame(maxWidth: .infinity)
        if prominent {
            Button { rate(rating) } label: { label }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(tint)
        } else {
            Button { rate(rating) } label: { label }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(tint)
        }
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            Spacer()
            if hideGochi {
                Text(verbatim: "🎉").font(.system(size: 72))
            } else {
                GochiView(xp: progress.xp, celebrate: hop, mood: .happy)
                    .frame(height: 120)
            }
            if queue.isEmpty {
                Text("No words to review right now")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
            } else {
                Text(verbatim: "잘했어요!")
                    .font(.largeTitle.weight(.heavy))
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("Done").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.gochiRed)
        }
        .padding()
        .transition(.opacity)
    }

    private func start() {
        guard !started else { return }
        started = true
        let pool = folder == nil ? words : words.filter { $0.folder == folder }
        queue = Scheduler.wordQueue(pool, all: words, newPerDay: newWordsPerDay, maxReviews: maxReviewsPerDay)
    }

    private func rate(_ rating: Rating) {
        guard let word = current else { return }
        Scheduler.apply(rating, to: word)
        progress.countAnswer()
        if rating == .again {
            queue.append(word)
        } else {
            hop += 1
        }
        withAnimation(.snappy) {
            index += 1
            revealed = false
        }
        if index >= queue.count {
            progress.recordPracticeDay(freezeAllowance: store.tier >= .plus ? ProgressStore.plusFreezesPerMonth : 0)
        }
    }
}
