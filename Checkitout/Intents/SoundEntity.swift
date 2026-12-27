// A soundboard sound as the system sees it, so Siri and Shortcuts can name
// the sound to play. Backed by `SoundData`; the id is its `storageKey`.

import AppIntents
import CoreTransferable
import SwiftData
import UniformTypeIdentifiers

struct SoundEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "サウンド"
    static let defaultQuery = SoundEntityQuery()

    let id: String
    @Property(title: "サウンド名")
    var name: String
    /// Assigned pad number (1–16), or nil when the sound is not on a pad.
    @Property(title: "パッド")
    var pad: Int?
    /// True for sounds the person recorded or imported, false for the bundled ones.
    @Property(title: "自分で足した音")
    var isRecording: Bool

    var displayRepresentation: DisplayRepresentation {
        if let pad {
            // `"\(…)"` rather than `LocalizedStringResource(stringLiteral:)`:
            // a user-chosen name must not become a localization key.
            DisplayRepresentation(title: "\(name)", subtitle: "PAD \(pad)")
        } else {
            DisplayRepresentation(title: "\(name)")
        }
    }

    init(_ sound: SoundData) {
        id = sound.storageKey
        name = sound.displayName
        pad = (0..<16).contains(sound.padNum) ? sound.padNum + 1 : nil
        isRecording = !sound.isBundle
    }
}

/// The sound's WAV, for the share sheet and for Shortcuts actions that take a file.
/// The bundled sounds stay in the app.
extension SoundEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .wav) { (sound: SoundEntity) in
            // The copy is made for this one export, so the receiver may take it as is.
            try SentTransferredFile(sound.makeNamedCopy(), allowAccessingOriginalFile: true)
        }
        .exportingCondition { $0.isRecording }
    }

    /// Save to Files names the file after the one it is handed and ignores
    /// `suggestedFileName`, so hand over a copy that carries the sound's name.
    /// Each export gets its own folder: the share sheet can ask more than once at a time.
    private func makeNamedCopy() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // File names are limited in bytes, and one emoji can take 25 of them.
        var title = name.replacing("/", with: "-")
        while title.utf8.count > 200 { title.removeLast() }
        let copy = folder.appending(path: "\(title).wav")
        try FileManager.default.copyItem(at: SoundData.recordingURL(storageKey: id), to: copy)
        return copy
    }
}

struct SoundEntityQuery: EntityStringQuery {
    @Dependency private var container: ModelContainer

    @MainActor
    func entities(for identifiers: [SoundEntity.ID]) async throws -> [SoundEntity] {
        let keys = Set(identifiers)
        return try allSounds().filter { keys.contains($0.storageKey) }.map(SoundEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [SoundEntity] {
        try allSounds()
            .filter { $0.displayName.localizedStandardContains(string) }
            .map(SoundEntity.init)
    }

    /// Sounds on a pad come first, in pad order: those are the ones people
    /// actually play, and Siri matches spoken names against this list.
    @MainActor
    func suggestedEntities() async throws -> [SoundEntity] {
        try allSounds()
            .sorted { lhs, rhs in
                let l = (0..<16).contains(lhs.padNum) ? lhs.padNum : Int.max
                let r = (0..<16).contains(rhs.padNum) ? rhs.padNum : Int.max
                return l == r ? lhs.sortIndex < rhs.sortIndex : l < r
            }
            .map(SoundEntity.init)
    }

    @MainActor
    private func allSounds() throws -> [SoundData] {
        try container.mainContext.fetch(FetchDescriptor<SoundData>(sortBy: [SortDescriptor(\.sortIndex)]))
    }
}
