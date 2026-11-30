//
//  Word.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//

import Foundation
import SwiftData

enum WordSource: String, Codable, CaseIterable {
    case lesson, mine, deck
}

@Model
final class Word {
    var korean: String = ""
    var meaning: String = ""
    var example: String = ""
    var exampleMeaning: String = ""
    var partOfSpeechRaw: String = ""
    var sourceRaw: String = WordSource.mine.rawValue
    var lessonID: String = ""
    var createdAt: Date = Date.now
    var folder: Folder?
    var introducedAt: Date? = nil
    var dueDate: Date = Date.now
    var intervalDays: Int = 0
    var ease: Double = 2.5
    var reviewCount: Int = 0
    var lapses: Int = 0

    var source: WordSource {
        get { WordSource(rawValue: sourceRaw) ?? .mine }
        set { sourceRaw = newValue.rawValue }
    }

    init(korean: String, meaning: String, source: WordSource = .mine, lessonID: String = "") {
        self.korean = korean
        self.meaning = meaning
        self.sourceRaw = source.rawValue
        self.lessonID = lessonID
    }
}

extension Word {
    var isNew: Bool { introducedAt == nil }
    var isLearned: Bool { intervalDays >= 7 }
    var isDue: Bool { !isNew && dueDate <= .now }
}
