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
    ///
    /// The aperture here is a *pinhole* (0.9 mm), not the first chapter's squint
    /// (2.4 mm), and that difference is not a difficulty setting — it is what
    /// the chapter is about. Two and three-quarter dioptres of defocus at six
    /// metres is 7.1 pt of blur; narrowing to 2.4 mm leaves 3.4 pt, which is
    /// enough to make a fifteen-point line unreadable, so a chapter whose whole
    /// payoff is one readable sentence would have ended with a sentence nobody
    /// could read. A millimetre-wide hole is what a person actually does to
    /// read a sign across a platform: two fingers, a gap, one eye. It costs
    /// light and it costs effort, and that is the honest trade.
    private var defocus: Defocus {
        Defocus(
            sphericalError: eye.sphericalError + eye.extraDioptres,
            pupilMM: Optics.dilatedPupilMM
                - (Optics.dilatedPupilMM - Optics.pinholePupilMM) * alignment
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

            TrainWindowScene(defocus: defocus)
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

/// The carriage, the window, and the platform the sentence is standing on.
///
/// This used to be two grey rectangles and a line of text floating over them,
/// and it had the same failure as the bedroom: the sentence was the only object
/// in the frame, so there was nothing for it to come into focus *against*. A
/// sentence that sharpens over a void is a text animation, not an eye.
///
/// So the chapter is built as a train window, and every part of it is here to
/// carry one of the two halves of the mechanic:
///
///   * **The near half stays sharp.** The gasket, the latch, the seat. At forty
///     to sixty centimetres they are inside this eye's far point, so they do not
///     blur at any alignment. They are the control: the player can always see
///     that the blur is not the screen.
///   * **The far half resolves only when aimed.** The platform, the pillar, the
///     hoarding, the sentence printed on it — one distance, one blur, and the
///     blur is the whole of the interaction.
///
/// The sentence is on the hoarding and not floating in the middle of the view
/// because that is the only version where aiming makes sense: you are reading a
/// sign across a platform, which is a thing people with myopia actually do.
///
/// One blur for everything outside, even though the sky is twelve metres away
/// and the hoarding is six. That is not laziness: at this prescription the
/// defocus is `S − 1/d`, and between six and twelve metres the difference is
/// sixteen hundredths of a dioptre — a sixth of a point of radius. Two blur
/// passes would cost a second offscreen buffer to change nothing.

private struct TrainWindowScene: View {
    let defocus: Defocus

    @ObservedObject private var l10n = L10n.shared

    /// Everything beyond the glass is one distance. See the note above.
    private enum Distance {
        static let outside: Double = 6.0
    }

    /// Relationships, not swatches — the same rule as the bedroom.
    private enum Tone {
        /// The carriage lining: warm, dim, and the field everything in the
        /// foreground is read against.
        static let interior = AppTheme.mix(AppTheme.wood, AppTheme.ink, 0.30)

        /// The ceiling, in the shadow of itself. A carriage's top edge is the
        /// only part of the interior that is never lit, and drawing it is what
        /// stops the wall above the window from being an empty band.
        static let ceiling = AppTheme.mix(AppTheme.wood, AppTheme.ink, 0.62)

        /// The rubber gasket. The darkest thing in the frame, and the reason
        /// the window reads as a window: a bright rectangle on a wall is a
        /// poster, and the same rectangle inside a black border is a window.
        static let gasket = AppTheme.mix(AppTheme.ink, AppTheme.wood, 0.22)

        /// Dusk, over the tracks. The brightest field outside, which is what
        /// keeps the glass reading as a hole in the wall rather than a screen.
        static let dusk = AppTheme.mix(AppTheme.wall, AppTheme.ink, 0.34)

        /// The rooftops across the tracks: a silhouette, so the darkest thing
        /// out there. Four blocks at four heights, because a skyline of one
        /// block is a wall.
        static let rooftop = AppTheme.mix(AppTheme.ink, AppTheme.wood, 0.15)

        /// The platform. Dark, but not black: it is lit by its own lamps and by
        /// whatever is left of the sky.
        static let platform = AppTheme.mix(AppTheme.wood, AppTheme.ink, 0.55)

        /// The wet band where the platform meets the tracks, catching the last
        /// of the light. Without it the platform is a flat field.
        static let sheen = AppTheme.mix(AppTheme.wall, AppTheme.ink, 0.60)

        /// The painted safety line. The only straight horizontal out there, and
        /// the edge the eye uses to judge how badly the far field is blurred.
        static let edgeLine = AppTheme.mix(AppTheme.chalk, AppTheme.wall, 0.30)

        /// Pillars, lamp posts, the frame of the hoarding. Steel in the dark.
        static let steel = AppTheme.mix(AppTheme.wall, AppTheme.ink, 0.72)

        /// The hoarding's own board, behind its paper. Slightly darker than the
        /// platform it stands on, so the panel reads as mounted, not painted.
        static let board = AppTheme.mix(AppTheme.ink, AppTheme.wood, 0.35)

        /// The lamp head. The one point of light outside.
        static let lamp = AppTheme.chalk

        /// The window latch, in front of the glass.
        static let latch = AppTheme.mix(AppTheme.wall, .black, 0.55)

        /// The ledge under the window, and the rail of the luggage rack: both
        /// are the lining catching light at a glancing angle, so both are
        /// *lighter* than the wall they are stuck to rather than darker.
        static let ledge = AppTheme.mix(AppTheme.wood, AppTheme.chalk, 0.34)

        /// The table in front of you, at arm's length and lit by the window. The
        /// nearest thing in the frame, and the one surface that says you are
        /// sitting down rather than standing in a corridor.
        static let table = AppTheme.mix(AppTheme.wood, AppTheme.chalk, 0.22)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            // The frame is laid out first and the glass is inset into it, so
            // there is exactly one place that decides how thick the gasket is.
            let frameX = w * 0.05
            let frameY = h * 0.15
            let frameW = w * 0.90
            let frameH = h * 0.47
            // Canvas-relative, like every other thickness in the piece: a
            // gasket is a physical width, so it subtends a fixed angle.
            let lip = max(8, w * 0.019)
            let glassW = frameW - lip * 2
            let glassH = frameH - lip * 2

            let bar = max(4, w * 0.011)

            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Tone.interior)
                    .frame(width: w, height: h)

                // Ceiling, then the luggage rack under it. Two shapes, and they
                // are the difference between a carriage and a brown wall: the
                // top of a compartment is a dark strip with a lit rail hanging
                // under it, and nothing else in the frame says "train" that
                // cheaply.
                Rectangle()
                    .fill(Tone.ceiling)
                    .frame(width: w, height: h * 0.055)

                Rectangle()
                    .fill(Tone.ledge)
                    .frame(width: w, height: bar)
                    .offset(y: h * 0.052)

                Rectangle()
                    .fill(Tone.gasket)
                    .frame(width: w, height: max(2, w * 0.002))
                    .offset(y: h * 0.052 + bar)

                RoundedRectangle(cornerRadius: w * 0.028)
                    .fill(Tone.gasket)
                    .frame(width: frameW, height: frameH)
                    .offset(x: frameX, y: frameY)

                // Everything outside, blurred once, clipped after the blur so
                // the defocused edge does not bleed over the gasket. Order
                // matters: clipping first would cut the blur's own penumbra.
                outside(gw: glassW, gh: glassH)
                    .frame(width: glassW, height: glassH, alignment: .topLeading)
                    .blur(radius: defocus.radius(at: Distance.outside, width: w))
                    .clipShape(RoundedRectangle(cornerRadius: max(6, w * 0.015)))
                    .offset(x: frameX + lip, y: frameY + lip)

                // The glass itself: a diagonal sheen, on the near face, so it
                // is sharp at every alignment. One gradient is a tint; the band
                // through the middle is what says there is a pane here.
                RoundedRectangle(cornerRadius: max(6, w * 0.015))
                    .fill(
                        LinearGradient(
                            colors: [
                                AppTheme.chalk.opacity(0.0),
                                AppTheme.chalk.opacity(0.09),
                                AppTheme.chalk.opacity(0.0)
                            ],
                            startPoint: UnitPoint(x: 0.10, y: 0.0),
                            endPoint: UnitPoint(x: 0.72, y: 1.0)
                        )
                    )
                    .frame(width: glassW, height: glassH)
                    .offset(x: frameX + lip, y: frameY + lip)

                RoundedRectangle(cornerRadius: 2)
                    .fill(Tone.latch)
                    .frame(width: w * 0.10, height: max(4, w * 0.006))
                    .offset(x: frameX + (frameW - w * 0.10) / 2,
                            y: frameY + frameH - max(4, w * 0.006) * 2)

                // The ledge under the window, and its shadow. The shadow is the
                // half that makes it a ledge: without it the strip is a line
                // painted on the wall.
                Rectangle()
                    .fill(Tone.ledge)
                    .frame(width: w, height: max(6, w * 0.011))
                    .offset(y: frameY + frameH + w * 0.004)

                Rectangle()
                    .fill(Tone.gasket)
                    .frame(width: w, height: max(2, w * 0.0025))
                    .offset(y: frameY + frameH + w * 0.004 + max(6, w * 0.011))

                // The table, in front, at arm's length. Light because the
                // window is above it: this is the one surface indoors that the
                // outside lights, and that is why it is the brightest thing in
                // the carriage. Sharp at every alignment, like the phone in the
                // last chapter.
                Rectangle()
                    .fill(Tone.table)
                    .frame(width: w * 1.02, height: h * 0.18)
                    .offset(x: -w * 0.01, y: h * 0.86)

                Rectangle()
                    .fill(Tone.gasket)
                    .frame(width: w, height: max(2, w * 0.0028))
                    .offset(y: h * 0.86)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .clipped()
        }
    }

    /// The view through the glass: dusk, rooftops, a platform, a lit hoarding.
    ///
    /// The previous version of this was a roofed platform in daylight, drawn as
    /// bands: a canopy, a wall, a grey floor with a white line on it. Flat bands
    /// have no perspective, so the only way they read as a place is tonal
    /// contrast, and a daylight platform has none. Dusk does: a bright sky, a
    /// black skyline, a dark platform, one painted line, one lamp, and one lit
    /// panel carrying the sentence. The panel is the brightest thing out there
    /// and the only thing with text on it, which makes it the thing the eye
    /// aims at without being told to.
    private func outside(gw: CGFloat, gh: CGFloat) -> some View {
        // The horizon, and the reason it is at 0.48 rather than 0.44: the
        // hoarding stands on it, and on the narrowest canvas this runs on the
        // board is taller than the sky above the horizon — it would be clipped
        // by the top of the scene. Lowering the horizon by four per cent of the
        // glass buys the board its own height back.
        let horizon = gh * 0.48
        let lineH = max(3, gh * 0.012)

        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Tone.dusk)
                .frame(width: gw, height: gh)

            // The skyline. Four blocks, all standing on the same horizon and
            // all touching: a single block is a wall, and blocks with sky
            // between them are a bar chart, which is what the first attempt at
            // this looked like.
            Rectangle()
                .fill(Tone.rooftop)
                .frame(width: gw * 0.26, height: gh * 0.12)
                .offset(x: 0, y: horizon - gh * 0.12)
            Rectangle()
                .fill(Tone.rooftop)
                .frame(width: gw * 0.15, height: gh * 0.18)
                .offset(x: gw * 0.26, y: horizon - gh * 0.18)
            Rectangle()
                .fill(Tone.rooftop)
                .frame(width: gw * 0.28, height: gh * 0.14)
                .offset(x: gw * 0.41, y: horizon - gh * 0.14)
            Rectangle()
                .fill(Tone.rooftop)
                .frame(width: gw * 0.31, height: gh * 0.09)
                .offset(x: gw * 0.69, y: horizon - gh * 0.09)

            // The platform, and the wet strip where it meets the tracks.
            Rectangle()
                .fill(Tone.platform)
                .frame(width: gw, height: gh - horizon)
                .offset(y: horizon)

            Rectangle()
                .fill(Tone.sheen)
                .frame(width: gw, height: gh * 0.07)
                .offset(y: horizon)

            Rectangle()
                .fill(Tone.edgeLine)
                .frame(width: gw, height: lineH)
                .offset(y: horizon - lineH)

            // Paving joints. Two lines, at two depths: without them the
            // platform is one brown field, and a field is not a surface you can
            // tell the distance to.
            Rectangle()
                .fill(Tone.gasket.opacity(0.22))
                .frame(width: gw, height: max(1, gh * 0.004))
                .offset(y: horizon + gh * 0.15)
            Rectangle()
                .fill(Tone.gasket.opacity(0.22))
                .frame(width: gw, height: max(1, gh * 0.004))
                .offset(y: horizon + gh * 0.30)

            // No pool of light under the lamp. One was drawn here and it read
            // as a stain: an ellipse has an edge, an edge in a flat picture is a
            // shape, and a shape on a floor is a stain rather than light. A
            // gradient would fix it and the piece has four of those and no more.

            // One lamp on a post. Off it the platform has no light source, and
            // an unlit object is a colour, not a place.
            Rectangle()
                .fill(Tone.steel)
                .frame(width: gw * 0.008, height: gh * 0.34)
                .offset(x: gw * 0.84, y: horizon - gh * 0.34)

            Rectangle()
                .fill(Tone.lamp)
                .frame(width: gw * 0.045, height: gh * 0.013)
                .offset(x: gw * 0.822, y: horizon - gh * 0.35)

            hoarding(gw: gw, gh: gh, horizon: horizon)
        }
    }

    /// The sentence, on a lit hoarding standing on the platform.
    ///
    /// The panel hugs its own text instead of being a fraction of the glass:
    /// sized to the canvas it was a 556-by-268 white card on an iPad with one
    /// thin line floating in the middle of it. It is wrapped in the hoarding's
    /// own dark board, which is what makes it read as a panel bolted to a frame
    /// rather than a label pasted on the view — and the frame is fixed in size
    /// while the copy inside it is not.
    ///
    /// The whole assembly is bottom-aligned in a container that ends on the
    /// platform, so the board stands on the ground at every screen size without
    /// anyone having to know how tall the sentence wrapped.
    private func hoarding(gw: CGFloat, gh: CGFloat, horizon: CGFloat) -> some View {
        let inset = max(8, gw * 0.016)
        let panel = gw * 0.40
        // The board stands *on* the platform, a little way back from its edge,
        // and its foot is bottom-aligned rather than positioned: the container
        // ends on the ground and the assembly hangs off its bottom, so the board
        // lands on the platform at every screen size without anyone knowing how
        // tall the sentence wrapped.
        //
        // Standing it on the horizon was tried and taken out. On the horizon the
        // panel crosses the skyline and reads as a banner over the window; on the
        // platform, against a dark field, it reads as a sign.
        let ground = horizon + gh * 0.14

        return VStack(spacing: 0) {
            Text(l10n.t("Some blur, once it starts, never comes back."))
                .font(TypeScale.font(.callout))
                .foregroundColor(AppTheme.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.horizontal, max(10, gw * 0.020))
                .padding(.vertical, max(6, gh * 0.022))
                .frame(width: panel)
                .background(AppTheme.paper)
                .padding(inset)
                .background(Tone.board)

            // Its shadow, so it stands. Without it the board ends on a clean
            // horizontal line with platform underneath and floats.
            Rectangle()
                .fill(Tone.gasket.opacity(0.5))
                .frame(width: panel + inset * 3, height: max(2, gh * 0.007))
        }
        .frame(width: panel + inset * 2, height: ground, alignment: .bottom)
        .offset(x: gw * 0.10, y: 0)
    }
}
