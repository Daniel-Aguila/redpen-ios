//
//  Speaker.swift
//  Red Pen
//
//  Created by Daniel Aguila on 10/30/26.
//

import AVFoundation

enum KoreanVoice: String, CaseIterable, Identifiable {
    case f1, f2, m1, m2

    static let storageKey = "koreanVoice"
    static let sampleLine = "안녕하세요"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .f1: "지아"
        case .f2: "서연"
        case .m1: "민준"
        case .m2: "도윤"
        }
    }

    var isFemale: Bool { self == .f1 || self == .f2 }

    static var current: KoreanVoice {
        KoreanVoice(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .f1
    }
}

final class Speaker: @unchecked Sendable {
    static let shared = Speaker()

    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var clips: [String: [String: String]]?
    private lazy var bestDeviceVoice: AVSpeechSynthesisVoice? = Self.findBestDeviceVoice()
    private let audioQueue = DispatchQueue(label: "gochimi.speaker.audio", qos: .userInitiated)
    private var sessionIsActive = false
    private var pendingRequest = 0

    private init() {
        audioQueue.async {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        }
        DispatchQueue.global(qos: .utility).async { [self] in
            let loadedClips = Self.loadClips()
            DispatchQueue.main.async { [self] in
                if clips == nil { clips = loadedClips }
            }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.sessionIsActive = false
        }
    }

    func warmUp() {}

    func speak(_ text: String, voiceTag: String? = nil, language: String = "ko-KR") {
        stop()
        whenSessionIsActive { [self] in
            if language == "ko-KR", playClip(for: text, voiceTag: voiceTag) { return }
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = language == "ko-KR" ? bestDeviceVoice : AVSpeechSynthesisVoice(language: language)
            utterance.rate = 0.45
            synthesizer.speak(utterance)
        }
    }

    func stop() {
        pendingRequest += 1
        player?.stop()
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }

    private func whenSessionIsActive(_ action: @escaping () -> Void) {
        if sessionIsActive {
            action()
            return
        }
        pendingRequest += 1
        let thisRequest = pendingRequest
        audioQueue.async { [self] in
            try? AVAudioSession.sharedInstance().setActive(true)
            DispatchQueue.main.async { [self] in
                sessionIsActive = true
                guard thisRequest == pendingRequest else { return }
                action()
            }
        }
    }

    private func playClip(for text: String, voiceTag: String?) -> Bool {
        if clips == nil { clips = Self.loadClips() }
        let key = "\(voiceTag ?? "")|\(text.trimmingCharacters(in: .whitespaces))"
        guard let fileName = clips?[KoreanVoice.current.rawValue]?[key],
              let url = Self.audioURL(fileName),
              let newPlayer = try? AVAudioPlayer(contentsOf: url) else { return false }
        player = newPlayer
        newPlayer.prepareToPlay()
        newPlayer.play()
        return true
    }

    private static func audioURL(_ fileName: String) -> URL? {
        let name = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        return Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Audio")
            ?? Bundle.main.url(forResource: name, withExtension: ext)
    }

    private static func loadClips() -> [String: [String: String]] {
        guard let url = audioURL("audio.json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data)
        else { return [:] }
        return decoded
    }

    private static func findBestDeviceVoice() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "ko-KR" }
            .max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "ko-KR")
    }
}
