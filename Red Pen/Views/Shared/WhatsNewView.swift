//
//  WhatsNewView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/17/26.
//

import SwiftUI

struct WhatsNewView: View {
    static let version = "1.3"

    @Environment(\.dismiss) private var dismiss
    @Environment(ProgressStore.self) private var progress
    @AppStorage("selectedTab") private var selectedTab = "practice"
    @AppStorage("hideGochi") private var hideGochi = false
    @State private var flips = 0

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Text("New in Gochimi")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.accentColor.opacity(0.15), in: Capsule())

            if !hideGochi {
                GochiView(xp: progress.xp, celebrate: flips)
                    .frame(height: 120)
            }

            Text("Every word, explained")
                .font(.largeTitle.weight(.heavy))
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 14) {
                row("hand.tap.fill", .taegeukBlue,
                    "Tap any word", "See its meaning, dictionary form and every conjugation. Plus adds Korea's national dictionary in your language.")
                row("rectangle.stack.fill", .green,
                    "Words and flashcards", "Words from your lessons are saved for you. Add your own for free and review them with flashcards.")
                row("graduationcap.fill", .orange,
                    "Deeper lessons", "Units 1 to 10 rebuilt with listening, typing, matching and real dialogues.")
                row("waveform", .gochiRed,
                    "Natural Korean voices", "Every line and word has natural audio, even offline. Pick a voice in Settings.")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard()

            Spacer()

            Button {
                selectedTab = "practice"
                dismiss()
            } label: {
                Text("Try a lesson").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.gochiRed)

            Button("좋아요!") { dismiss() }
                .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 16)
        .background(NotebookPaper())
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            flips += 1
        }
    }

    private func row(_ symbol: String, _ color: Color, _ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(color, in: .rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                Text(text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    WhatsNewView()
        .environment(ProgressStore())
}
