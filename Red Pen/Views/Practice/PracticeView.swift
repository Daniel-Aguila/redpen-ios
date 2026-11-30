//
//  PracticeView.swift
//  Red Pen
//
//  Created by Daniel Aguila on 10/29/26.
//

import SwiftUI
import SwiftData
import StoreKit

struct PracticeView: View {
    @Query private var corrections: [Correction]
    @Query(sort: \Folder.createdAt) private var folders: [Folder]
    @Query private var words: [Word]
    @Environment(ProgressStore.self) private var progress
    @Environment(\.requestReview) private var requestReview
    @Environment(ProStore.self) private var store
    @Environment(Wallet.self) private var wallet
    @AppStorage("reviewAskedVersion") private var reviewAskedVersion = ""
    @AppStorage("hideGochi") private var hideGochi = false

    @State private var scope: PracticeScope = .all
    @State private var session: [Exercise] = []
    @State private var index = 0
    @State private var pendingPro: (() -> Void)?
    @State private var correctCount = 0
    @State private var sessionXP = 0
    @State private var sessionTangerines = 0
    @State private var showingChart = false
    @State private var doneFlips = 0
    @State private var wordFolder: Folder? = nil
    @State private var paywallReady = false
    @State private var showPaywall = false
    @State private var showProPaywall = false
    @State private var showShop = false
    @State private var showGochiPractice = false
    @State private var showDiary = false
    @State private var practiceToRun: SavedPractice?
    @State private var redoCandidate: SavedPractice?
    @State private var showWordReview = false
    @AppStorage("newWordsPerDay") private var newWordsPerDay = 10
    @AppStorage("maxReviewsPerDay") private var maxReviewsPerDay = 100
    @AppStorage("dailyGoal") private var dailyGoal = 10
    @State private var showGoalBanner = false
    @State private var goalFlips = 0

    private var isPro: Bool { store.tier >= .pro }

    private var pool: [Correction] {
        corrections.filter { c in
            switch scope {
            case .all: true
            case .folder(let f): c.folder == f
            case .type(let t): c.type == t
            }
        }
    }

    private var aiMistakes: [GochiAI.MistakeInput] {
        Scheduler.order(corrections, all: corrections, smart: true).prefix(10).map(\.aiInput)
    }

    private var due: [Correction] {
        pool.filter { $0.dueDate <= .now }
    }
    
    private var wordFolders: [Folder] {
        folders.filter(\.hasWords)
    }

    private var wordPool: [Word] {
        guard let wordFolder else { return words }
        return words.filter { $0.folder == wordFolder }
    }

    private var wordsReady: Int {
        Scheduler.wordQueue(wordPool, all: words, newPerDay: newWordsPerDay, maxReviews: maxReviewsPerDay).count
    }

    private var scopeFolder: Folder? {
        if case .folder(let f) = scope { return f }
        return nil
    }

    private var dueByType: [(type: MistakeType, count: Int)] {
        MistakeType.allCases
            .map { type in (type, due.filter { $0.type == type }.count) }
            .filter { $0.count > 0 }
    }

    private var cheer: (emoji: String, text: String) {
        let ratio = session.isEmpty ? 0 : Double(correctCount) / Double(session.count)
        switch ratio {
        case 1: return ("🏆", "완벽해요!")
        case 0.7...: return ("🎉", "잘했어요!")
        case 0.4...: return ("💪", "좋아요!")
        default: return ("🌱", "화이팅!")
        }
    }

