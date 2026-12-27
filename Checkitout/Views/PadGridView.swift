import SwiftUI
import SwiftData
import UIKit.UIGestureRecognizerSubclass

struct PadGridView: View {
    let sounds: [SoundData]
    let onTap: (Int) -> Void

    var body: some View {
        // A non-lazy Grid: lazy containers create cells on demand and fade
        // them in, which breaks the morph between layouts.
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(0..<4, id: \.self) { row in
                GridRow {
                    ForEach(pads[(row * 4)..<(row * 4 + 4)]) { pad in
                        PadButton(pad: pad,
                                  assignedName: sounds.first { $0.padNum == pad.slot }?.displayName) {
                            onTap(pad.slot)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        // Keep the whole grid square so all 16 pads fit within both the
        // available width and height. Pads are flexible rather than a fixed
        // size, so they track the square smoothly while it morphs.
        .aspectRatio(1, contentMode: .fit)
        #if DEBUG
        .tapBenchTwoFingerTarget()
        #endif
        .morphing(.pads)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PadButton: View {
    let pad: Pad
    let assignedName: String?
    let action: () -> Void

    @Environment(\.padsPlayOnTouchDown) private var playsOnTouchDown
    @Environment(\.padsTakeKeys) private var takesKeys
    @State private var keyPressCount = 0
    @State private var isLitByKey = false

    var body: some View {
        Group {
            if playsOnTouchDown {
                TouchDownPad(pad: pad, isLit: isLitByKey, action: action) { PadLabel(assignedName: assignedName) }
            } else {
                // Fires on release, so sliding off the pad cancels the press.
                Button(action: action) { PadLabel(assignedName: assignedName) }
                    .buttonStyle(PadButtonStyle(pad: pad, isLit: isLitByKey))
            }
        }
        // パッドの名前は縮めて収めているので、大きな文字の設定では長押しで拡大して読めるようにする
        .accessibilityShowsLargeContentViewer {
            if let assignedName {
                Text(verbatim: assignedName)
            } else {
                Text("未割り当て")
            }
        }
        // 音のないパッドは中身が空で名前が無くなるので、位置を名前にして音は値にする
        .accessibilityLabel(Text("パッド \(pad.slot + 1)"))
        .accessibilityValue(assignedName.map { Text(verbatim: $0) } ?? Text("未割り当て"))
        .accessibilityInputLabels(inputLabels)
        .accessibilityIdentifier("pad-\(pad.slot)")
        .background {
            if takesKeys {
                PadKeyButton(pad: pad) {
                    action()
                    keyPressCount += 1
                }
            }
        }
        // A shortcut reports only the press, so light the pad briefly.
        .task(id: keyPressCount) {
            guard keyPressCount > 0 else { return }
            isLitByKey = true
            do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
            isLitByKey = false
        }
    }

    /// 音声コントロールで「パッド 3 をタップ」とも音の名前でも押せるようにする
    private var inputLabels: [Text] {
        [Text("パッド \(pad.slot + 1)")] + (assignedName.map { [Text(verbatim: $0)] } ?? [])
    }
}

/// Holds the pad's key. Separate from the pad because `keyboardShortcut` needs a
/// `Button`, which the play-on-touch pad isn't. The title is what the system lists
/// while ⌘ is held.
private struct PadKeyButton: View {
    let pad: Pad
    let action: () -> Void

    var body: some View {
        Button("パッド \(pad.slot + 1)", action: action)
            .keyboardShortcut(KeyEquivalent(pad.key), modifiers: [])
            .buttonRepeatBehavior(.disabled)
            .opacity(0)
            .accessibilityHidden(true)
    }
}

private struct PadLabel: View {
    let assignedName: String?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let assignedName {
                    Text(assignedName)
                        .font(.brand(15, relativeTo: .subheadline))
                        // パッドの大きさは文字で変わらないので、長い名前や大きな文字では 1 行のまま縮めて収める
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .foregroundStyle(.white)
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
            }
    }
}

extension EnvironmentValues {
    /// Pads fire as soon as a finger touches them (the "play on touch"
    /// setting, play mode only) instead of on release.
    @Entry var padsPlayOnTouchDown = false
    /// Off while the record panel is up, so its name field gets the letters.
    @Entry var padsTakeKeys = true
}

/// A pad that fires the moment a finger lands on it. Each pad tracks its own
/// touch, so several pads can be hit at once. VoiceOver activates it like a
/// button.
private struct TouchDownPad<Content: View>: View {
    let pad: Pad
    let isLit: Bool
    let action: () -> Void
    @ViewBuilder let label: Content

    @State private var isPressed = false

    var body: some View {
        PadFace(pad: pad, isPressed: isPressed || isLit) { label }
            .contentShape(.rect)
            // A UIKit recognizer rather than `DragGesture(minimumDistance: 0)`,
            // which only reported the touch around the time the finger lifted.
            .gesture(TouchDownGesture(isPressed: $isPressed, onTouchDown: action))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

private struct TouchDownGesture: UIGestureRecognizerRepresentable {
    @Binding var isPressed: Bool
    let onTouchDown: () -> Void

    func makeUIGestureRecognizer(context: Context) -> TouchDownRecognizer {
        TouchDownRecognizer()
    }

    func handleUIGestureRecognizerAction(_ recognizer: TouchDownRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            isPressed = true
            onTouchDown()
        case .ended, .cancelled, .failed:
            isPressed = false
        default:
            break
        }
    }
}

/// Begins on the first touch (no movement or delay needed) and ends when the
/// last finger lifts.
private final class TouchDownRecognizer: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .possible { state = .began }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if numberOfTouches == touches.count { state = .ended }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .cancelled
    }
}

/// The pad image, swapped and shrunk while pressed. Shared by both pad kinds
/// so they look the same.
private struct PadFace<Content: View>: View {
    let pad: Pad
    let isPressed: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background(
                Image(isPressed ? pad.color.selectedImage : pad.color.image)
                    .resizable()
                    .scaledToFit()
            )
            .scaleEffect(isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.08), value: isPressed)
    }
}

private struct PadButtonStyle: ButtonStyle {
    let pad: Pad
    let isLit: Bool

    func makeBody(configuration: Configuration) -> some View {
        PadFace(pad: pad, isPressed: configuration.isPressed || isLit) { configuration.label }
    }
}
