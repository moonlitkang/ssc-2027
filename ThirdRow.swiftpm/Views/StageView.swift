import SwiftUI

/// One row of the room, and the only mechanic in the piece.
///
/// The way out is withheld until the player has actually looked, and the price
/// is paid in seconds of squinting rather than in taps: 1.5 seconds in the
/// third row, thirteen in the last. Tapping faster changes nothing, which is
/// the point — the last row is supposed to cost you something before it lets
/// you give up and ask a person.
struct StageView: View {
    @ObservedObject var eye: EyeState
    let act: Act

    /// Capture only: open the act already squinting for this many seconds, so
    /// the squinted frame exists without a finger on the glass.
    var startsSquinting: Double?

    let onNext: () -> Void

    @ObservedObject private var l10n = L10n.shared

    @State private var captionVisible = false
    @State private var soundOn = true
    @State private var lateLine: String?
    @State private var revealed = 0
    @State private var canLeave = false

    /// squintedSeconds is cumulative across the whole run, so each act measures
    /// from where it started.
    @State private var baseline: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            Text(l10n.t(act.caption))
                .font(TypeScale.font(.body, .medium))
                .foregroundColor(AppTheme.inkSoft)
                .multilineTextAlignment(.center)
                .opacity(captionVisible ? 1 : 0)
                .padding(.top, 24)
                .padding(.bottom, 18)

