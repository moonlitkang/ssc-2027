import SwiftUI
import Foundation
import PencilKit

private enum Phase {
    case intro
    case stage(Int)
    case ask
    case copy(AnswerSource)
    case interlude(AnswerSource)
    case reveal
    case bedtime
    case irreversible
    case recap
}

struct RootView: View {
    @StateObject private var eye = EyeState()
    @StateObject private var sensor = TiltSensor()
    @ObservedObject private var l10n = L10n.shared
    @State private var phase: Phase

    /// How many people you end up asking. Two is the honest number: the first
    /// answer turns out to be second-hand, so you try once more, and the second
    /// answer is no better. Raising this lengthens the middle of the piece by
    /// roughly half a minute per extra person.
    private let askRounds = 2

    /// Who has already been asked, so the same door is not offered twice.
    @State private var asked: Set<AnswerSource> = []

    /// The page the player actually wrote on. Shown again, sharp, at the end.
    @State private var written: PKDrawing?

    /// Counted off the drawing the moment it is handed over, so the ending can
    /// report something the player actually did.
    @State private var ink = InkMetrics.empty

    /// Lets CI jump straight to a beat so each screen can be captured without tapping.
    /// Usage: launch with `-startAt stage1|stage2|stage3|ask|ask2|copy|interlude|reveal|recap`.
    /// Add `-hold` alongside it to keep a self-advancing beat on screen.
    /// Add `-squintFor <seconds>` to open the act already squinting for that
    /// long, which is the only way to photograph the state the mechanic lives
    /// in — and the only way to see what the relief looks like once it is gone.
    ///
    /// The two ending beats have their own note further down: `-startAt
    /// bedtime` and `-startAt irreversible` also have to carry the eye the term
    /// left behind, because jumping past the classroom never calls `reset`.
    init() {
        var initial: Phase = .intro
        let args = ProcessInfo.processInfo.arguments
        freezeForCapture = args.contains("-hold")
        var squintFromStart: Double?
        var tilt: (roll: Double, pitch: Double)?
        var noSensor = false
        var carries = false
        if let i = args.firstIndex(of: "-startAt"), i + 1 < args.count {
            switch args[i + 1] {
            case "stage1": initial = .stage(0)
            case "stage2": initial = .stage(1)
            case "stage3": initial = .stage(2)
            // The state the whole mechanic lives in, and the only one a finger
            // was ever needed for. Captured holding, so it can be looked at.
            case "stage3squint": initial = .stage(2); squintFromStart = 0.3
            // Thirteen seconds in: the relief has bottomed out. Without this
            // beat the act was signed off on the strength of its clearest frame.
            case "stage3fog": initial = .stage(2); squintFromStart = 13.0
            // Four seconds in: the first line has landed and the relief has
            // gone. This is the beat where the sentence and the screen have to
            // agree, so it needs a frame of its own.
            case "stage3first": initial = .stage(2); squintFromStart = 4.0
            case "ask", "ask2": initial = .ask
            case "copy": initial = .copy(.classmate)
            case "interlude": initial = .interlude(.classmate)
            case "reveal": initial = .reveal
            case "bedtime": initial = .bedtime; carries = true
            case "irreversible": initial = .irreversible; carries = true
            // The aimed frame, which a screenshot run cannot reach by hand.
            // Stands in for the phone being held at the angle that resolves
            // the sentence, so the one clear frame in the chapter can be
            // looked at. It also has to claim a sensor: the Simulator has none,
            // and without that this beat would photograph the fallback path
            // instead — a grey blur and an apology, which is what every earlier
            // screenshot of this chapter actually was.
            case "irreversibleAim":
                initial = .irreversible; carries = true; tilt = (-9.0, 14.0)
            // The same chapter, held at an angle that is nowhere near the band.
            // This is the frame that shows what the chapter is: everything
            // outside the glass is unreadable and the seat in front is not.
            case "irreversibleBlur":
                initial = .irreversible; carries = true; tilt = (22.0, -18.0)
            // The chapter as a reviewer without a motion sensor sees it, which
            // is also the only way to photograph the fallback path.
            case "irreversibleNoSensor":
                initial = .irreversible; carries = true; noSensor = true
            case "recap": initial = .recap; carries = true
            default: break
            }
        }
        if let j = args.firstIndex(of: "-squintFor"),
           j + 1 < args.count,
           let seconds = Double(args[j + 1]) {
            squintFromStart = seconds
        }
        // Capture only. The ending has three measured lines and two of them
        // come from a drawing, which a screenshot run cannot make — so without
        // this the only way to see them is to play the piece by hand and
        // screenshot the last screen yourself.
        //
        // The numbers are what a real copying attempt looks like at this
        // threshold: a dozen strokes for an equation and a half, and two gaps
        // long enough to be a look at the board rather than a hand moving.
        captureInk = args.contains("-ink")
            ? InkMetrics(strokes: 12, lengthCM: 31, pauses: 2, pauseSeconds: 4.6)
            : nil
        if let k = args.firstIndex(of: "-squintTotal"),
           k + 1 < args.count,
           let total = Double(args[k + 1]) {
            captureSeconds = total
        }
        startsSquinting = squintFromStart
        captureTilt = tilt
        captureNoSensor = noSensor
        carriesPrescription = carries
        showsLanguageSwitch = args.contains("-langSwitch")
        _phase = State(initialValue: initial)
    }

