//
//  WordCollector.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import Foundation
import SwiftData

enum WordCollector {
    static func collect(from lesson: Lesson, in unit: CourseUnit, context: ModelContext) {
        let vocab = Dictionary((unit.vocabulary ?? []).map { ($0.korean, $0) }, uniquingKeysWith: { first, _ in first })
        var existing = Set(((try? context.fetch(FetchDescriptor<Word>())) ?? []).map(\.korean))

        for step in lesson.steps where step.kind == .example {
            guard let ko = step.ko, let entry = vocab[ko], !existing.contains(ko) else { continue }
            context.insert(Word(korean: entry.korean, meaning: entry.meaning, source: .lesson, lessonID: lesson.id))
            existing.insert(ko)
        }
        try? context.save()
    }

    static func backfill(context: ModelContext) {
        for unit in CourseStore.shared.course.units {
            for lesson in unit.lessons where CourseStore.shared.isDone(lesson) {
                collect(from: lesson, in: unit, context: context)
            }
        }
    }

    static func unit(containing lesson: Lesson) -> CourseUnit? {
        CourseStore.shared.course.units.first { $0.lessons.contains { $0.id == lesson.id } }
    }
}
