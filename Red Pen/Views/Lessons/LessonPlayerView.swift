//
//  LessonPlayerView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/23/26.
//

import SwiftUI
import SwiftData

struct LessonPlayerView: View {
    let lesson: Lesson

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ProgressStore.self) private var progress
    @Environment(ProStore.self) private var store
    @Environment(Wallet.self) private var wallet
    @AppStorage("hideGochi") private var hideGochi = false
    @AppStorage("autoAddLessonWords") private var autoAddWords = true

    @State private var index = 0
    @State private var picked: Int?
    @State private var optionOrder: [Int] = []
    @State private var shuffled: [String] = []
    @State private var matchLeft: [Int] = []
    @State private var matchRight: [Int] = []
    @State private var selectedLeft: Int?
    @State private var selectedRight: Int?
    @State private var matchedPairs: Set<Int> = []
    @State private var missLeft: Int?
    @State private var missRight: Int?
    @State private var built: [Int] = []
    @State private var checked = false
    @State private var wasRight = false
    @State private var saved = 0
    @State private var earned = 0
    @State private var spacingOnly = false
    @State private var hop = 0
    @State private var wobble = 0
    @State private var finished = false
    @State private var heardLines: Set<Int> = []
    @State private var revealedLines: Set<Int> = []
    @State private var typedAnswer = ""
    @State private var showHint = false
    @State private var tappedWord: TappedWord?
    
    @FocusState private var typingFocused: Bool
    
    private var steps: [Step] { lesson.steps.filter { $0.kind != .unknown } }
    private var step: Step { steps[index] }
    private var isQuestion: Bool { [.choice, .build, .mistake, .type, .listen].contains(step.kind) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if finished {
                doneView
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        gochiBubble
                        stepContent
                    }
                    .padding(.vertical)
                    .padding(.trailing)
                    .padding(.leading, NotebookPaper.marginX + 10)
                    .id(index)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .opacity))
                }
                footer
            }
        }
        .background(NotebookPaper())
        .sensoryFeedback(.success, trigger: hop)
        .sensoryFeedback(.error, trigger: wobble)
        .onAppear(perform: prepare)
        .onDisappear { Speaker.shared.stop() }
        .sheet(item: $tappedWord) { tapped in
            WordDetailSheet(gloss: tapped.gloss)
        }
        .task(id: index) {
            if step.kind == .example, let ko = step.ko {
                try? await Task.sleep(for: .milliseconds(250))
                Speaker.shared.speak(ko, voiceTag: step.voiceTag)
            }
            if step.kind == .listen, let ko = step.ko {
                try? await Task.sleep(for: .milliseconds(400))
                Speaker.shared.speak(ko, voiceTag: step.voiceTag)
            }
        }
    }
    
    private func koreanSentence(_ text: String) -> String {
        guard let blank = text.range(of: "___") else { return text }
        func isKorean(_ c: Character) -> Bool {
            c == " " || c == "_" || c == "." || c == "?" || ("가"..."힣").contains(c)
        }
        var start = blank.lowerBound
        while start > text.startIndex, isKorean(text[text.index(before: start)]) {
            start = text.index(before: start)
        }
        var end = blank.upperBound
        while end < text.endIndex, isKorean(text[end]) {
            end = text.index(after: end)
        }
        return text[start..<end].trimmingCharacters(in: .whitespaces)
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
            ProgressView(value: Double(finished ? steps.count : index),
                         total: Double(steps.count))
                .tint(Color.gochiRed)
        }
        .padding()
    }

    private var gochiBubble: some View {
        HStack(alignment: .top, spacing: 12) {
            if !hideGochi {
                GochiView(xp: progress.xp, celebrate: hop, mood: .happy)
                    .frame(width: 72, height: 72)
                    .keyframeAnimator(initialValue: 0.0, trigger: wobble) { content, angle in
                        content.rotationEffect(.degrees(angle))
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(-12, duration: 0.07)
                            LinearKeyframe(12, duration: 0.07)
                            LinearKeyframe(-8, duration: 0.07)
                            LinearKeyframe(0, duration: 0.07)
                        }
                    }
            }
            bubbleText
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard()
        }
    }

    private var bubbleText: Text {
        switch step.kind {
        case .say, .choice:
            Text(verbatim: step.text ?? "")
        case .mistake:
            Text("Fix the mistake.")
        case .example:
            Text("Listen, then say it out loud.")
        case .build:
            Text("Put the words in order: \(step.translation ?? "")")
        case .read, .table:
            Text(verbatim: step.cardTitle ?? "")
        case .listen:
            Text("What did you hear?")
        case .match:
            Text("Tap the pairs.")
        default:
            Text(verbatim: step.text ?? "")
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step.kind {
        case .say:
            EmptyView()
        case .example:
            exampleCard
        case .choice:
            choiceView
        case .build:
            buildView
        case .read:
            readView
        case .table:
            tableView
        case .mistake:
            mistakeView
        case .type:
            typeView
        case .listen:
            listenView
        case .match:
            matchView
        default:
            EmptyView()
        }
    }
    
    private var matchView: some View {
        let pairs = (step.matchPairs ?? []).filter { $0.count == 2 }
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 10) {
                ForEach(matchLeft, id: \.self) { i in
                    matchTile(pairs[i][0], done: matchedPairs.contains(i),
                              selected: selectedLeft == i, missed: missLeft == i) {
                        Speaker.shared.speak(pairs[i][0])
                        selectedLeft = i
                        tryMatch()
                    }
                }
            }
            VStack(spacing: 10) {
                ForEach(matchRight, id: \.self) { i in
                    matchTile(pairs[i][1], done: matchedPairs.contains(i),
                              selected: selectedRight == i, missed: missRight == i) {
                        selectedRight = i
                        tryMatch()
                    }
                }
            }
        }
    }

    private func matchTile(_ text: String, done: Bool, selected: Bool, missed: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: text)
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 8)
                .background(done ? Color.green.opacity(0.12)
                            : missed ? Color.gochiRed.opacity(0.12)
                            : Color(.systemBackground), in: .rect(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(done ? Color.green
                                      : (selected || missed) ? Color.gochiRed
                                      : Color.primary.opacity(0.08), lineWidth: 2)
                }
                .opacity(done ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(done)
    }

    private func tryMatch() {
        guard let left = selectedLeft, let right = selectedRight else { return }
        if left == right {
            withAnimation(.snappy) { _ = matchedPairs.insert(left) }
            hop += 1
        } else {
            wobble += 1
            missLeft = left
            missRight = right
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.snappy) {
                    missLeft = nil
                    missRight = nil
                }
            }
        }
        selectedLeft = nil
        selectedRight = nil
    }
    
    private var listenView: some View {
        VStack(spacing: 16) {
            Button {
                Speaker.shared.speak(step.ko ?? "", voiceTag: step.voiceTag)
            } label: {
                VStack(spacing: 10) {
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.gochiRed)
                    if checked {
                        Text(verbatim: step.ko ?? "")
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    } else {
                        Text("Tap to hear it again")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .softCard()
            }
            .buttonStyle(.plain)
            choiceView
        }
    }
    
    private var typeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Type in Korean", text: $typedAnswer)
                .font(.title2.weight(.semibold))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($typingFocused)
                .disabled(checked)
                .submitLabel(.done)
                .onSubmit { if canPress { check() } }
                .padding()
                .background(Color(.systemBackground), in: .rect(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                }

            if !typedAnswer.isEmpty, !containsHangul(typedAnswer) {
                Label("Switch to the Korean keyboard with the 🌐 key.", systemImage: "globe")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let hint = step.hint, !checked {
                if showHint {
                    Text(verbatim: hint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Button("Show hint") {
                        withAnimation(.snappy) { showHint = true }
                    }
                    .font(.footnote.weight(.semibold))
                    .tint(Color.gochiRed)
                }
            }

            if checked { feedback }
        }
        .onAppear { typingFocused = true }
    }

    private func containsHangul(_ text: String) -> Bool {
        text.contains { ("가"..."힣").contains($0) || ("ㄱ"..."ㆎ").contains($0) }
    }

    private enum TypedResult { case right, spacing, wrong }

    private func grade(_ input: String) -> TypedResult {
        func cleaned(_ s: String) -> String {
            s.filter { !".?!,".contains($0) }
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
        }
        let typed = cleaned(input)
        let answers = (step.acceptedAnswers ?? []).map(cleaned)
        if answers.contains(typed) { return .right }
        let noSpaces = typed.filter { !$0.isWhitespace }
        if answers.contains(where: { $0.filter { !$0.isWhitespace } == noSpaces }) { return .spacing }
        return .wrong
    }
    
    private var mistakeView: some View {
        VStack(spacing: 16) {
            Text(verbatim: step.wrongSentence ?? "")
                .font(.title2.weight(.bold))
                .strikethrough(true, color: Color.gochiRed)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .padding(.horizontal)
                .softCard()
            choiceView
        }
    }
    
    private var tableView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .center, horizontalSpacing: 14, verticalSpacing: 10) {
                if let headers = step.tableHeaders {
                    GridRow {
                        ForEach(Array(headers.enumerated()), id: \.offset) { _, header in
                            Text(verbatim: header)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    Divider()
                }
                ForEach(Array((step.tableRows ?? []).enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            tableCell(cell)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            if let tip = step.tip {
                Text(verbatim: tip)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .softCard()
    }

    @ViewBuilder
    private func tableCell(_ cell: String) -> some View {
        if cell.contains(where: { ("가"..."힣").contains($0) || ("ㄱ"..."ㆎ").contains($0) }) {
            Button {
                Speaker.shared.speak(cell)
            } label: {
                Text(verbatim: cell)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.gochiRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
        } else {
            Text(verbatim: cell)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
        
    private var readView: some View {
        let readingLines = step.readingLines ?? []
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(readingLines.enumerated()), id: \.offset) { lineIndex, line in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        TappableKorean(text: line.korean, gloss: line.wordGloss) { wordGloss in
                            tappedWord = TappedWord(gloss: wordGloss)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: heardLines.contains(lineIndex) ? "speaker.wave.2.fill" : "speaker.wave.2")
                            .font(.caption)
                            .foregroundStyle(Color.gochiRed)
                    }
                    if revealedLines.contains(lineIndex) {
                        Text(verbatim: line.translation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
                .onTapGesture {
                    Speaker.shared.speak(line.korean, voiceTag: line.voiceTag ?? step.voiceTag)
                    withAnimation(.snappy) {
                        if heardLines.contains(lineIndex) {
                            revealedLines.insert(lineIndex)
                        } else {
                            heardLines.insert(lineIndex)
                        }
                    }
                }
                .accessibilityAddTraits(.isButton)
                if lineIndex < readingLines.count - 1 {
                    Divider()
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .softCard()
    }

    private var exampleCard: some View {
        VStack(spacing: 10) {
            TappableKorean(text: step.ko ?? "", gloss: step.wordGloss,
                           font: .system(size: 34, weight: .bold), spacing: 8) { wordGloss in
                tappedWord = TappedWord(gloss: wordGloss)
            }
            .multilineTextAlignment(.center)
            Text(verbatim: step.translation ?? "")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let tip = step.tip {
                Text(verbatim: tip)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
            Image(systemName: "speaker.wave.2.fill")
                .foregroundStyle(Color.gochiRed)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal)
        .softCard()
        .contentShape(Rectangle())
        .onTapGesture {
            Speaker.shared.speak(step.ko ?? "", voiceTag: step.voiceTag)
        }
        .accessibilityAddTraits(.isButton)
    }

    private var choiceView: some View {
        VStack(spacing: 10) {
            ForEach(optionOrder, id: \.self) { i in
                let option = (step.options ?? [])[i]
                Button {
                    if !checked { picked = i }
                } label: {
                    Text(verbatim: option)
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(optionFill(i), in: .rect(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(optionBorder(i), lineWidth: 2)
                        }
                }
                .buttonStyle(.plain)
            }
            if checked { feedback }
        }
    }

    private func optionFill(_ i: Int) -> Color {
        if checked {
            if i == step.answer { return .green.opacity(0.15) }
            if i == picked { return Color.gochiRed.opacity(0.12) }
        } else if i == picked {
            return Color.gochiRed.opacity(0.08)
        }
        return Color(.systemBackground)
    }

    private func optionBorder(_ i: Int) -> Color {
        if checked {
            if i == step.answer { return .green }
            if i == picked { return Color.gochiRed }
        } else if i == picked {
            return Color.gochiRed
        }
        return Color.primary.opacity(0.06)
    }

    private var buildView: some View {
        VStack(spacing: 24) {
            WordFlow {
                ForEach(built, id: \.self) { i in
                    Button {
                        if !checked {
                            withAnimation(.snappy) { built.removeAll { $0 == i } }
                        }
                    } label: {
                        chip(shuffled[i])
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.primary.opacity(0.15))
                    .frame(height: 1)
            }

            WordFlow {
                ForEach(shuffled.indices, id: \.self) { i in
                    let used = built.contains(i)
                    Button {
                        withAnimation(.snappy) { built.append(i) }
                    } label: {
                        chip(shuffled[i])
                            .opacity(used ? 0.25 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(used || checked)
                }
            }

            if checked { feedback }
        }
    }

    private func chip(_ word: String) -> some View {
        Text(verbatim: word)
            .font(.title3.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.systemBackground), in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            }
    }

    private var feedback: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: wasRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                wasRight ? Text(verbatim: "정답!") : (spacingOnly ? Text("Almost! Just the spacing.") : Text("Not quite"))
            }
            .font(.headline)
            .foregroundStyle(wasRight ? Color.green : Color.gochiRed)

            if !wasRight, step.kind == .build {
                Text(verbatim: (step.words ?? []).joined(separator: " "))
                    .font(.title3.weight(.semibold))
            }
            if !wasRight, step.kind == .type, let answer = step.acceptedAnswers?.first {
                Text(verbatim: answer)
                    .font(.title3.weight(.semibold))
            }
            if let why = step.why {
                Text(verbatim: why)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .softCard()
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var footer: some View {
        Button {
            if isQuestion && !checked { check() } else { next() }
        } label: {
            (isQuestion && !checked ? Text("Check") : Text("Continue"))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(Color.gochiRed)
        .disabled(!canPress)
        .padding()
    }

    private var canPress: Bool {
        if step.kind == .match { return matchedPairs.count == (step.matchPairs?.count ?? 0) }
        
        guard isQuestion, !checked else { return true }
        
        if [.choice, .mistake, .listen].contains(step.kind) { return picked != nil }
        if step.kind == .type { return !typedAnswer.trimmingCharacters(in: .whitespaces).isEmpty }
        return built.count == shuffled.count
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            Spacer()
            if hideGochi {
                Text("🎉").font(.system(size: 72))
            } else {
                GochiView(xp: progress.xp, celebrate: hop, mood: .happy)
                    .frame(height: 120)
                    .task {
                        try? await Task.sleep(for: .milliseconds(300))
                        hop += 1
                    }
            }
            Text(verbatim: "잘했어요!")
                .font(.largeTitle.weight(.heavy))
            Text(verbatim: lesson.title)
                .foregroundStyle(.secondary)
            if earned > 0 {
                Text("+\(earned) 🍊")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange, in: Capsule())
            }
            if saved > 0 {
                Text("\(saved) mistakes saved to your notebook")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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

    private func prepare() {
        picked = nil
        built = []
        heardLines = []
        revealedLines = []
        optionOrder = Array((step.options ?? []).indices).shuffled()
        checked = false
        wasRight = false
        spacingOnly = false
        typedAnswer = ""
        showHint = false
        let pairCount = step.matchPairs?.count ?? 0
        matchLeft = Array(0..<pairCount).shuffled()
        matchRight = Array(0..<pairCount).shuffled()
        selectedLeft = nil
        selectedRight = nil
        matchedPairs = []
        missLeft = nil
        missRight = nil
        let words = step.words ?? []
        var mixed = words.shuffled()
        var tries = 0
        while mixed == words && words.count > 1 && tries < 5 {
            mixed.shuffle()
            tries += 1
        }
        shuffled = mixed
    }

    private func check() {
        let right: Bool
        switch step.kind {
        case .choice, .mistake, .listen: right = picked == step.answer
        case .build: right = built.map { shuffled[$0] } == (step.words ?? [])
        case .type:
            let result = grade(typedAnswer)
            spacingOnly = result == .spacing
            right = result == .right
        default: right = true
        }
        withAnimation(.snappy) {
            checked = true
            wasRight = right
        }
        if right {
            hop += 1
        } else {
            wobble += 1
            saveMistake()
        }
    }

    private func saveMistake() {
        let original: String
        let corrected: String
        switch step.kind {
        case .choice:
            guard let text = step.text, text.contains("___"),
                  let options = step.options, let picked, let answer = step.answer else { return }
            let sentence = koreanSentence(text)
            original = sentence.replacingOccurrences(of: "___", with: options[picked])
            corrected = sentence.replacingOccurrences(of: "___", with: options[answer])
        case .build:
            original = built.map { shuffled[$0] }.joined(separator: " ")
            corrected = (step.words ?? []).joined(separator: " ")
        case .mistake:
            guard let options = step.options, let picked, let answer = step.answer else { return }
            original = options[picked]
            corrected = options[answer]
        case .type:
            guard let answer = step.acceptedAnswers?.first,
                  containsHangul(typedAnswer),
                  typedAnswer.count <= answer.count * 3 else { return }
            original = typedAnswer
            corrected = answer
        default:
            return
        }
        let c = Correction(original: original, corrected: corrected, note: step.why ?? "")
        c.type = MistakeDetector.detect(original: original, corrected: corrected)
        c.source = .lesson
        modelContext.insert(c)
        saved += 1
    }

    private func next() {
        if index + 1 < steps.count {
            withAnimation(.snappy) {
                index += 1
                prepare()
            }
        } else {
            finish()
        }
    }

    private func finish() {
        let firstTime = !CourseStore.shared.isDone(lesson)
        CourseStore.shared.markDone(lesson)
        if autoAddWords, let unit = WordCollector.unit(containing: lesson) {
            WordCollector.collect(from: lesson, in: unit, context: modelContext)
        }
        if firstTime {
            earned = wallet.earn(20)
            progress.earn(15)
        }
        progress.recordPracticeDay(freezeAllowance: store.tier >= .plus ? ProgressStore.plusFreezesPerMonth : 0)
        withAnimation(.snappy) { finished = true }
    }
}

struct WordFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > maxWidth + 0.5, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX + 0.5, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