    /// Set by every beat that jumps past the classroom. Those beats never run
    /// `StageView`, and `StageView` is what calls `eye.reset(act:)` — so without
    /// this the second and third chapters were photographed through the model's
    /// default −1.00 D instead of the −2.75 D the term left behind, and the
    /// screenshots showed a wall that was barely blurred by an eye that had
    /// never been to that school.
    private var carriesPrescription: Bool

    /// Set by `irreversibleAim`. Stands in for a rotation the screenshot run
    /// cannot perform, so the aimed frame can be photographed.
    private var captureTilt: (roll: Double, pitch: Double)?

    /// Set by `irreversibleNoSensor`. Forces the fallback path on a device that
    /// does have a sensor, which is the only way to see that path at all.
    private var captureNoSensor: Bool

    /// Set by `-hold`. Only the two beats that advance themselves look at it.
    private var freezeForCapture: Bool

    /// Set by `-langSwitch`. Off by default so the submission is English-only,
    /// on for the developer to check the Chinese copy. See the note on the
    /// overlay in `body`.
    private var showsLanguageSwitch: Bool

    /// Set by the `stage3squint` / `stage3fog` beats, or by `-squintFor`.
    private var startsSquinting: Double?

    /// Set by `-ink`. Stands in for a drawing the screenshot run cannot make.
    private var captureInk: InkMetrics?

    /// Set by `-squintTotal`. Three digits on purpose, so a layout that only
    /// fits two does not pass.
    private var captureSeconds: Double?

