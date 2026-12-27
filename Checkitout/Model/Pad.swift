import Foundation

enum PadColor {
    case red, yellow, green, blue

    var image: String {
        switch self {
        case .red: "Redpad"
        case .yellow: "Yellowpad"
        case .green: "Greenpad"
        case .blue: "Bluepad"
        }
    }

    var selectedImage: String {
        switch self {
        case .red: "SelectedRedpad"
        case .yellow: "SelectedYellowpad"
        case .green: "SelectedGreenpad"
        case .blue: "SelectedBluepad"
        }
    }
}

struct Pad: Identifiable {
    let id: Int      // display position 0...15
    let slot: Int    // assignment index (preserves the original button tags)
    let color: PadColor
    let key: Character
}

/// The 16 pads in display order, using a natural slot mapping (PAD01→slot 0 …
/// PAD16→slot 15) so a sound's pad label matches its on-screen position.
/// (The original storyboard used quirky tags where PAD16 was 0; legacy data is
/// remapped to this scheme during migration — see RealmMigrationReader.)
let pads: [Pad] = {
    let colors: [PadColor] = [.red, .yellow, .green, .blue]
    // The left block of a keyboard, so the keys sit in the same 4 × 4 shape.
    let keys = Array("1234qwerasdfzxcv")
    return (0..<16).map { i in
        Pad(id: i, slot: i, color: colors[i / 4], key: keys[i])
    }
}()
