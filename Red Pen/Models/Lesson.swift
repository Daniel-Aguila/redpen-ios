//
//  Lesson.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/23/26.
//

import Foundation

struct Course: Codable {
    let units: [CourseUnit]
    var formatVersion: Int?

    enum CodingKeys: String, CodingKey {
        case units
        case formatVersion = "version"
    }
}

struct CourseUnit: Codable, Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let lessons: [Lesson]
    var vocabulary: [CourseWord]?
    var formatVersion: Int?

    var isFree: Bool { id <= 2 }

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, lessons
        case vocabulary = "words"
        case formatVersion = "version"
    }
}

struct CourseWord: Codable, Hashable {
    enum PartOfSpeech: String, Codable {
        case noun, verb, adjective, pronoun, word, phrase, other

        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = PartOfSpeech(rawValue: raw) ?? .other
        }

        var conjugates: Bool { self == .verb || self == .adjective }
    }

    let korean: String
    let meaning: String
    let partOfSpeech: PartOfSpeech
    var irregularType: String?
    var forms: [String: String]?

    enum CodingKeys: String, CodingKey {
        case korean = "ko"
        case meaning, forms
        case partOfSpeech = "pos"
        case irregularType = "irregular"
    }
}

struct Lesson: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let steps: [Step]
    var lessonType: String?

    var isReadingLesson: Bool { lessonType == "read" }

    enum CodingKeys: String, CodingKey {
        case id, title, steps
        case lessonType = "kind"
    }
}

struct WordGloss: Codable, Hashable {
    let written: String
    var baseForm: String?
    var meaning: String?
    var ending: String?
    var endingNote: String?
    private var nameFlag: Bool?

    var isName: Bool { nameFlag ?? false }

    enum CodingKeys: String, CodingKey {
        case written = "w"
        case baseForm = "base"
        case meaning = "mean"
        case ending = "end"
        case endingNote = "endNote"
        case nameFlag = "name"
    }
}

struct ReadingLine: Codable, Hashable {
    let korean: String
    let translation: String
    var wordGloss: [WordGloss]?
    var voiceTag: String?

    enum CodingKeys: String, CodingKey {
        case korean = "ko"
        case translation
        case wordGloss = "gloss"
        case voiceTag = "voice"
    }
}

struct Step: Codable, Hashable {
    enum Kind: String, Codable {
        case say, example, choice, build
        case table, type, listen, match, mistake, read
        case unknown

        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Kind(rawValue: raw) ?? .unknown
        }
    }

    let kind: Kind
    var text: String?
    var ko: String?
    var translation: String?
    var tip: String?
    var options: [String]?
    var answer: Int?
    var words: [String]?
    var why: String?
    var wordGloss: [WordGloss]?
    var cardTitle: String?
    var tableHeaders: [String]?
    var tableRows: [[String]]?
    var acceptedAnswers: [String]?
    var hint: String?
    var matchPairs: [[String]]?
    var wrongSentence: String?
    var voiceTag: String?
    var readingLines: [ReadingLine]?

    enum CodingKeys: String, CodingKey {
        case kind, text, ko, translation, options, answer, words, why, hint
        case tip = "note"
        case wordGloss = "gloss"
        case cardTitle = "title"
        case tableHeaders = "headers"
        case tableRows = "rows"
        case acceptedAnswers = "answers"
        case matchPairs = "pairs"
        case voiceTag = "voice"
        case wrongSentence = "wrong"
        case readingLines = "lines"
    }
}

@Observable
final class CourseStore {
    static let shared = CourseStore()

    let course: Course
    private(set) var done: Set<String>

    private init() {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        let fileURL = Bundle.main.url(forResource: "course.\(language)", withExtension: "json")
            ?? Bundle.main.url(forResource: "course", withExtension: "json")
        do {
            guard let fileURL else { throw CocoaError(.fileNoSuchFile) }
            course = try JSONDecoder().decode(Course.self, from: Data(contentsOf: fileURL))
        } catch {
            #if DEBUG
            print("Course failed to load:", error)
            #endif
            course = Course(units: [])
        }
        done = Set(UserDefaults.standard.stringArray(forKey: "lessonsDone") ?? [])
    }

    func markDone(_ lesson: Lesson) {
        done.insert(lesson.id)
        UserDefaults.standard.set(Array(done), forKey: "lessonsDone")
    }

    func isDone(_ lesson: Lesson) -> Bool {
        done.contains(lesson.id)
    }
}

extension CourseStore {
    private static let optionalReadingUnitsKey = "optionalBonusUnits"
    private static let migratedToV2Key = "courseV2Migrated"

    private var unitsWithOptionalReading: Set<Int> {
        Set(UserDefaults.standard.array(forKey: Self.optionalReadingUnitsKey) as? [Int] ?? [])
    }

    func migrateToV2() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.migratedToV2Key) else { return }
        var finishedBeforeUpdate: Set<Int> = []
        for unit in course.units {
            let originalLessons = unit.lessons.filter { !$0.isReadingLesson }
            if !originalLessons.isEmpty, originalLessons.allSatisfy(isDone) {
                finishedBeforeUpdate.insert(unit.id)
            }
        }
        defaults.set(Array(finishedBeforeUpdate), forKey: Self.optionalReadingUnitsKey)
        defaults.set(true, forKey: Self.migratedToV2Key)
    }

    func isOptional(_ lesson: Lesson, in unit: CourseUnit) -> Bool {
        lesson.isReadingLesson && unitsWithOptionalReading.contains(unit.id)
    }

    func isComplete(_ unit: CourseUnit) -> Bool {
        unit.lessons.allSatisfy { isDone($0) || isOptional($0, in: unit) }
    }
}
