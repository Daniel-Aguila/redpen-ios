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
    @AppStorage("selectedTab") private var selectedTab = "home"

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
    @State private var showHistory = false
    @State private var playing: Lesson?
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

    private var nextLesson: Lesson? {
        CourseStore.shared.nextLesson { $0.isFree || store.tier >= .plus }
    }

    private var scopeFolder: Folder? {
        if case .folder(let f) = scope { return f }
        return nil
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
                    HStack(spacing: 14) {
                        Button {
                            session = []
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityLabel("Close")
                        ProgressView(value: Double(index), total: Double(session.count))
                            .tint(Color.gochiRed)
                    }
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
            .fullScreenCover(item: $playing) { lesson in
                LessonPlayerView(lesson: lesson)
            }
            .fullScreenCover(isPresented: $showDiary) {
                DiaryView()
            }
            .navigationDestination(isPresented: $showHistory) {
                PracticeHistoryView()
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
            VStack(alignment: .leading, spacing: 18) {
                greeting
                continueButton

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    hubBox("Words", subtitle: wordsSubtitle,
                           symbol: "rectangle.on.rectangle.angled", color: .green) {
                        showWordReview = true
                    } badge: {
                        if !wordFolders.isEmpty {
                            folderMenu(title: wordFolder.map { "\($0.emoji) \($0.name)" },
                                       folders: wordFolders) { wordFolder = $0 }
                        }
                    }

                    hubBox("Mistakes", subtitle: mistakesSubtitle,
                           symbol: "pencil.line", color: .gochiRed) {
                        if !due.isEmpty {
                            start(due)
                        } else if !pool.isEmpty {
                            start(pool)
                        } else {
                            selectedTab = "notebook"
                        }
                    } badge: {
                        if folders.contains(where: \.showsInMistakes) {
                            folderMenu(title: scopeFolder.map { "\($0.emoji) \($0.name)" },
                                       folders: folders.filter(\.showsInMistakes)) { f in
                                scope = f.map { PracticeScope.folder($0) } ?? .all
                            }
                        }
                    }

                    hubBox("Gochi's quiz", subtitle: Text("New questions made from your mistakes"),
                           symbol: "wand.and.stars", color: .orange) {
                        if !isPro {
                            showProPaywall = true
                        } else if corrections.isEmpty {
                            selectedTab = "notebook"
                        } else {
                            withConsent { openGochiPractice() }
                        }
                    } badge: {
                        if !isPro { lockBadge }
                    }

                    hubBox("Diary", subtitle: Text("Write about your day, Gochi checks it"),
                           symbol: "book.pages", color: .teal) {
                        if isPro { withConsent { showDiary = true } } else { showProPaywall = true }
                    } badge: {
                        if !isPro { lockBadge }
                    }
                }

                hubBox("Stories", subtitle: Text("Your stories and past practice"),
                       symbol: "books.vertical.fill", color: .purple) {
                    if isPro { showHistory = true } else { showProPaywall = true }
                } badge: {
                    if !isPro { lockBadge }
                }
            }
            .padding()
        }
    }

    private var greeting: some View {
        HStack(alignment: .center, spacing: 12) {
            if !hideGochi {
                GochiView(xp: progress.xp, mood: .happy)
                    .frame(width: 64, height: 64)
            }
            Text("안녕! What shall we do today?")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard()
        }
    }

    private var continueButton: some View {
        Button {
            if let nextLesson {
                playing = nextLesson
            } else {
                selectedTab = "lessons"
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Continue with lessons")
                        .font(.title3.weight(.bold))
                    lessonsSubtitle
                        .font(.subheadline)
                        .opacity(0.9)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(Color.gochiRed, in: .rect(cornerRadius: 20))
            .shadow(color: Color.gochiRed.opacity(0.3), radius: 10, y: 5)
        }
        .buttonStyle(PressableStyle())
    }

    private var lessonsSubtitle: Text {
        if let nextLesson {
            Text(verbatim: nextLesson.title)
        } else {
            Text("See all lessons")
        }
    }

    private var wordsSubtitle: Text {
        if words.isEmpty {
            Text("Finish a lesson to collect words")
        } else if wordsReady == 0 {
            Text("All caught up")
        } else {
            Text("\(wordsReady) words want to say hi again")
        }
    }

    private var mistakesSubtitle: Text {
        if !due.isEmpty {
            Text("Fix \(due.count) from your notebook")
        } else if !pool.isEmpty {
            Text("All caught up. Tap to review again.")
        } else {
            Text("Nothing here yet")
        }
    }

    private var lockBadge: some View {
        Label("Pro", systemImage: "lock.fill")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.secondary)
    }

    private func folderMenu(title: String?, folders: [Folder], onSelect: @escaping (Folder?) -> Void) -> some View {
        Menu {
            Button("All") { onSelect(nil) }
            ForEach(folders) { f in
                Button {
                    onSelect(f)
                } label: {
                    Text(verbatim: "\(f.emoji) \(f.name)")
                }
            }
        } label: {
            HStack(spacing: 3) {
                Text(verbatim: title ?? String(localized: "All"))
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.06), in: Capsule())
            .frame(maxWidth: 96, alignment: .trailing)
        }
    }

    private func hubBox<Badge: View>(_ title: LocalizedStringKey, subtitle: Text, symbol: String, color: Color,
                                     action: @escaping () -> Void,
                                     @ViewBuilder badge: () -> Badge) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: symbol)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(color, in: .rect(cornerRadius: 10))
                Text(title)
                    .font(.headline)
                subtitle
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
            .padding(14)
            .softCard()
        }
        .buttonStyle(PressableStyle())
        .overlay(alignment: .topTrailing) {
            badge()
                .padding(12)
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
