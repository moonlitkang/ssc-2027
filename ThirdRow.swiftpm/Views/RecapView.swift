import SwiftUI

/// The ending is two numbers, a country, and three lines, in that order.
///
/// The first number is the player's own: seconds spent squinting, measured, not
/// written. The second is that same number multiplied by a school year — six
/// lessons a day, five days a week, forty weeks — which turns a private moment
/// into a quantity that belongs to a system rather than to a person.
///
/// The national figure is the only statistic in the piece and the only claim
/// that is not the author's own; it is here because one classroom is an
/// anecdote and fifty million classrooms are a design problem. The last line is
/// the argument: the eyes were never the thing that was built wrong.
struct RecapView: View {
    @ObservedObject var eye: EyeState

    /// What the pencil did, counted from the drawing itself. Empty when the
    /// player never wrote anything, in which case the line is not shown at all —
    /// a zero would be a fact about the tester, not about the story.
    var ink: InkMetrics = .empty

    /// Capture only. A screenshot run never squints, so without this the ending
    /// is photographed reading "0 seconds" and "0 hours a year", which is the
    /// one screen where a zero looks like a bug rather than a result.
    var captureSeconds: Double?

    /// Offered only when a door was left unopened — two of three were asked and
    /// one remains. Nil means the room has been exhausted, and the ending is
    /// allowed to end.
    ///
    /// This exists because the argument of the piece is that all three answers
    /// are the same non-answer, and that argument is worth nothing if a judge
    /// only ever sees two of them and cannot tell whether the third was the one
    /// that worked. Thirty seconds of walking through the last door is more
    /// convincing than any sentence claiming it leads nowhere.
    var onAskMissing: (() -> Void)?

    /// How many people were asked, so the ending can state what came of it.
    ///
    /// The three answers never appear on screen together — they are separated by
    /// a copying scene and a minute of play — so "all of them were the same
    /// non-answer" used to be something the piece asserted rather than something
    /// the player could see. Saying the count out loud is the cheapest way to put
    /// them side by side: two doors, two failures.
    var askedCount: Int = 0

    @ObservedObject private var l10n = L10n.shared

    @State private var numberVisible = false

    private var seconds: Double { captureSeconds ?? eye.squintedSeconds }

    /// 1200 lessons a year, divided into the seconds already counted.
    private var hoursPerYear: Int {
        max(0, Int(seconds / 3.0))
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            Text("\(Int(seconds))")
                .font(TypeScale.font(.numeral, .semibold, .monospaced))
                .foregroundColor(AppTheme.ink)
                .opacity(numberVisible ? 1 : 0)

            Text(l10n.t("seconds of squinting."))
                .font(TypeScale.font(.callout))
                .foregroundColor(AppTheme.inkSoft)
                .opacity(numberVisible ? 1 : 0)

            // The second measured thing, and the only one the player made with
            // their hands. Both of these numbers were counted, neither was
            // written into the app.
            if !ink.isEmpty {
                Text(l10n.inkLine(strokes: ink.strokes, centimetres: ink.lengthCM))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
                    .opacity(numberVisible ? 1 : 0)

                // The pauses, which are the only part of this that is a
                // measurement rather than a description. A gap in the
                // timestamps longer than a hand movement is a moment the player
                // was not writing, and in this scene there is exactly one other
                // thing to do. It is reported without being explained — the
                // explanation is the scene they just played.
                //
                // Shown even when it is zero: writing straight through means the
                // board was never consulted, and that is worth saying too.
                Text(l10n.pauseLine(pauses: ink.pauses))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
                    .opacity(numberVisible ? 1 : 0)
            }

            // One line, not three. The card used to spell the arithmetic out
            // ("six lessons a day, five days a week, forty weeks") and then
            // state the answer below it, which made the reader both do the sum
            // and read it. The answer is the point; the working lives in the
            // comment on `hoursPerYear`.
            Text(l10n.hoursPerYear(hoursPerYear))
                .font(TypeScale.font(.callout, .medium))
                .foregroundColor(AppTheme.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
                .opacity(numberVisible ? 1 : 0)
                .padding(.bottom, 32)

            // Two numbers, adjacent on purpose. Apart, they were two separate
            // statistics and the reader had to notice the connection. Together,
            // the subtraction is unavoidable: seventy-one percent cannot read
            // the board, and fifteen in fifty have glasses. Nobody has to be
            // told what that leaves.
            VStack(spacing: 6) {
                Text(l10n.t("Fifteen pairs of glasses\nin a class of fifty."))
                    .font(TypeScale.font(.body, .medium))
                    .foregroundColor(AppTheme.ink)

                Text(l10n.t("Seventy-one percent are short-sighted."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.ink)

                Text(l10n.t("Mine is one of them."))
                    .font(TypeScale.font(.micro))
                    .foregroundColor(AppTheme.inkSoft)
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.center)
            .padding(.bottom, 3)

            Text(l10n.t("Source: National Health Commission, 2024."))
                .font(TypeScale.font(.micro))
                .foregroundColor(AppTheme.inkSoft.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .padding(.bottom, 36)

            // Who was blamed.
            //
            // This paragraph exists because the last two chapters put the blame
            // on the player — you stayed up, you kept going — while the last
            // line of this card puts it on the room. Left alone, those two
            // claims contradict each other and the ending reads as a slogan.
            // Stated in sequence they become one claim: everybody was looking
            // for a person to blame, and that is precisely how a room stays
            // broken. The player's own answer is in the list, unedited.
            VStack(spacing: 5) {
                Text(l10n.t("Your parents blamed the phone."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)

                Text(l10n.t("Your teacher blamed the light."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)

                Text(l10n.t("You blamed yourself."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.ink)
            }
            .multilineTextAlignment(.center)
            .opacity(numberVisible ? 1 : 0)
            .padding(.bottom, 28)

            // Two pieces of evidence, then the verdict. The evidence used to
            // carry the same weight as the verdict and the verdict was set
            // lighter than both — the strongest line on the card was the
            // quietest thing on it. The hierarchy is now the argument's
            // hierarchy: what you saw, and what it means.
            VStack(spacing: 8) {
                Text(l10n.t("Nobody read it off the board."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)
                    .multilineTextAlignment(.center)

                Text(l10n.t("We all read it off each other."))
                    .font(TypeScale.font(.callout))
                    .foregroundColor(AppTheme.inkSoft)
                    .multilineTextAlignment(.center)

                Text(l10n.t("Nobody in that room thought the room was the problem."))
                    .font(TypeScale.font(.body, .medium))
                    .foregroundColor(AppTheme.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            // The third door, if it is still shut. Quiet and under the ending
            // rather than above it: it is an offer, not a prompt.
            if let onAskMissing {
                Button {
                    SoundPlayer.shared.thud()
                    onAskMissing()
                } label: {
                    Text(l10n.t("There was one more person in the room."))
                        .font(TypeScale.font(.micro))
                        .foregroundColor(AppTheme.inkSoft)
                        .underline()
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(.plain)
                .padding(.top, 22)
                .opacity(numberVisible ? 1 : 0)
            }

            // Both ends need a flexible spacer. With only the one at the top,
            // the whole ending slid to the bottom of an iPad and left a third of
            // the screen empty above it.
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 34)
        .onAppear {
            SoundPlayer.shared.stopStrain()
            SoundPlayer.shared.thud()
            withAnimation(.easeIn(duration: 0.7).delay(0.2)) { numberVisible = true }
        }
    }
}
