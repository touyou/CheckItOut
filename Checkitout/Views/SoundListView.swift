import SwiftUI
import SwiftData

struct SoundListView: View {
    let sounds: [SoundData]
    let mode: Mode
    @Binding var selectedID: PersistentIdentifier?
    let requestDelete: (SoundData) -> Void

    var body: some View {
        List(selection: $selectedID) {
            ForEach(sounds) { sound in
                SoundRow(sound: sound)
                    .tag(sound.persistentModelID)
                    .listRowBackground(Color.black.opacity(0.25))
                    .swipeActions {
                        Button("削除", role: .destructive) { requestDelete(sound) }
                        if !sound.isBundle {
                            SoundShareLink(sound: sound).tint(.blue)
                        }
                    }
                    // With a mouse there is no swipe; right-click gets the same menu as a long press.
                    .contextMenu {
                        if !sound.isBundle { SoundShareLink(sound: sound) }
                    }
            }
        }
        .scrollContentBackground(.hidden)
        // The grouped list's default top inset left an empty band above the first row.
        .contentMargins(.top, 8, for: .scrollContent)
        .accessibilityIdentifier("soundList")
        .environment(\.editMode, .constant(mode == .edit ? .active : .inactive))
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }
}

private struct SoundShareLink: View {
    let sound: SoundData

    var body: some View {
        ShareLink(item: SoundEntity(sound), preview: SharePreview(sound.displayName))
    }
}

struct SoundRow: View {
    let sound: SoundData

    var body: some View {
        HStack {
            Text(sound.displayName)
                .font(.brand(15, relativeTo: .body))
                .foregroundStyle(.white)
            Spacer()
            Text(sound.padNum >= 0 ? "PAD \(sound.padNum + 1)" : "NONE")
                .font(.brand(13, relativeTo: .subheadline))
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}
