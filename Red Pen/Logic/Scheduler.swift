//
//  Scheduler.swift
//  Red Pen
//
//  Created by Daniel Aguila on 10/29/26.
//

import Foundation

enum Rating {
    case again, good, easy
}


protocol Reviewable: AnyObject {
    var dueDate: Date { get set }
    var intervalDays: Int { get set }
    var ease: Double { get set }
}

extension Correction: Reviewable {}
extension Word: Reviewable {}

enum Scheduler {
    static func apply(_ rating: Rating, to c: Correction) {
        schedule(rating, c)
    }

    static func apply(_ rating: Rating, to w: Word) {
        if rating == .again, w.intervalDays > 0 { w.lapses += 1 }
        if w.introducedAt == nil { w.introducedAt = .now }
        w.reviewCount += 1
        schedule(rating, w)
    }

    private static func schedule(_ rating: Rating, _ item: some Reviewable) {
        switch rating {
        case .again:
            item.intervalDays = 0
            item.ease = max(1.3, item.ease - 0.2)
        case .good:
            item.intervalDays = item.intervalDays == 0 ? 1 : max(item.intervalDays + 1, Int(Double(item.intervalDays) * item.ease))
        case .easy:
            item.intervalDays = item.intervalDays == 0 ? 3 : max(item.intervalDays + 2, Int(Double(item.intervalDays) * item.ease * 1.3))
            item.ease += 0.15
        }
        let nextReviewDay = Calendar.current.date(byAdding: .day, value: item.intervalDays, to: .now) ?? .now
        item.dueDate = item.intervalDays == 0 ? .now : Calendar.current.startOfDay(for: nextReviewDay)
    }
    
    static func isMastered(_ c: Correction) -> Bool {
        c.isLearned || c.intervalDays >= 7
    }

    static func wordQueue(_ words: [Word], all: [Word]? = nil, newPerDay: Int, maxReviews: Int) -> [Word] {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        let due = words.filter(\.isDue).sorted { $0.dueDate < $1.dueDate }
        let introducedToday = (all ?? words).filter { ($0.introducedAt ?? .distantPast) >= startOfDay }.count
        let newSlots = max(0, newPerDay - introducedToday)
        let fresh = words.filter(\.isNew).sorted { $0.createdAt < $1.createdAt }.prefix(newSlots)
        let reviews = maxReviews > 0 ? Array(due.prefix(maxReviews)) : due
        return reviews + fresh
    }
    
    static func order(_ due: [Correction], all: [Correction], smart: Bool) -> [Correction] {
        guard smart else { return due.sorted {$0.dueDate < $1.dueDate }}
        var weakness: [MistakeType: Double] = [:]
        
        for type in MistakeType.allCases {
            let ofType = all.filter { $0.type == type }
            guard !ofType.isEmpty else { continue }
            
            let mastered = Double(ofType.filter(isMastered).count) / Double(ofType.count)
            let avgEase = ofType.map(\.ease).reduce(0,+) / Double(ofType.count)
            weakness[type] = (1-mastered) + max(0,2.5-avgEase)
        }
        
        func score(_ c: Correction) -> Double {
            (weakness[c.type] ?? 0) + max(0, 2.5 - c.ease) + (c.intervalDays == 0 ? 0.5 : 0)
        }

        return due.sorted {
            let a = score($0), b = score($1)
            return a == b ? $0.dueDate < $1.dueDate : a > b
        }
    }
}
