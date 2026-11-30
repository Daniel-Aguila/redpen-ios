//
//  Folder.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/4/26.
//

import Foundation
import SwiftData

@Model
final class Folder {
    var name: String = ""
    var emoji: String = "📁"
    var key: String = ""
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify, inverse: \Correction.folder)
    var corrections: [Correction]? = []
    
    @Relationship(deleteRule: .nullify, inverse: \Word.folder)
    var words: [Word]? = []

    init(name: String, emoji: String = "📁") {
        self.name = name
        self.emoji = emoji
    }
}


extension Folder {
    var hasWords: Bool { !(words ?? []).isEmpty }
    var hasCorrections: Bool { !(corrections ?? []).isEmpty }
    var showsInMistakes: Bool { hasCorrections || !hasWords }
    var showsInWords: Bool { hasWords || !hasCorrections }
}
