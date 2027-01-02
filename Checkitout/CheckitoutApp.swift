import SwiftUI
import SwiftData
import AppIntents

@main
struct CheckitoutApp: App {
    let container: ModelContainer
    /// Shared with the intents: the same instance edits the board and asks for the record panel.
    let library: SoundLibraryService

    init() {
        do {
            if ScreenshotFixture.usesEphemeralStore || Self.isTapBench {
                container = try ModelContainer(
                    for: SoundData.self,
                    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                )
            } else {
                container = try ModelContainer(for: SoundData.self)
            }
        } catch {
            fatalError("SwiftData ModelContainer の生成に失敗しました: \(error)")
        }
        if ScreenshotFixture.isActive {
            ScreenshotFixture.seed(into: container.mainContext)
        }
        WhatsNew.prepareOnLaunch()
        ReviewPrompt.recordLaunch()
        TipJar.shared.startObservingTransactions()
        #if DEBUG
        if Self.isTapBench {
            TapLatencyProbe.seed(into: container.mainContext)
        }
        #endif
        // Registered synchronously here: a background intent can launch the
        // app process without ever showing a scene.
        // `dependency:` is an escaping, nonisolated autoclosure: pass locals built here.
        let container = container
        let player = SoundPlaybackService()
        let library = SoundLibraryService(container: container)
        self.library = library
        AppDependencyManager.shared.add(dependency: container)
        AppDependencyManager.shared.add(dependency: player)
        AppDependencyManager.shared.add(dependency: library)
    }

    /// The tap-latency bench (Debug only) runs on its own in-memory board.
    private static var isTapBench: Bool {
        #if DEBUG
        TapLatencyProbe.isActive
        #else
        false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .whatsNewOnUpdate()
                .requestsAgeRangeWhereRequired()
        }
        .modelContainer(container)
    }
}

enum SettingsKey {
    /// Pads play the moment a finger touches them instead of on release.
    /// Off by default: on release, sliding off a pad cancels the press.
    static let playOnTouchDown = "playOnTouchDown"
}

enum Mode {
    case play
    case edit
    case record
}

extension Font {
    /// The app's brand font (registered via `UIAppFonts` in Info.plist).
    /// `.custom(_:size:)` も body 基準で伸びるので、伸び方を揃えるため文字のスタイルを必ず渡す
    static func brand(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom(brandFontName, size: size, relativeTo: style)
    }

    /// Corporate Logo には簡体字が入っていない（「调」「开」など）。無い字だけ別の書体で出て太さがそろわないので、簡体字の画面は全部 PingFang にする
    private static let brandFontName =
        Bundle.main.preferredLocalizations.first == "zh-Hans" ? "PingFangSC-Semibold" : "Corporate-Logo-Bold"
}
