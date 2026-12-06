//
//  RecordPanelView.swift
//  Checkitout
//
//  The recording panel: live waveform, transport controls, title field, and
//  save. Presented as a sheet while in record mode.
//

import SwiftUI

struct RecordPanelView: View {
    @Bindable var recorder: Recorder
    let onSave: (String) -> Void
    let onClose: () -> Void

    @State private var title = ScreenshotFixture.isActive ? ScreenshotFixture.recordingTitle : ""
    @FocusState private var titleFocused: Bool

    static let panelPadding: CGFloat = 20

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                WaveformView(samples: recorder.waveformSamples)
                    .frame(height: 96)
                    .clipShape(.rect(cornerRadius: 12))
                    .accessibilityIdentifier("waveform")

                TextField("名前", text: $title)
                    .font(.brand(16))
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
                    .submitLabel(.done)
                    .onSubmit { titleFocused = false }

                GlassEffectContainer(spacing: 12) {
                    // Narrow windows (e.g. the iPhone Duo cover display) can't
                    // fit the titled buttons on one line; fall back to
                    // icon-only rather than letting the titles wrap mid-word.
                    ViewThatFits(in: .horizontal) {
                        TransportButtons(recorder: recorder)
                        TransportButtons(recorder: recorder)
                            .labelStyle(.iconOnly)
                            .controlSize(.large)
                    }
                }

                EffectPicker(recorder: recorder)
            }
            .padding(Self.panelPadding)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .navigationTitle("録音")
            .navigationBarTitleDisplayMode(.inline)
            // Close and save live in the system toolbar (not in the panel
            // body) so iPhone Duo can move them to its vertical bar. Both
            // carry a title for the overflow menu and for VoiceOver.
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる", systemImage: "xmark", role: .close) {
                        onClose()
                    }
                }
                ToolbarItem(placement: savePlacement) {
                    Button("保存", systemImage: "square.and.arrow.down", role: .confirm) {
                        onSave(title)
                    }
                    .disabled(recorder.isRecording || !recorder.hasRecording)
                }
            }
        }
    }

    /// Save is the panel's prominent action: keep it pinned where available.
    private var savePlacement: ToolbarItemPlacement {
        if #available(iOS 27.0, *) {
            .topBarPinnedTrailing
        } else {
            .confirmationAction
        }
    }
}

// MARK: - Transport buttons

private struct TransportButtons: View {
    let recorder: Recorder

    /// Only the next step is prominent: record first, stop while recording, then listen back.
    private var nextStep: String {
        if recorder.isRecording { "STOP" } else if recorder.hasRecording { "PLAY" } else { "REC" }
    }

    var body: some View {
        HStack(spacing: 12) {
            TransportButton(label: "REC", symbol: "record.circle", tint: .red,
                            isProminent: nextStep == "REC",
                            disabled: recorder.isRecording) {
                recorder.startRecording()
            }
            TransportButton(label: "STOP", symbol: "stop.fill",
                            isProminent: nextStep == "STOP",
                            disabled: !recorder.isRecording) {
                recorder.stopRecording()
            }
            TransportButton(label: "PLAY", symbol: "play.fill",
                            isProminent: nextStep == "PLAY",
                            disabled: recorder.isRecording || !recorder.hasRecording) {
                recorder.playPreview()
            }
        }
    }
}

// MARK: - Effect picker

/// Picking an effect plays the take with it, so the choice is heard right away.
private struct EffectPicker: View {
    let recorder: Recorder
    private let edge = RecordPanelView.panelPadding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("エフェクト")
                .font(.brand(13))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(VoiceEffect.allCases) { effect in
                            EffectButton(effect: effect,
                                         isSelected: recorder.effect == effect,
                                         disabled: recorder.isRecording || !recorder.hasRecording) {
                                recorder.effect = effect
                                recorder.playPreview()
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            // Horizontal margins put the first button back in line with the
            // label; vertical ones leave room for the glass to render unclipped.
            .contentMargins(.horizontal, edge, for: .scrollContent)
            .contentMargins(.vertical, 6, for: .scrollContent)
            // Where the sheet is wider than the panel (iPad) the row ends
            // mid-sheet; fade both ends so the cut reads as "more to scroll".
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: edge)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: edge)
                }
            }
            // Run the row out through the panel's padding so it ends at the
            // sheet edge instead of being cut short inside the panel.
            .padding(.horizontal, -edge)
            .padding(.vertical, -6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("effectPicker")
    }
}

private struct EffectButton: View {
    let effect: VoiceEffect
    let isSelected: Bool
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(effect.title, systemImage: effect.symbol)
                .font(.brand(14))
                .lineLimit(1)
        }
        .buttonStyle(.glass)
        .tint(isSelected ? .orange : nil)
        .disabled(disabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Transport button

struct TransportButton: View {
    let label: String
    let symbol: String
    var tint: Color? = nil
    var isProminent = false
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        if isProminent {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.glass)
        }
    }

    private var button: some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.brand(14))
                .lineLimit(1)
        }
        .tint(tint)
        .disabled(disabled)
    }
}

// MARK: - Waveform

/// Renders the rolling amplitude samples as a centered, mirrored waveform,
/// reproducing the look of the previous EZAudioPlot.
struct WaveformView: View {
    let samples: [Float]

    var body: some View {
        Canvas { context, size in
            let mid = size.height / 2
            let count = max(samples.count, 1)
            let step = size.width / CGFloat(count)

            var path = Path()
            for (index, sample) in samples.enumerated() {
                let x = CGFloat(index) * step
                let amp = CGFloat(sample) * mid
                path.move(to: CGPoint(x: x, y: mid - amp))
                path.addLine(to: CGPoint(x: x, y: mid + amp))
            }
            context.stroke(path,
                           with: .color(.black),
                           style: StrokeStyle(lineWidth: max(step, 1), lineCap: .round))
        }
        .background(Color(red: 99 / 255, green: 102 / 255, blue: 104 / 255))
    }
}
