//
//  KoreanDictionary.swift
//  Red Pen
//
//  Created by Daniel Aguila on 11/29/26.
//
//
//  KoreanDictionary.swift
//  Red Pen
//

import Foundation
import StoreKit

struct DictionaryResult: Codable {
    struct Sense: Codable, Hashable {
        let koreanDefinition: String
        let translatedWord: String
        let translatedDefinition: String

        enum CodingKeys: String, CodingKey {
            case koreanDefinition = "definition"
            case translatedWord = "word"
            case translatedDefinition = "meaning"
        }
    }

    struct Entry: Codable, Hashable, Identifiable {
        let word: String
        let partOfSpeech: String
        let level: String
        let pronunciation: String
        let webLink: String
        let examples: [String]
        let senses: [Sense]

        var id: String { webLink.isEmpty ? "\(word)|\(partOfSpeech)|\(level)" : webLink }

        enum CodingKeys: String, CodingKey {
            case word, pronunciation, examples, senses
            case partOfSpeech = "pos"
            case level = "grade"
            case webLink = "link"
        }
    }

    let found: Bool
    let languageCode: String
    let entries: [Entry]
    let source: String

    enum CodingKeys: String, CodingKey {
        case found, entries, source
        case languageCode = "lang"
    }
}

@MainActor
enum KoreanDictionary {
    enum LookupError: LocalizedError {
        case notPlus, dailyLimit, failed

        var errorDescription: String? {
            switch self {
            case .notPlus: String(localized: "The dictionary needs an active Plus plan.")
            case .dailyLimit: String(localized: "That's a lot of new words for one day. Try again tomorrow.")
            case .failed: String(localized: "Couldn't reach the dictionary. Check your connection and try again.")
            }
        }
    }

    private struct RequestBody: Encodable {
        let purchaseProof: String
        let word: String
        let languageCode: String

        enum CodingKeys: String, CodingKey {
            case purchaseProof = "transaction"
            case word = "q"
            case languageCode = "lang"
        }
    }

    private static var endpoint: URL {
        #if DEBUG && targetEnvironment(simulator)
        return URL(string: "http://localhost:8787/dict")!
        #else
        return GochiAI.endpoint.appending(path: "dict")
        #endif
    }

    static func lookup(_ word: String) async throws -> DictionaryResult {
        let languageCode = GochiAI.languageCode
        if let savedResult = loadSaved(word, languageCode: languageCode) { return savedResult }

        guard let purchaseProof = await currentPurchaseProof() else { throw LookupError.notPlus }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 20
        request.httpBody = try JSONEncoder().encode(
            RequestBody(purchaseProof: purchaseProof, word: word, languageCode: languageCode)
        )

        let responseData: Data
        let response: URLResponse
        do {
            (responseData, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw LookupError.failed
        }

        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        #if DEBUG
        print("Dictionary", statusCode, String(data: responseData, encoding: .utf8)?.prefix(200) ?? "")
        #endif

        switch statusCode {
        case 200: break
        case 403: throw LookupError.notPlus
        case 429: throw LookupError.dailyLimit
        default: throw LookupError.failed
        }

        guard let result = try? JSONDecoder().decode(DictionaryResult.self, from: responseData) else {
            throw LookupError.failed
        }
        if result.found {
            save(responseData, word, languageCode: languageCode)
        }
        return result
    }

    private static func currentPurchaseProof() async -> String? {
        for await verification in Transaction.currentEntitlements {
            guard case .verified(let transaction) = verification, transaction.revocationDate == nil else { continue }
            let isPlusOrPro = ProStore.plusIDs.contains(transaction.productID)
                || ProStore.proIDs.contains(transaction.productID)
            if isPlusOrPro {
                return verification.jwsRepresentation
            }
        }
        return nil
    }

    private static func savedFileURL(_ word: String, languageCode: String) -> URL {
        let safeFileName = word.replacingOccurrences(of: "/", with: "_")
        return URL.applicationSupportDirectory
            .appending(path: "Dictionary", directoryHint: .isDirectory)
            .appending(path: "\(languageCode)-\(safeFileName).json")
    }

    private static func loadSaved(_ word: String, languageCode: String) -> DictionaryResult? {
        guard let savedData = try? Data(contentsOf: savedFileURL(word, languageCode: languageCode)) else { return nil }
        return try? JSONDecoder().decode(DictionaryResult.self, from: savedData)
    }

    private static func save(_ responseData: Data, _ word: String, languageCode: String) {
        let fileURL = savedFileURL(word, languageCode: languageCode)
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? responseData.write(to: fileURL, options: .atomic)
    }
}
