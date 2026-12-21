// Intents Siri AI (27.3) may call as tools. Adding any tool stops Siri from
// using the App Shortcuts, so these cover both of them (play, record) plus
// editing the board. `DeleteSoundNowIntent` stays out: it skips the question.
// Conformance lives in gated extensions: `@available(iOS 27.3)` on the types
// would hide them from Shortcuts and Spotlight before 27.3, and the 27.2 SDK
// has no `ToolIntent` (AppIntents 301.2 is the 27.3 SDK).
import AppIntents

#if canImport(AppIntents, _version: 301.2)

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension PlaySoundIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension StartRecordingIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension AssignSoundToPadIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension DeleteSoundIntent: ToolIntent {}

#endif