    var body: some View {
        ZStack {
            AppTheme.paper.ignoresSafeArea()

            switch phase {
            case .intro:
                IntroView {
                    SoundPlayer.shared.thud()
                    asked = []
                    phase = .stage(0)
                }
                .pageWidth()

            case .stage(let index):
                StageView(
                    eye: eye,
                    act: Act.all[index],
                    startsSquinting: startsSquinting
                ) {
                    if index + 1 < Act.all.count {
                        phase = .stage(index + 1)
                    } else {
                        phase = .ask
                    }
                }
                // The eye is reset by StageView itself, before it applies any
                // capture beat — see the comment on its onAppear.

            case .ask:
                AskView(excluding: asked, round: asked.count + 1) { source in
                    asked.insert(source)
                    phase = .copy(source)
                }
                .pageWidth()

            case .copy(let source):
                CopyView(source: source, isLast: asked.count >= askRounds) { page in
                    // Keep the *first* page, not the last one. You ask twice,
                    // and the point of the second ask is that the first answer
                    // was already second-hand — so the page the ending hands
                    // back has to be the copy of a copy, not the copy of a
                    // second opinion. Overwriting it quietly swapped the most
                    // damning piece of evidence in the piece for the least.
                    if written == nil {
                        written = page
                        ink = InkMetrics(drawing: page)
                    }
                    // The third door is a re-visit, not a re-run. The glasses
                    // were handed over the first time round; sending the player
                    // through the interlude and the reveal again would play the
                    // ending twice, including nine seconds of a room coming
                    // back into focus. Straight back to the ending instead.
                    phase = asked.count > askRounds ? .recap : .interlude(source)
                }

            case .interlude(let source):
                InterludeView(source: source, hold: freezeForCapture) {
                    if asked.count < askRounds {
                        phase = .ask
                    } else {
                        phase = .reveal
                    }
                }
                .pageWidth()

            case .reveal:
                // Deliberately not page-capped: this beat is the room coming
                // back into focus, and the room is a picture.
                RevealView(page: written, hold: freezeForCapture) {
                    phase = .bedtime
                }

            case .bedtime:
                // The night after the glasses, and the only choice in the piece
                // that changes the ending. Not page-capped either: the bedroom
                // is a picture, and the distance between the phone and the wall
                // is the whole argument.
                BedtimeView(eye: eye) {
                    phase = .irreversible
                }
                .onAppear { carryTheTerm() }

            case .irreversible:
                IrreversibleView(eye: eye, sensor: sensor) {
                    phase = .recap
                }
                .onAppear {
                    if let captureTilt {
                        sensor.forceAvailable()
                        sensor.override(roll: captureTilt.roll, pitch: captureTilt.pitch)
                    }
                    if captureNoSensor {
                        sensor.forceUnavailable()
                    }
                    carryTheTerm()
                }

            case .recap:
                // A door is left open when the player has asked fewer people
                // than the room contains. Walking back through it costs thirty
                // seconds and does not disturb the first page, the squint
                // total, or anything else the ending just reported.
                let roomIsExhausted = asked.count >= AnswerSource.allCases.count
                RecapView(
                    eye: eye,
                    ink: captureInk ?? ink,
                    captureSeconds: captureSeconds,
                    onAskMissing: roomIsExhausted ? nil : { phase = .ask },
                    // A capture run jumps straight here with nobody asked; the
                    // stand-in drawing implies two doors were walked through.
                    askedCount: captureInk != nil ? 2 : asked.count
                )
                .pageWidth()
            }
        }
        // The language switch.
        //
        // The submission must be in English, so this cannot be on screen by
        // default — a button labelled 中文 in the corner of every screen is
        // content, and the rules are explicit about the language of content.
        //
        // It is kept behind a launch argument rather than deleted, because the
        // translation is real work that would otherwise rot silently: with
        // `-langSwitch` the switch comes back and the whole piece runs in
        // Chinese, which is how the Chinese copy gets tested at all. A
        // translated string nobody can reach is a translated string that is
        // wrong by the time anyone looks.
        .overlay(alignment: .topTrailing) {
            if showsLanguageSwitch {
                Button {
                    l10n.toggle()
                } label: {
                    Text(l10n.toggleLabel)
                        .font(TypeScale.font(.micro, .semibold))
                        .foregroundColor(AppTheme.inkSoft)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppTheme.paper.opacity(0.85))
                        .overlay(
                            Capsule().strokeBorder(AppTheme.ink.opacity(0.14), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                .padding(.trailing, 14)
            }
        }
    }

    /// Puts the eye back to the prescription the term ended on.
    ///
    /// Capture only. A real playthrough arrives at the second chapter with the
    /// eye already set, because `StageView` reset it when the act opened; a
    /// screenshot run that jumps straight to `-startAt bedtime` never did, and
    /// would otherwise photograph the ending through the model's default
    /// −1.00 D. `Act.last` is the honest value: the glasses were prescribed at
    /// the end of the term, so the night after them is seen through that number.
    private func carryTheTerm() {
        guard carriesPrescription else { return }
        eye.reset(act: Act.last)
    }
}

/// Keeps the written screens to a column.
///
/// On a phone this does nothing. On an iPad it is the difference between a page
/// and a noticeboard: 17-point type spread across 834 points of paper reads as
/// an unfinished settings screen, and the three-way question at the end turned
/// into a row of full-width list buttons. The room and the notebook stay
/// full-bleed — they are pictures, and pictures want the width.
private struct PageWidth: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(maxWidth: 560)
    }
}

private extension View {
    func pageWidth() -> some View { modifier(PageWidth()) }
}
