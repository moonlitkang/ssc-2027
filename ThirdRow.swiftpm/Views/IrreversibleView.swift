import SwiftUI

/// Adulthood, and the one sentence the piece has been walking toward.
///
/// The mechanic here is the opposite of the first chapter's. In the classroom
/// you pressed and the blur moved a little; here the blur does not move for
/// your hand at all. The only thing that resolves the sentence is the angle of
/// the phone, and only inside a narrow band, and only while you hold still.
///
/// Three things had to be true of this chapter for it to be honest, and each
/// one cost a design decision:
///
///   * **The aiming has to be hard but never impossible.** The band is five
///     degrees wide, which is wider than a hand's tremor (about one degree) and
///     narrower than a careless movement. A band of two degrees reads as a bug
///     to anyone whose hands shake.
///
///   * **It must never hang.** A reviewer who cannot find the angle — because
///     they are on a Simulator, on a Mac, or simply because they gave up —
///     still has to reach the ending. Two escape hatches exist: the fallback
///     when `TiltSensor.available` is false, and a time-out that hands the
///     sentence over anyway after forty seconds. Both say out loud that the
///     game has given up, because an app that quietly changes its rules is
///     worse than one that admits it.
///
///   * **The failure must not be the point.** The sentence arrives in focus
///     eventually. What the player keeps is the feeling of having had to work
///     for it, and the number that says how much of their eyesight the second
///     chapter cost.
struct IrreversibleView: View {
    @ObservedObject var eye: EyeState
    @ObservedObject var sensor: TiltSensor
    let onDone: () -> Void

    @ObservedObject private var l10n = L10n.shared

    /// The eye the chapter is seen through. It starts at this act's own
    /// prescription and never improves on it.
    ///
    /// The alignment does **not** multiply a blur radius. That was the first
    /// thing written here, and it was wrong twice over: it broke the rule that
    /// defocus has to come from the optical model, and — more to the point —
    /// it made aiming a magic knob. The real mechanism is the one the first
    /// chapter already uses. A slit aperture is a better stop than an open
    /// pupil, so being able to hold the phone steady and level is modelled as
    /// the eye managing a narrower aperture, and the blur follows from the same
    /// two lines of optics as everywhere else.
    private var defocus: Defocus {
        Defocus(
            sphericalError: eye.sphericalError + eye.extraDioptres,
            pupilMM: Optics.dilatedPupilMM
                - (Optics.dilatedPupilMM - Optics.squintingPupilMM) * alignment
        )
    }

    /// Seconds the player has been trying. Counts from the moment the chapter
    /// opens, not from the first movement: someone who never touches the phone
    /// still has to get out.
    @State private var elapsed: Double = 0

    @State private var visible = false
    @State private var line: String?
    @State private var timedOut = false
    @State private var done = false

    /// The angle that resolves the sentence. Deliberately not the angle the
    /// phone is already at: a target you start inside teaches nothing.
    private let targetRoll: Double = -9.0
    private let targetPitch: Double = 14.0

    /// Half-width of the band, in degrees. See the note on tremor above.
    private let tolerance: Double = 5.0

    /// How long before the chapter stops asking. The whole piece has three
    /// minutes and this chapter has about forty-five seconds of them.
    private let giveUpAfter: Double = 40.0

    /// 0 = as far from the angle as the phone can get, 1 = dead on.
    ///
    /// A time-out reads as 1. The player has to be able to read the sentence
    /// the whole piece exists to deliver; what a time-out costs them is the
    /// ending that says they earned it, not the line itself.
    private var alignment: Double {
        if timedOut { return 1.0 }
        let (roll, pitch) = sensor.current
        let distance = hypot(roll - targetRoll, pitch - targetPitch)
        return max(0.0, 1.0 - distance / (tolerance * 6.0))
    }

    /// Inside the band. Only here does the sentence resolve.
    private var onTarget: Bool {
        let (roll, pitch) = sensor.current
        return hypot(roll - targetRoll, pitch - targetPitch) <= tolerance
    }

    /// Whether the phone has no usable motion sensor. Read once the sensor has
    /// answered, so it is `false` on a real device.
    private var noSensor: Bool { !sensor.available }

