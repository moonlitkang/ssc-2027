import SwiftUI

/// The night after the glasses.
///
/// This is the only place in the piece where the player makes a decision that
/// changes the ending, and it is deliberately a small one: two buttons, both of
/// them reasonable, at the end of a long day.
///
/// What the screen shows is the whole argument of the scene, and it is an
/// argument about *distance*. The phone is at thirty-five centimetres and stays
/// sharp all night — a short-sighted eye can always pull near things into
/// focus, and the model in `Optics` says so with a floor rather than a fudge.
/// The far wall of the bedroom is where the damage shows. Every time the player
/// chooses to stay up, the wall gets worse and the phone does not.
///
/// That is why the scene cannot be "the whole screen goes blurry". If the phone
/// blurred too, the picture would say you cannot read the thing you are reading
/// — which is not what myopia is, and which would let the player believe the
/// problem was the screen rather than the room behind it.
///
/// The cost is permanent and lives in `EyeState.extraDioptres`, so the third
/// chapter inherits it without knowing anything about this one. Choosing well
/// here does not unlock a better ending; it only makes the ending less bad.
struct BedtimeView: View {
    @ObservedObject var eye: EyeState
    let onDone: () -> Void

    @ObservedObject private var l10n = L10n.shared

    /// How many times the player has refused to sleep. This is what the escape
    /// has to overcome, and it is why the third press of the first button
    /// finally works: not because the app relents, but because the night is
    /// over.
    @State private var refusals = 0

    /// How many times the good button has been pressed while refusing. The
    /// escape needs more of these the deeper the night goes — see `escapeCost`.
    @State private var resolve = 0

    @State private var visible = false
    @State private var wallVisible = false
    @State private var line: String?

    /// What the eye is seen through, with the extra dioptres already in it.
    private var defocus: Defocus { eye.defocus }

    /// Presses of the first button needed to get out, given how far in we are.
    ///
    /// Three at the first refusal, and it grows: each time the player says
    /// "one more" they are further from sleep, and the same button is worth
    /// less. This is the only number in the scene that is tuned rather than
    /// derived, and it is tuned against the three-minute budget — four
    /// refusals is the most the budget can afford, so the cost tops out there.
    private var escapeCost: Int { min(3 + refusals, 6) }

    private var canLeave: Bool { refusals == 0 || resolve >= escapeCost }

