//
//  Red_PenApp.swift
//  Red Pen
//
//  Created by Daniel Aguila on 10/28/26.
//

import SwiftUI
import SwiftData

@main
struct Red_PenApp: App {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("whatsNewSeen") private var whatsNewSeen = ""
    @AppStorage("selectedTab") private var selectedTab = "home"
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("hideGochi") private var hideGochi = false
    @AppStorage("iCloudSync") private var iCloudSync = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 20 * 60
    @AppStorage("wordsBackfilled2") private var wordsBackfilled = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var progress = ProgressStore()
    @State private var store = ProStore()
    @State private var wallet = Wallet()
    @State private var container = Red_PenApp.makeContainer(
        sync: UserDefaults.standard.bool(forKey: "iCloudSync")
    )
    
    init() {
        CourseStore.shared.migrateToV2()
        if UserDefaults.standard.string(forKey: "selectedTab") == "settings" {
            UserDefaults.standard.set("stats", forKey: "selectedTab")
        }
    }

    static func makeContainer(sync: Bool) -> ModelContainer {
        let schema = Schema([Correction.self, Folder.self, Word.self, DiaryEntry.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: sync ? .automatic : .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            rootView
        }
        .modelContainer(container)
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            Tab("Practice", systemImage: "target", value: "practice") {
                PracticeView()
            }
            Tab("Lessons", systemImage: "graduationcap.fill", value: "lessons") {
                NavigationStack {
                    CourseView()
                }
            }
            Tab("Notebook", systemImage: "book.closed", value: "notebook") {
                NotebookView()
            }
            Tab("Home", systemImage: "house.fill", value: "home") {
                HabitatView()
            }
            Tab("Me", systemImage: "person.crop.circle", value: "stats") {
                StatsView()
            }
        }
    }

    private var tabsWithScreens: some View {
        tabs
            .fullScreenCover(isPresented: Binding(
                get: { !hasSeenOnboarding },
                set: { if !$0 { hasSeenOnboarding = true } }
            )) {
                OnboardingView()
                    .environment(progress)
                    .environment(store)
                    .environment(wallet)
                    .modelContainer(container)
            }
            .sheet(isPresented: Binding(
                get: { hasSeenOnboarding && whatsNewSeen != WhatsNewView.version },
                set: { if !$0 { whatsNewSeen = WhatsNewView.version } }
            )) {
                WhatsNewView()
                    .environment(progress)
                    .environment(store)
                    .environment(wallet)
            }
            .fullScreenCover(item: Binding(
                get: { hideGochi ? nil : progress.pendingEvolution },
                set: { progress.pendingEvolution = $0 }
            )) { form in
                EvolutionView(form: form)
                    .environment(progress)
                    .environment(store)
                    .environment(wallet)
            }
    }

    private var tabsWithEvents: some View {
        tabsWithScreens
            .onChange(of: progress.pendingEvolution) { _, form in
                if hideGochi, form != nil { progress.pendingEvolution = nil }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    refreshReminder()
                    importShared()
                }
            }
            .onChange(of: progress.lastPracticeDay) {
                refreshReminder()
            }
            .onChange(of: store.tier) { _, tier in
                if tier < .plus { iCloudSync = false }
                if AppIcon.current.requiredTier > tier {
                    Task { try? await UIApplication.shared.setAlternateIconName(nil) }
                }
                wallet.checkStyle(hasPlus: tier >= .plus, hasPro: tier >= .pro)
            }
    }

    private var rootView: some View {
        tabsWithEvents
            .environment(progress)
            .environment(store)
            .environment(wallet)
            .task { await store.start { wallet.addPurchased($0) } }
            .task { Speaker.shared.warmUp() }
            .task {
                guard !wordsBackfilled else { return }
                WordCollector.backfill(context: container.mainContext)
                wordsBackfilled = true
            }
    }

    private func refreshReminder() {
        Reminder.refresh(enabled: reminderOn, minutesAfterMidnight: reminderMinutes,
                         practicedToday: progress.practicedToday)
    }
    
    private func importShared() {
        let context = container.mainContext
        for shared in ShareInbox.takeAll() {
            let c = Correction(original: shared.original, corrected: shared.corrected)
            c.type = MistakeDetector.detect(original: shared.original, corrected: shared.corrected)
            c.source = .share
            context.insert(c)
        }
        try? context.save()
    }
}
