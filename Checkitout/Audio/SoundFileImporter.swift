// Copies a sound file in as a WAV, the format recordings use, so an imported sound plays
// and shares the same way as a recorded one.

import AVFoundation

enum SoundFileImporter {
    /// Returns the storage key of the copy in Documents.
    static func importFile(at source: URL) throws -> String {
        let isScoped = source.startAccessingSecurityScopedResource()
        defer { if isScoped { source.stopAccessingSecurityScopedResource() } }

        let key = "\(UUID().uuidString).wav"
        let destination = SoundData.recordingURL(storageKey: key)
        do {
            try convertToWAV(source, at: destination)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
        return key
    }

    private static func convertToWAV(_ source: URL, at destination: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let output = try AVAudioFile(
            forWriting: destination,
            settings: AVAudioFile.wavSettings(sampleRate: format.sampleRate, channels: format.channelCount),
            commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 65_536) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        while input.framePosition < input.length {
            try input.read(into: buffer)
            guard buffer.frameLength > 0 else { break }
            try output.write(from: buffer)
        }
        guard output.length > 0 else { throw CocoaError(.fileReadCorruptFile) }
        // Writes the final header now; the sound can be exported as soon as this returns.
        output.close()
    }
}

extension AVAudioFile {
    static func wavSettings(sampleRate: Double, channels: AVAudioChannelCount) -> [String: Any] {
        [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: Int(channels),
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
        ]
    }
}