    /// The dioptres the player is carrying into adulthood.
    private var prescription: String {
        String(format: "%.2f", eye.sphericalError + eye.extraDioptres)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(l10n.t("You are twenty-six."))
                .font(TypeScale.font(.body, .medium))
                .foregroundColor(AppTheme.inkSoft)
                .opacity(visible ? 1 : 0)
                .padding(.top, 24)
                .padding(.bottom, 18)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    AppTheme.mix(AppTheme.paper, .black, 0.08)

                    // The view out of a train window: a platform, a sign, a
                    // building. Everything here is far away, so everything here
                    // is out of focus, and nothing in the scene can be used as
                    // a reference for "sharp".
                    RoundedRectangle(cornerRadius: 4)
                        .fill(AppTheme.mix(AppTheme.wallShade, .black, 0.2))
                        .frame(width: w * 0.62, height: h * 0.3)
                        .position(x: w * 0.4, y: h * 0.3)
                        .blur(radius: defocus.radius(at: 6.0, width: w))

                    RoundedRectangle(cornerRadius: 4)
                        .fill(AppTheme.mix(AppTheme.wall, .black, 0.35))
                        .frame(width: w * 0.3, height: h * 0.44)
                        .position(x: w * 0.78, y: h * 0.36)
                        .blur(radius: defocus.radius(at: 9.0, width: w))

                    // The sentence. It is the only thing on screen that can
                    // ever resolve, and it only does so inside the band.
                    Text(l10n.t("Some blur, once it starts, never comes back."))
                        .font(TypeScale.font(.title, .medium))
                        .foregroundColor(AppTheme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 26)
                        .position(x: w * 0.5, y: h * 0.62)
                        .blur(radius: defocus.radius(at: 6.0, width: w))
                }
                .frame(width: w, height: h)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Text(l10n.t("Right eye"))
                    .font(TypeScale.font(.micro))
                    .foregroundColor(AppTheme.inkSoft)
                Spacer()
                Text("−\(prescription) D")
                    .font(TypeScale.font(.micro, .regular, .monospaced))
                    .foregroundColor(AppTheme.inkSoft)
            }
            .padding(.top, 14)

            Text(l10n.t(line ?? instruction))
                .font(TypeScale.font(.micro))
                .foregroundColor(AppTheme.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(minHeight: 46, alignment: .top)
                .padding(.top, 10)
                .padding(.horizontal, 8)

            Button {
                SoundPlayer.shared.thud()
                onDone()
            } label: {
                Text(l10n.t("Go on"))
                    .font(TypeScale.font(.body, .semibold))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .frame(maxWidth: 380)
                    .background(AppTheme.ink)
                    .foregroundColor(AppTheme.paper)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .opacity(done ? 1 : 0)
            .disabled(!done)
            .padding(.top, 10)
            .padding(.bottom, 26)
        }
        .padding(.horizontal, 34)
        .onAppear {
            visible = false
            done = false
            timedOut = false
            elapsed = 0
            line = nil
            sensor.start()
            withAnimation(.easeIn(duration: 0.45)) { visible = true }
        }
        .onDisappear {
            sensor.stop()
        }
        // The clock. `TimelineView` would be the SwiftUI answer, but it is on
        // this project's forbidden list (guard.py G06: a self-built clock is
        // how decorative animation gets in), so the sensor's own callbacks do
        // the work on a real device and `Task.sleep` covers the rest.
        .task {
            while !done {
                try? await Task.sleep(nanoseconds: 100_000_000)
                elapsed += 0.1
                // A device with no motion sensor cannot aim, so waiting forty
                // seconds for an angle that will never arrive would be a bug
                // dressed as a difficulty. The fallback gives the sentence
                // back after six: long enough to read the line that explains
                // what is missing, short enough that a reviewer on a Simulator
                // is not held hostage by it.
                if noSensor {
                    if elapsed >= 6.0, !done {
                        finish(with: l10n.t("It would not come into focus. It does not, for some people."))
                    }
                    continue
                }
                // Two seconds of grace before the angle counts. Without it a
                // capture beat that starts on target finishes inside the first
                // tenth of a second and the screenshot run never sees the
                // blurred state it was built to photograph. It also matches
                // the real gesture: nobody finds the angle in a tenth of a
                // second, and a chapter that ends the instant the band is
                // entered has not asked for anything.
                if elapsed >= 2.0, onTarget, !done {
                    finish(with: nil)
                } else if elapsed >= giveUpAfter, !done {
                    finish(with: l10n.t("It would not come into focus. It does not, for some people."))
                }
            }
        }
    }

    private var instruction: String {
        if noSensor {
            return l10n.t("This device cannot tell how it is held. Turn the phone slowly and nothing will happen — that is the chapter, without the aiming.")
        }
        return l10n.t("Turn the phone, very slowly, until the sentence comes into focus.")
    }

    /// Ends the chapter. `message` is nil when the player found the angle, and
    /// set when the chapter gave up on them — the two cases say different
    /// things, because pretending a time-out was a success would be a lie the
    /// player can feel.
    ///
    /// On a time-out the sentence is set sharp anyway. The player has to be
    /// able to read the line the whole piece exists to deliver; what they lose
    /// is the ending that says they earned it, not the sentence.
    private func finish(with message: String?) {
        done = true
        timedOut = message != nil
        withAnimation(.easeInOut(duration: 0.6)) {
            line = message ?? l10n.t("You had to hold still to read that. It took a while.")
        }
    }
}
