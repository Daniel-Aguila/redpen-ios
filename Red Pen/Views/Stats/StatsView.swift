//
//  StatsView.swift
//  Red Pen
//

import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
    @Query private var corrections: [Correction]
    @Query private var words: [Word]
    @Environment(ProgressStore.self) private var progress
    @Environment(ProStore.self) private var store
    @AppStorage("hideGochi") private var hideGochi = false
    @AppStorage("newWordsPerDay") private var newWordsPerDay = 10
    @AppStorage("maxReviewsPerDay") private var maxReviewsPerDay = 100
    @State private var gochiTaps = 0
    @State private var showPaywall = false
    @State private var showSettings = false
    @State private var showWordReview = false

    private struct TypeSummary: Identifiable {
        let type: MistakeType
        let total: Int
        let solid: Int
        var id: MistakeType { type }
        var ratio: Double { total == 0 ? 0 : Double(solid) / Double(total) }
    }

    private struct UpcomingDay: Identifiable {
        let day: Date
        let words: Int
        let corrections: Int
        var id: Date { day }
        var total: Int { words + corrections }
    }

    private var isPlus: Bool { store.tier >= .plus }

    private var freezeAllowance: Int { isPlus ? ProgressStore.plusFreezesPerMonth : 0 }

    private var currentStreak: Int {
        progress.streakIsAlive(freezeAllowance: freezeAllowance) ? progress.streak : 0
    }

    private var todaysWordQueue: [Word] {
        Scheduler.wordQueue(words, newPerDay: newWordsPerDay, maxReviews: maxReviewsPerDay)
    }

    private var wordsToReview: Int { todaysWordQueue.filter { !$0.isNew }.count }
    private var newWordsToday: Int { todaysWordQueue.filter(\.isNew).count }
    private var correctionsDue: Int { corrections.filter { $0.dueDate <= .now }.count }

    private var learnedWords: Int { words.filter(\.isLearned).count }
    private var learningWords: Int { words.filter { !$0.isNew && !$0.isLearned }.count }
    private var unseenWords: Int { words.filter(\.isNew).count }

    private var hardestWords: [Word] {
        words.filter { $0.lapses > 0 }
            .sorted { $0.lapses == $1.lapses ? $0.ease < $1.ease : $0.lapses > $1.lapses }
            .prefix(5)
            .map { $0 }
    }

    private var typeSummaries: [TypeSummary] {
        MistakeType.allCases
            .map { type in
                let ofType = corrections.filter { $0.type == type }
                return TypeSummary(type: type, total: ofType.count,
                                   solid: ofType.filter(Scheduler.isMastered).count)
            }
            .filter { $0.total > 0 }
            .sorted { $0.ratio == $1.ratio ? $0.total > $1.total : $0.ratio < $1.ratio }
    }

    private var upcoming: [UpcomingDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func isDue(_ dueDate: Date, on day: Date, isToday: Bool) -> Bool {
            let dueDay = calendar.startOfDay(for: dueDate)
            return isToday ? dueDay <= day : dueDay == day
        }
        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            let wordCount = words.filter { !$0.isNew && isDue($0.dueDate, on: day, isToday: offset == 0) }.count
            let correctionCount = corrections.filter { isDue($0.dueDate, on: day, isToday: offset == 0) }.count
            return UpcomingDay(day: day, words: wordCount, corrections: correctionCount)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageTitle(marked: "통계", subtitle: "Your progress")
                        .padding(.leading, 20)

                    gochiCard

                    if words.isEmpty && corrections.isEmpty {
                        ContentUnavailableView("No stats yet",
                                               systemImage: "chart.bar",
                                               description: Text("Finish a lesson or save a correction first."))
                    } else {
                        todayCard
                        if !words.isEmpty {
                            wordsKnownCard
                        }
                        if isPlus {
                            upcomingCard
                            if !hardestWords.isEmpty {
                                hardestWordsCard
                            }
                            if !typeSummaries.isEmpty {
                                mistakesCard
                            }
                        } else {
                            lockedCard
                        }
                    }
                }
                .padding()
            }
            .background(NotebookPaper())
            .hardTopEdge()
            .navigationTitle("Me")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView(startOn: .plus)
            }
            .fullScreenCover(isPresented: $showWordReview) {
                WordReviewView()
            }
        }
    }

    private var gochiCard: some View {
        HStack(spacing: 14) {
            if !hideGochi {
                Button {
                    gochiTaps += 1
                } label: {
                    GochiView(xp: progress.xp, celebrate: gochiTaps)
                        .frame(width: 64, height: 64)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: hideGochi ? "XP" : "고치 · \(progress.form.title)")
                    .font(.headline)
                Text("\(progress.xp) XP total")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let next = progress.form.next {
                    Text(hideGochi ? String(localized: "\(next.minXP - progress.xp) XP to next level")
                                   : String(localized: "\(next.minXP - progress.xp) XP to \(next.title)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !hideGochi {
                    NavigationLink {
                        GochiJourneyView()
                    } label: {
                        Label("Journey", systemImage: "map")
                            .font(.caption.weight(.semibold))
                    }
                }
            }

            Spacer()

            VStack(spacing: 2) {
                Image(systemName: currentStreak == 0 ? "flame" : "flame.fill")
                    .font(.title2)
                    .foregroundStyle(currentStreak == 0 ? Color.secondary : Color.accentColor)
                Text("\(currentStreak)")
                    .font(.headline)
                Text("day streak")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if isPlus {
                    Label("\(progress.freezesLeft(allowance: freezeAllowance)) freezes", systemImage: "snowflake")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.cyan)
                }
            }
        }
        .card()
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today")
                .font(.headline)
            HStack(spacing: 8) {
                todayNumber(wordsToReview, label: "Words to review", color: .taegeukBlue)
                todayNumber(newWordsToday, label: "New words", color: .green)
                todayNumber(correctionsDue, label: "Corrections due", color: Color.gochiRed)
            }
            if wordsToReview + newWordsToday > 0 {
                Button {
                    showWordReview = true
                } label: {
                    Text("Review words").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Color.gochiRed)
            } else if correctionsDue == 0 {
                Text("All done for today.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if correctionsDue > 0 {
                Text("Corrections are in the Practice tab.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func todayNumber(_ value: Int, label: LocalizedStringKey, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.title.weight(.bold))
                .foregroundStyle(value > 0 ? color : Color.secondary)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var wordsKnownCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(learnedWords)")
                    .font(.largeTitle.weight(.bold))
                Text("words learned")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            GeometryReader { geometry in
                let total = max(words.count, 1)
                HStack(spacing: 2) {
                    segment(count: learnedWords, total: total, width: geometry.size.width, color: .green)
                    segment(count: learningWords, total: total, width: geometry.size.width, color: .orange)
                    segment(count: unseenWords, total: total, width: geometry.size.width, color: Color(.systemGray4))
                }
            }
            .frame(height: 14)
            .clipShape(Capsule())
            HStack(spacing: 14) {
                legend(learnedWords, label: "Learned", color: .green)
                legend(learningWords, label: "Learning", color: .orange)
                legend(unseenWords, label: "New", color: Color(.systemGray4))
            }
            Text("A word counts as learned once you remember it a week later.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    @ViewBuilder
    private func segment(count: Int, total: Int, width: CGFloat, color: Color) -> some View {
        if count > 0 {
            Rectangle()
                .fill(color)
                .frame(width: max(4, width * CGFloat(count) / CGFloat(total)))
        }
    }

    private func legend(_ value: Int, label: LocalizedStringKey, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(value)")
                .font(.caption.weight(.semibold))
        }
    }

    private var upcomingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Coming up")
                    .font(.headline)
                Spacer()
                Text("\(upcoming.map(\.total).reduce(0, +)) this week")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Chart {
                ForEach(upcoming) { item in
                    BarMark(
                        x: .value("Day", item.day, unit: .day),
                        y: .value("Reviews", item.words),
                        width: .ratio(0.5)
                    )
                    .foregroundStyle(Color.taegeukBlue)
                    BarMark(
                        x: .value("Day", item.day, unit: .day),
                        y: .value("Reviews", item.corrections),
                        width: .ratio(0.5)
                    )
                    .foregroundStyle(Color.gochiRed)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 120)
            HStack(spacing: 14) {
                legend(upcoming.map(\.words).reduce(0, +), label: "Words", color: .taegeukBlue)
                legend(upcoming.map(\.corrections).reduce(0, +), label: "Corrections", color: Color.gochiRed)
            }
        }
        .card()
    }

    private var hardestWordsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hardest words")
                .font(.headline)
            ForEach(hardestWords) { word in
                HStack(spacing: 10) {
                    Text(verbatim: word.korean)
                        .font(.body.weight(.semibold))
                    Text(verbatim: word.meaning)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Label("\(word.lapses)", systemImage: "arrow.counterclockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.gochiRed)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    Speaker.shared.speak(word.korean)
                }
            }
            Text("Times you forgot each word. Tap one to hear it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private var mistakesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your mistakes")
                    .font(.headline)
                Spacer()
                Text("\(corrections.filter(\.isLearned).count)/\(corrections.count) learned")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(typeSummaries) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: item.type.symbol)
                            .foregroundStyle(item.type.color)
                            .frame(width: 24)
                        Text(item.type.label)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(item.solid)/\(item.total) solid")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: item.ratio)
                        .tint(item.type.color)
                }
            }
            Text("Weakest first. Smart review puts these first too.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private var lockedCard: some View {
        upcomingCard
            .blur(radius: 6)
            .allowsHitTesting(false)
            .overlay {
                VStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.title3)
                    Text("Detailed stats")
                        .font(.headline)
                    Text("See what's coming up, your hardest words and which mistakes need work.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        showPaywall = true
                    } label: {
                        Text("Get Plus")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 40)
                            .background(Color.gochiRed, in: .capsule)
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding()
            }
    }
}

#Preview {
    StatsView()
        .modelContainer(for: [Correction.self, Word.self], inMemory: true)
        .environment(ProgressStore())
        .environment(ProStore())
}
