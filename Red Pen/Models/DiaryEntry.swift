//
//  DiaryEntry.swift
//  Red Pen
//

import Foundation
import SwiftData

@Model
final class DiaryEntry {
    var createdAt: Date = Date.now
    var text: String = ""
    var corrected: String = ""
    var notesJSON: String = ""

    init(text: String, corrected: String, notes: [DiaryNote]) {
        self.createdAt = .now
        self.text = text
        self.corrected = corrected
        self.notes = notes
    }

    var notes: [DiaryNote] {
        get {
            guard let data = notesJSON.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([DiaryNote].self, from: data) else { return [] }
            return decoded
        }
        set {
            let data = (try? JSONEncoder().encode(newValue)) ?? Data()
            notesJSON = String(data: data, encoding: .utf8) ?? ""
        }
    }

    var firstLine: String {
        text.split(separator: "\n").first.map(String.init) ?? text
    }
}

struct DiaryNote: Codable, Hashable {
    var original: String
    var corrected: String
    var why: String
}