            ClassroomScene(act: act, defocus: eye.defocus)
                // The pinhole.
                //
                // A narrowed pupil does two things and this piece had only ever
                // modelled one of them: it shrinks the blur disc, which is in
                // `Optics`, and it cuts the light, which is not, because light
                // level is not part of a defocus model. The eye that has just
                // held a squint for eight seconds is measurably dimmer at the
                // edges, and that is half of why it hurts.
                //
                // The other half of squinting — the lids closing over the top
                // and bottom of vision — is deliberately not drawn. It is what
                // really happens and it would cover the board, which is the one
                // thing the gesture exists to reveal. When the literal detail
                // fights the mechanic, the mechanic wins; the darkness carries
                // it instead.
                //
                // Both terms ride `sustain` so they fade as the relief does:
                // a squint that has stopped working should stop looking like
                // one, or the picture and the model disagree.
                .brightness(-0.055 * eye.squint * eye.sustain)
                .contrast(1.0 + 0.10 * eye.squint * eye.sustain)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            // onChanged fires many times per press; only the
                            // first one is an actual intake of breath.
                            if !eye.isHolding { SoundPlayer.shared.breathe(inhaling: true) }
                            eye.beginSquint()
                        }
                        .onEnded { _ in
                            eye.endSquint()
                            SoundPlayer.shared.breathe(inhaling: false)
                            SoundPlayer.shared.stopStrain()
                            updateProgress()
                        }
                )
                // The whole mechanic is a press-and-hold on a picture. VoiceOver
                // cannot press and hold, and it cannot see the picture either,
                // so without this the piece is a blank rectangle with a strain
                // meter attached. A double-tap squints for as long as the act
                // needs, which is the same outcome by a different gesture.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(l10n.t("The board, six metres away. You cannot read it from here."))
                .accessibilityValue(l10n.t(lateLine ?? act.hint))
                .accessibilityHint(l10n.t("Double-tap to squint for as long as it helps."))
                .accessibilityAddTraits(.isImage)
                .accessibilityAction {
                    SoundPlayer.shared.breathe(inhaling: true)
                    // The ordinary gesture, not the capture shortcut: the
                    // capture path freezes the clock so a screenshot does not
                    // drift, and a frozen clock would leave a VoiceOver user
                    // with a strain meter that never moves again.
                    eye.beginSquint()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        eye.endSquint()
                        SoundPlayer.shared.breathe(inhaling: false)
                        SoundPlayer.shared.stopStrain()
                        updateProgress()
                    }
                }

            VStack(spacing: 7) {
                StrainBar(value: eye.strain)
                    .frame(height: 12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(l10n.t("Eye strain"))
                .accessibilityValue("\(Int(eye.strain * 100))%")

                HStack {
                    Text(l10n.t("Eye strain"))
                        .font(TypeScale.font(.micro))
                        .foregroundColor(AppTheme.inkSoft)

                    Spacer()

                    Button(action: toggleSound) {
                        Image(systemName: soundOn ? "speaker.wave.2" : "speaker.slash")
                            .font(TypeScale.font(.micro, .semibold))
                            .foregroundColor(AppTheme.inkSoft)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    // An SF Symbol in a button reads as "button" and nothing
                    // else. The icon is the only thing on this screen a
                    // screen reader cannot infer, because it is the only
                    // control whose label is a picture.
                    .accessibilityLabel(l10n.t(soundOn ? "Sound on" : "Sound off"))

                    Text(l10n.rowLabel(act.row))
                        .font(TypeScale.font(.micro, .regular, .monospaced))
                        .foregroundColor(AppTheme.inkSoft)
                }
            }
            .padding(.top, 20)

            // Fixed height on purpose: the late lines are longer than the hint,
            // and the scene above must not jump when one replaces the other.
            Text(l10n.t(lateLine ?? act.hint))
                .font(TypeScale.font(.micro))
                .foregroundColor(AppTheme.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(minHeight: 46, alignment: .top)
                .padding(.top, 12)
                .padding(.horizontal, 8)

            // Kept in the layout from the start so nothing shifts when it fades in.
            Button {
                eye.endSquint()
                SoundPlayer.shared.stopStrain()
                SoundPlayer.shared.thud()
                onNext()
            } label: {
                Text(l10n.t(act.advance))
                    .font(TypeScale.font(.body, .semibold))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .frame(maxWidth: 380)
                    .background(AppTheme.ink)
                    .foregroundColor(AppTheme.paper)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .opacity(canLeave ? 1 : 0)
            .disabled(!canLeave)
            .padding(.top, 10)
            .padding(.bottom, 26)
        }
        .padding(.horizontal, 34)
        .onAppear {
            // Reset here rather than in the parent: this runs before the capture
            // beat below, whereas a parent's onAppear runs after the child's and
            // would undo the frozen frame the capture just set up.
            eye.reset(act: act)
            captionVisible = false
            lateLine = nil
            revealed = 0
            canLeave = act.requiredSquint <= 0
            baseline = eye.squintedSeconds
            withAnimation(.easeIn(duration: 0.45)) { captionVisible = true }

            if let startsSquinting {
                eye.beginSquintForCapture(after: startsSquinting)
                SoundPlayer.shared.setStrain(eye.strain)
                // The capture beat has already spent its seconds, so the lines
                // that would have arrived during them have to arrive now.
                updateProgress()
            }

            // strain changes five times a second while holding, which is a
            // free heartbeat: no timer needed to watch the clock.
            eye.onStrainChange = { level in
                SoundPlayer.shared.setStrain(level)
                updateProgress()
            }

            // The board is written once, as the scene opens.
            SoundPlayer.shared.board(distance: act.distance)
        }
        .onDisappear {
            SoundPlayer.shared.stopStrain()
        }
    }

    private func updateProgress() {
        let held = eye.squintedSeconds - baseline
        let thresholds = act.lineThresholds

        // A while, not an if: the tick arrives five times a second, so one step
        // per call was fine in normal play, but a capture beat jumps straight to
        // thirteen seconds and would only ever reveal the first line — which is
        // exactly what the fog screenshot showed.
        while revealed < act.lateLines.count, held >= thresholds[revealed] {
            revealed += 1
            withAnimation(.easeInOut(duration: 0.55)) {
                lateLine = act.lateLines[revealed - 1]
            }
        }

        if held >= act.requiredSquint && !canLeave {
            withAnimation(.easeIn(duration: 0.5)) { canLeave = true }
        }
    }

    private func toggleSound() {
        soundOn.toggle()
        SoundPlayer.shared.setEnabled(soundOn)
    }
}