    var body: some View {
        NavigationStack {
            VStack {
                if session.isEmpty {
                    startView
                } else if index < session.count {
                    ProgressView(value: Double(index), total: Double(session.count))
                        .padding()
                    ExerciseCardView(exercise: session[index], xp: progress.xp) { rating in
                        finish(rating)
                    } onUpsell: {
                        showProPaywall = true
                    }
                    .id(session[index].id)
                } else {
                    doneView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(NotebookPaper())
            .overlay(alignment: .top) {
                if showGoalBanner {
                    HStack(spacing: 12) {
                        if hideGochi {
                            Text("🎯").font(.title)
                        } else {
                            GochiView(xp: progress.xp, celebrate: goalFlips)
                                .frame(width: 44, height: 44)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("오늘 목표 달성!")
                                .font(.headline)
                            Text("Daily goal complete")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .sensoryFeedback(.success, trigger: goalFlips)
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Hangul chart", systemImage: "character.book.closed") {
                        showingChart = true
                    }
                }
            }
            .sheet(isPresented: $showingChart) {
                HangulChartView()
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showPaywall, onDismiss: {
                PaywallPolicy.recordClosed(tier: store.tier)
            }) {
                PaywallView()
            }
            .sheet(isPresented: $showProPaywall) {
                PaywallView(startOn: .pro)
            }
            .sheet(isPresented: $showShop) {
                ShopView()
            }
            .fullScreenCover(isPresented: $showGochiPractice) {
                GochiPracticeView(mistakes: aiMistakes, saved: practiceToRun)
            }
            .fullScreenCover(isPresented: $showWordReview) {
                WordReviewView(folder: wordFolder)
            }
            .proConsent($pendingPro)
            .confirmationDialog("Your mistakes are mostly the same as last time",
                                isPresented: Binding(get: { redoCandidate != nil }, set: { if !$0 { redoCandidate = nil } }),
                                titleVisibility: .visible,
                                presenting: redoCandidate) { item in
                Button("Redo last practice") {
                    practiceToRun = item
                    showGochiPractice = true
                }
                Button("New practice") {
                    practiceToRun = nil
                    showGochiPractice = true
                }
            }
            .onChange(of: folders) {
                if case .folder(let f) = scope, !folders.contains(f) {
                    scope = .all
                }
                if let current = wordFolder, !folders.contains(current) {
                    wordFolder = nil
                }
            }
        }
    }

    private var startView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle(marked: "연습", subtitle: "Practice your mistakes")
                    .padding(.leading, 20)

                NavigationLink {
                    CourseView()
                } label: {
                    LessonsEntryCard()
                }
                .buttonStyle(.plain)
                
                HStack(spacing: 12) {
                    Button {
                        showWordReview = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.on.rectangle.angled")
                                .foregroundStyle(Color.gochiRed)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Words")
                                    .font(.subheadline.weight(.semibold))
                                if words.isEmpty {
                                    Text("Finish a lesson to collect words")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else if wordsReady == 0 {
                                    Text("All caught up")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("\(wordsReady) words want to say hi again")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if wordFolders.isEmpty {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    } else {
                        Menu {
                            Button("All words") { wordFolder = nil }
                            ForEach(wordFolders) { f in
                                Button {
                                    wordFolder = f
                                } label: {
                                    Text(verbatim: "\(f.emoji) \(f.name)")
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(verbatim: wordFolder.map { "\($0.emoji) \($0.name)" } ?? String(localized: "All"))
                                    .lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                    }
                }
                .padding()
                .softCard()

                VStack(spacing: 16) {
                    if folders.contains(where: \.showsInMistakes) {
                        FolderChipsBar(
                            folders: folders.filter(\.showsInMistakes),
                            selected: scopeFolder,
                            count: { f in
                                corrections.filter { $0.dueDate <= .now && (f == nil || $0.folder == f) }.count
                            },
                            onSelect: { f in
                                scope = f.map { PracticeScope.folder($0) } ?? .all
                            },
                            showsAdd: false,
                            inset: 0
                        )
                    }

                    if due.isEmpty {
                        if pool.isEmpty {
                            Text("📭")
                                .font(.system(size: 56))
                            Text("Nothing here yet")
                                .font(.title2.weight(.bold))
                        } else {
                            Text("🎉")
                                .font(.system(size: 56))
                            Text("다 했어요!")
                                .font(.title2.weight(.bold))
                            Text("You're all caught up. New mistakes will show up here when they're due.")
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                            Button {
                                start(pool)
                            } label: {
                                Label("Review all \(pool.count)", systemImage: "arrow.clockwise")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                        }
                    } else {
                        Text("\(due.count)")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(Color.accentColor)
                        (due.count == 1 ? Text("mistake ready") : Text("mistakes ready"))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            ForEach(dueByType, id: \.type) { item in
                                Label("\(item.count)", systemImage: item.type.symbol)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(item.type.color, in: Capsule())
                            }
                        }

                        Button {
                            start(due)
                        } label: {
                            Label("Start", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)

                        if pool.count > due.count {
                            Button {
                                start(pool)
                            } label: {
                                Label("Review all \(pool.count)", systemImage: "arrow.clockwise")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .card()

                if !corrections.isEmpty {
                    ProFeatureCard(title: "Gochi's practice",
                                   subtitle: isPro ? "Exercises and a story from your mistakes" : "Personal practice with Pro",
                                   symbol: "wand.and.stars",
                                   isPro: isPro) {
                        if isPro { withConsent { openGochiPractice() } } else { showProPaywall = true }
                    }
                }

                ProFeatureCard(title: "Gochi's diary",
                               subtitle: isPro ? "Write in Korean, Gochi corrects it" : "Personal corrections with Pro",
                               symbol: "book.pages",
                               isPro: isPro) {
                    if isPro { withConsent { showDiary = true } } else { showProPaywall = true }
                }

                if isPro {
                    NavigationLink {
                        PracticeHistoryView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "books.vertical.fill")
                                .foregroundStyle(Color.gochiRed)
                            Text("My stories and past practice")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .softCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            if hideGochi {
                Text(cheer.emoji)
                    .font(.system(size: 72))
            } else {
                GochiView(xp: progress.xp, celebrate: doneFlips, mood: .happy)
                    .frame(height: 110)
                    .task {
                        try? await Task.sleep(for: .milliseconds(300))
                        doneFlips += 1
                    }
            }
            Text(cheer.text)
                .font(.largeTitle.weight(.heavy))
            Text("\(correctCount) / \(session.count) correct")
                .font(.title3)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Text("+\(sessionXP) XP")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.taegeukBlue, in: Capsule())
                if sessionTangerines > 0 {
                    Button {
                        showShop = true
                    } label: {
                        Text("+\(sessionTangerines) 🍊")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.orange, in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("Open shop, earned \(sessionTangerines) tangerines")
                }
            }

            Button {
                session = []
                if paywallReady {
                    paywallReady = false
                    PaywallPolicy.recordShown()
                    showPaywall = true
                }
            } label: {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .card()
        .padding()
    }

    private func start(_ items: [Correction]) {
        let smart = store.tier >= .plus
        let ordered = smart ? Scheduler.order(items, all: corrections, smart: true) : items.shuffled()
        session = ordered.prefix(10).shuffled().map { ExerciseGenerator.make(from: $0) }
        index = 0
        correctCount = 0
        sessionXP = 0
        sessionTangerines = 0
    }
    
    private func withConsent(_ run: @escaping () -> Void) {
        if ProConsent.agreed { run() } else { pendingPro = run }
    }

    private func openGochiPractice() {
        if let match = PracticeLibrary.shared.similarRecent(to: aiMistakes.map(\.key)) {
            redoCandidate = match
        } else {
            practiceToRun = nil
            showGochiPractice = true
        }
    }

    private func finish(_ rating: Rating) {
        let correction = session[index].correction
        let wasDue = correction.dueDate <= .now
        if correction.modelContext != nil {
            Scheduler.apply(rating, to: correction)
        }
        progress.countAnswer()
        if wasDue {
            sessionTangerines += wallet.earn(rating == .again ? Reward.wrongDue : Reward.correctDue)
        }
        if progress.todayCount == dailyGoal {
            celebrateGoal()
            sessionTangerines += wallet.earn(Reward.dailyGoal)
        }

        let gained: Int
        if wasDue {
            gained = rating == .again ? 2 : 10
        } else {
            gained = rating == .again ? 0 : 1
        }
        if gained > 0 { progress.earn(gained) }
        sessionXP += gained

        if rating != .again { correctCount += 1 }
        index += 1

        if index == session.count {
            let firstToday = !progress.practicedToday
            progress.recordPracticeDay(freezeAllowance: store.tier >= .plus ? ProgressStore.plusFreezesPerMonth : 0)
            if firstToday {
                sessionTangerines += wallet.earn(Reward.streakBonus(progress.streak))
            }
            let askedForReview = askForReviewIfHappy()
            let goodSession = correctCount * 10 >= session.count * 7
            paywallReady = !askedForReview && goodSession && PaywallPolicy.canAutoShow(tier: store.tier)
        }
    }

    private func celebrateGoal() {
        withAnimation(.spring(duration: 0.4)) { showGoalBanner = true }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            goalFlips += 1
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.easeOut) { showGoalBanner = false }
        }
    }

    @discardableResult
    private func askForReviewIfHappy() -> Bool {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let goodSession = correctCount * 10 >= session.count * 7
        guard reviewAskedVersion != version, progress.streak >= 3, goodSession else { return false }

        reviewAskedVersion = version
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            requestReview()
        }
        return true
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Correction.self, Folder.self, Word.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )

    let work = Folder(name: "Work", emoji: "💼")
    container.mainContext.insert(work)

    let samples = [
        ("저는 학생가 아니에요", "저는 학생이 아니에요"),
        ("밥 먹었어", "밥 먹었어요"),
        ("선생님이 가요", "선생님께서 가세요"),
        ("어제 학교에 가요", "어제 학교에 갔어요"),
        ("할수있어요", "할 수 있어요"),
    ]
    for (i, (original, corrected)) in samples.enumerated() {
        let c = Correction(original: original, corrected: corrected)
        c.type = MistakeDetector.detect(original: original, corrected: corrected)
        if i < 2 { c.folder = work }
        if i == 4 { c.dueDate = .now.addingTimeInterval(86_400) }
        container.mainContext.insert(c)
    }

    return PracticeView()
        .modelContainer(container)
        .environment(ProgressStore())
        .environment(ProStore())
        .environment(Wallet())
}
