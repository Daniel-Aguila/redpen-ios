//
//  WordCollector.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import Foundation
import SwiftData

enum WordCollector {
    private static let unitEmoji: [Int: String] = [
        0: "🔤", 1: "👋", 2: "👨‍👩‍👧", 3: "☀️", 4: "🏫", 5: "🌦️", 6: "🎁", 7: "🏠", 9: "⚽"
    ]

    static func collect(from lesson: Lesson, in unit: CourseUnit, context: ModelContext, fileExisting: Bool = false) {
        let vocab = Dictionary((unit.vocabulary ?? []).map { ($0.korean, $0) }, uniquingKeysWith: { first, _ in first })
        let taught = lesson.steps.compactMap { $0.kind == .example ? $0.ko : nil }.filter { vocab[$0] != nil }
        guard !taught.isEmpty else { return }

        let all = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        var byKorean = Dictionary(all.map { ($0.korean, $0) }, uniquingKeysWith: { first, _ in first })
        let folder = unitFolder(for: unit, context: context)

        for ko in taught {
            if let existing = byKorean[ko] {
                if fileExisting, existing.source == .lesson, existing.folder == nil {
                    existing.folder = folder
                }
                continue
            }
            guard let entry = vocab[ko] else { continue }
            let word = Word(korean: entry.korean, meaning: entry.meaning, source: .lesson, lessonID: lesson.id)
            word.folder = folder
            context.insert(word)
            byKorean[ko] = word
        }
        try? context.save()
    }

    static func backfill(context: ModelContext) {
        for unit in CourseStore.shared.course.units {
            for lesson in unit.lessons where CourseStore.shared.isDone(lesson) {
                collect(from: lesson, in: unit, context: context, fileExisting: true)
            }
        }
    }

    static func unit(containing lesson: Lesson) -> CourseUnit? {
        CourseStore.shared.course.units.first { $0.lessons.contains { $0.id == lesson.id } }
    }

    private static func unitFolder(for unit: CourseUnit, context: ModelContext) -> Folder {
        let key = "unit\(unit.id)"
        let folders = (try? context.fetch(FetchDescriptor<Folder>())) ?? []
        if let existing = folders.first(where: { $0.key == key }) { return existing }
        let folder = Folder(name: unit.title, emoji: unitEmoji[unit.id] ?? "📚")
        folder.key = key
        context.insert(folder)
        return folder
    }
}