    /// The prescription line, shown the way it would be written on a slip.
    private var prescription: String {
        String(format: "%.2f", eye.sphericalError + eye.extraDioptres)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(l10n.t("That night."))
                .font(TypeScale.font(.body, .medium))
                .foregroundColor(AppTheme.inkSoft)
                .opacity(visible ? 1 : 0)
                .padding(.top, 24)
                .padding(.bottom, 18)

            BedroomScene(defocus: defocus)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(wallVisible ? 1 : 0)

            // The prescription, because the dioptre number is the only thing
            // that changes all night and the player should be able to read it
            // getting worse. It is small and monospaced on purpose: this is a
            // measurement, not a headline.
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

            Text(l10n.t(line ?? "Lights off. One more chapter."))
                .font(TypeScale.font(.micro))
                .foregroundColor(AppTheme.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(minHeight: 46, alignment: .top)
                .padding(.top, 10)
                .padding(.horizontal, 8)

            VStack(spacing: 10) {
                Button {
                    chooseSleep()
                } label: {
                    Text(l10n.t("Ten more minutes, then sleep."))
                        .font(TypeScale.font(.body, .semibold))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                        .frame(maxWidth: 380)
                        .background(AppTheme.ink)
                        .foregroundColor(AppTheme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Button {
                    chooseMore()
                } label: {
                    Text(l10n.t("One more chapter."))
                        .font(TypeScale.font(.callout))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .frame(maxWidth: 380)
                        .background(AppTheme.paper)
                        .foregroundColor(AppTheme.ink)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(AppTheme.ink.opacity(0.22), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 26)
        }
        .padding(.horizontal, 34)
        .onAppear {
            visible = false
            wallVisible = false
            withAnimation(.easeIn(duration: 0.45)) { visible = true }
            withAnimation(.easeInOut(duration: 0.6)) { wallVisible = true }
        }
    }

    /// The first button: go to sleep.
    ///
    /// On the first night this ends the scene. After a refusal it does not —
    /// one press of the right button is not enough to leave a night that has
    /// already gone past midnight. It buys resolve, and the scene still ends
    /// with the dioptres already spent.
    private func chooseSleep() {
        SoundPlayer.shared.thud()
        guard refusals > 0 else {
            onDone()
            return
        }
        resolve += 1
        if resolve >= escapeCost {
            withAnimation(.easeInOut(duration: 0.55)) {
                line = l10n.t("It is late. The screen goes dark.")
            }
            onDone()
        } else {
            withAnimation(.easeInOut(duration: 0.55)) {
                line = refusals >= 2
                    ? l10n.t("You are still holding the phone.")
                    : l10n.t("You put it down. You pick it up.")
            }
        }
    }

    /// The second button: stay up.
    ///
    /// Every press makes the eye permanently worse and adds to the number of
    /// presses the first button will need. The wall behind the phone is where
    /// it shows; the phone itself never blurs, which is the point of the scene.
    private func chooseMore() {
        SoundPlayer.shared.chime()
        refusals += 1
        resolve = 0
        let deepened = eye.deepen()
        withAnimation(.easeInOut(duration: 0.55)) {
            if !deepened {
                line = l10n.t("It cannot get much worse. That is not a comfort.")
            } else if refusals == 1 {
                line = l10n.t("The wall behind the phone is further away than it was.")
            } else {
                line = l10n.t("Still sharp in your hand. Not behind it.")
            }
        }
    }
}

/// The bedroom, drawn as two distances and nothing else.
///
/// There is no bed, no duvet, no sleeping figure. The scene is a phone in the
/// hand and a wall with a door and a window behind it, and the only thing that
/// moves all night is how well the far wall resolves. Drawing the room at all
/// would be decoration; drawing only the two distances is the argument.
///
/// Every colour comes from `AppTheme` and the only new tone is derived through
/// `mix`, which is what `guard.py` G01/G20 require.
private struct BedroomScene: View {
    let defocus: Defocus

    /// The phone is at reading distance and the wall is across the room. Both
    /// numbers are real: thirty-five centimetres is where people hold a phone,
    /// and four metres is a bedroom wall from a bed.
    private enum Distance {
        static let phone: Double = 0.35
        static let wall: Double = 4.0
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // The wall. Dark, because the only light in the room is the
                // phone, and the blur on it is the whole scene.
                AppTheme.mix(AppTheme.ink, .black, 0.35)

                // The window, far left. It is the one thing on the wall with
                // edges sharp enough to judge blur by, which is why it is here.
                RoundedRectangle(cornerRadius: 3)
                    .fill(AppTheme.mix(AppTheme.wallShade, .black, 0.45))
                    .frame(width: w * 0.2, height: h * 0.34)
                    .position(x: w * 0.2, y: h * 0.3)
                    .blur(radius: defocus.radius(at: Distance.wall, width: w))

                // The door, far right, ajar. Same distance, same blur: the two
                // are separated on screen so the eye can compare them, and both
                // are behind the phone.
                RoundedRectangle(cornerRadius: 3)
                    .fill(AppTheme.mix(AppTheme.wall, .black, 0.55))
                    .frame(width: w * 0.17, height: h * 0.52)
                    .position(x: w * 0.78, y: h * 0.42)
                    .blur(radius: defocus.radius(at: Distance.wall, width: w))

                // The phone, in the hand, at the bottom. It is never blurred.
                VStack(spacing: 6) {
                    ForEach(0..<5, id: \.self) { row in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(AppTheme.chalk.opacity(row == 4 ? 0.45 : 0.8))
                            .frame(
                                width: w * (row == 4 ? 0.16 : 0.26),
                                height: 5
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 16)
                .frame(width: w * 0.42, height: h * 0.3)
                .background(AppTheme.mix(AppTheme.ink, .white, 0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .position(x: w * 0.5, y: h * 0.76)
            }
            .frame(width: w, height: h)
        }
    }
}
