// Adding, assigning and deleting sounds. The record panel, the file picker, the
// edit-mode pads, the delete alert and the intents all go through here, so Siri
// and the screen change the board the same way.

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class SoundLibraryService {
    private let container: ModelContainer
    /// A recording requested by an intent; the soundboard opens the record panel and clears it.
    var isRecordingRequested = false
    /// An import that failed; the soundboard shows it and clears it.
    var errorMessage: String?

    init(container: ModelContainer) {
        self.container = container
    }

    private var context: ModelContext { container.mainContext }

    func sound(storageKey: String) throws -> SoundData {
        let descriptor = FetchDescriptor<SoundData>(predicate: #Predicate { $0.storageKey == storageKey })
        guard let sound = try context.fetch(descriptor).first else {
            throw SoundLibraryError.notFound
        }
        return sound
    }

    /// Adds the file behind `storageKey` as a new sound, last in the list and on no pad.
    /// The file stays if that fails: for a recording it is the only copy.
    @discardableResult
    func add(storageKey: String, named name: String) throws -> SoundData {
        do {
            let last = try context.fetch(FetchDescriptor<SoundData>()).map(\.sortIndex).max() ?? 0
            let sound = SoundData(storageKey: storageKey, isBundle: false, displayName: name, sortIndex: last + 1)
            context.insert(sound)
            try context.save()
            return sound
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Same as `add`, for a file made by `SoundFileImporter`. That one is deleted if
    /// adding fails, since the person still has the original.
    @discardableResult
    func addImported(storageKey: String, named name: String) throws -> SoundData {
        do {
            return try add(storageKey: storageKey, named: name)
        } catch {
            try? FileManager.default.removeItem(at: SoundData.recordingURL(storageKey: storageKey))
            throw error
        }
    }

    /// Imports files picked on screen, each named after its file.
    func importSounds(from files: [URL]) async {
        var failed: [String] = []
        for file in files {
            do {
                // Decoding a long file takes a while, so keep it off the main thread.
                let key = try await Task.detached { try SoundFileImporter.importFile(at: file) }.value
                try addImported(storageKey: key, named: file.deletingPathExtension().lastPathComponent)
            } catch {
                failed.append(file.lastPathComponent)
            }
        }
        if !failed.isEmpty {
            let names = failed.formatted(.list(type: .and))
            errorMessage = String(localized: SoundLibraryError.unreadableFile(names).localizedStringResource)
        }
    }

    /// Puts `sound` on `slot` (0-based), freeing whatever was there.
    func assign(_ sound: SoundData, toSlot slot: Int) throws {
        guard (0..<16).contains(slot) else { throw SoundLibraryError.invalidPad }
        let all = try context.fetch(FetchDescriptor<SoundData>())
        for occupant in all where occupant.padNum == slot && occupant !== sound {
            occupant.padNum = -1
        }
        sound.padNum = slot
        try context.save()
    }

    /// Deletes the sound and, for a recording, its file so it doesn't orphan.
    func delete(_ sound: SoundData) throws {
        if !sound.isBundle, let url = sound.resolvedURL {
            try? FileManager.default.removeItem(at: url)
        }
        context.delete(sound)
        try context.save()
    }
}

enum SoundLibraryError: Error, CustomLocalizedStringResourceConvertible {
    case notFound
    case invalidPad
    case unreadableFile(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notFound: "サウンドが見つかりません。削除された可能性があります。"
        case .invalidPad: "パッドの番号は 1 から 16 で指定してください。"
        case .unreadableFile(let name): "「\(name)」を取り込めませんでした。音声ファイルとして開けるか確認してください。"
        }
    }
}
