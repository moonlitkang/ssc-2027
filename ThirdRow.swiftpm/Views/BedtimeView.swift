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

/// The bedroom: a window, a door, a duvet, and the phone that lights them.
///
/// The previous version of this scene was a wall and two grey rectangles. It
/// was defensible on paper — "draw only the two distances" — and it failed the
/// only test that matters, which is whether a person looking at the picture can
/// tell what the blur is happening *to*. Two rounded rectangles at opposite
/// corners of a black field read as two rounded rectangles. They do not read as
/// a window you cannot see out of and a door with the hall light under it, so
/// the entire argument of the chapter ("the wall is the problem, the phone is
/// not") had nowhere to land.
///
/// So the room is drawn, and the thing that keeps it from becoming decoration
/// is that every object in it is here to answer a question the chapter asks:
///
///   * The window is the sharpest thing on the wall — a frame, one vertical
///     mullion, one horizontal rail, a sill, and a band of city light along the
///     bottom of the glass. It is the reference the eye judges blur by. When the
///     mullion stops being a line, you have lost the far wall.
///   * The door is the second reference, at the same distance, so the scene is
///     comparing two things rather than showing one blurry object. The strip of
///     hall light under it is the brightest thing in the room and the first
///     thing to smear, which is why it stays.
///   * The duvet is the near foreground: the only surface in the room at arm's
///     length, so it stays readable while the wall does not. That contrast is
///     the chapter. Without something near there is nothing to compare with.
///   * The phone is at thirty-five centimetres and is never blurred. Its screen
///     is the only text in the frame and it is the only thing that stays legible
///     all night, which is exactly the accusation.
///
/// Three distances, one blur per distance. The wall group is blurred once as a
/// group rather than once per shape: everything on it is four metres away, so
/// one radius is correct, and seven separate blur passes on one screen would be
/// seven offscreen buffers to draw the same number.
///
/// Every tone is a `mix` of a base colour; the seven values in `Tone` are named
/// because they are used more than once, not because the palette grew. See
/// `docs/plan/ART_CONTRACT.md` §1.
private struct BedroomScene: View {
    let defocus: Defocus

    /// The phone is at reading distance, the duvet is at arm's length, the wall
    /// is across the room. All three numbers are real: thirty-five centimetres
    /// is where people hold a phone, sixty-five is where a duvet lies across
    /// their knees, and four metres is a bedroom wall seen from the pillow.
    private enum Distance {
        static let phone: Double = 0.35
        static let duvet: Double = 0.65
        static let wall: Double = 4.0
    }

    /// Relationships, not swatches. Each is derived from a base colour, and
    /// the comment says which question the tone answers.
    private enum Tone {
        /// The wall where the ceiling is: the darkest large field in the frame,
        /// because the only light in the room is down here on the bed.
        static let wallTop = AppTheme.mix(AppTheme.ink, .black, 0.35)

        /// The wall low down, where the phone reaches. Still dark — a screen is
        /// not a lamp — but four times brighter than the top of the same wall,
        /// which is what makes the wall read as lit from below.
        static let wallLow = AppTheme.mix(AppTheme.ink, AppTheme.chalk, 0.10)

        /// Floorboards under the wall, in the dark.
        static let floor = AppTheme.mix(AppTheme.wood, .black, 0.72)

        /// The one line where wall meets floor. Without it the two fields are
        /// just fields.
        static let skirting = AppTheme.mix(AppTheme.wall, .black, 0.82)

        /// Glass with a city behind it. Cool, because the only thing lighting
        /// the far wall from the outside is sodium and screens.
        static let windowPane = AppTheme.mix(AppTheme.board, AppTheme.wall, 0.28)

        /// The glow along the bottom of the glass — street below, sky above.
        static let cityGlow = AppTheme.mix(AppTheme.board, AppTheme.chalk, 0.45)

        /// Frame and mullions. A frame is between you and the window, so it is
        /// a silhouette: darker than the pane it holds.
        static let frameWood = AppTheme.mix(AppTheme.ink, AppTheme.wall, 0.14)

        /// The door. Warm, because it is the one object in the room that is not
        /// made of wall, and because the hall behind it is a warm bulb.
        static let door = AppTheme.mix(AppTheme.wood, AppTheme.ink, 0.55)

        /// The strip under the door. Brightest thing on the far wall: the room
        /// next door is lit and this one is not, which is the only reason you
        /// can see anything at all.
        static let hallLight = AppTheme.mix(AppTheme.paper, AppTheme.chalk, 0.40)

        /// Duvet, in the phone's own light. Warm and mid-dark; it has to be
        /// lighter than the wall or the foreground disappears, and darker than
        /// the phone or the eye goes to the wrong object.
        static let duvet = AppTheme.mix(AppTheme.wood, AppTheme.ink, 0.60)

        /// The phone's back and bezel. Cool, because a screen is.
        static let phoneBody = AppTheme.mix(AppTheme.ink, .white, 0.10)

        /// The lit edge of the phone. One point of light along the rim is what
        /// makes a dark rounded rectangle read as an object instead of a hole.
        static let phoneEdge = AppTheme.mix(AppTheme.wall, .black, 0.50)

        /// Door handle. Small, metallic, catching the hall light.
        static let handle = AppTheme.mix(AppTheme.wall, .black, 0.45)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let floorLine = h * 0.72

            ZStack(alignment: .topLeading) {
                // The wall, lit from below. It runs the full height rather than
                // stopping at the floor line, on purpose: the blurred group
                // above it has a floor inside it, and a Gaussian on a layer
                // whose content touches the layer's edge fades over that edge.
                // With the gradient behind it, that fade blends wall into wall;
                // with nothing behind it, it would blend the dark floor into the
                // white page this scene sits on, and the bottom of the frame
                // would have a grey haze along it.
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Tone.wallTop, Tone.wallLow],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: w, height: h)

                // Everything on the far wall, at one distance, under one blur.
                //
                // `alignment: .topLeading` on the frame is load-bearing, not
                // decoration: the group's intrinsic size is the bounding box of
                // its children, which is smaller than the canvas, and a plain
                // frame would centre that box and shift every offset below by
                // half the difference. Pinning it to the corner is what makes
                // the arithmetic in `farWall` mean what it says.
                farWall(w: w, h: h, floorLine: floorLine)
                    .frame(width: w, height: h, alignment: .topLeading)
                    .blur(radius: defocus.radius(at: Distance.wall, width: w))

                // The near foreground. Barely blurred, and that is the point.
                duvet(w: w, h: h)
                    .blur(radius: defocus.radius(at: Distance.duvet, width: w))

                // The phone. Never blurred, at any prescription.
                phone(w: w, h: h)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .clipped()
        }
    }

    /// The window and the door. Separate shapes, one blur: they are both four
    /// metres away, so a per-shape radius would be the same number spent again.
    private func farWall(w: CGFloat, h: CGFloat, floorLine: CGFloat) -> some View {
        let winX = w * 0.11
        let winY = h * 0.13
        let winW = w * 0.36
        let winH = h * 0.41

        let doorW = w * 0.21
        let doorX = w * 0.70
        let doorY = h * 0.19
        let doorH = floorLine - doorY

        // Every stroke in this group is a fraction of the canvas width, for the
        // same reason the phone is: a window frame is a physical thickness, so
        // it subtends a fixed angle, so it scales with the frame. Four points of
        // mullion is a sash window on an iPhone and a hairline on an iPad.
        let bar = max(3, w * 0.011)
        let casing = bar * 1.4
        let sill = bar
        let hallLight = bar * 0.85
        let handle = bar * 1.3

        return ZStack(alignment: .topLeading) {
            // --- Floor and skirting ----------------------------------------
            //
            // These belong inside the blurred group, not outside it. The
            // wall/floor junction is four metres away, so it is soft in the
            // room; drawn sharp, the three bands — wall, floor, duvet — read as
            // three stacked swatches with two hard lines between them, which is
            // exactly how the first attempt at this picture looked. A floor's
            // own body does not change under a blur, but its edge does, and the
            // edge is the whole reason it is here.
            Rectangle()
                .fill(Tone.floor)
                .frame(width: w, height: h - floorLine)
                .offset(y: floorLine)

            Rectangle()
                .fill(Tone.skirting)
                .frame(width: w, height: max(1, h * 0.009))
                .offset(y: floorLine - h * 0.005)

            // --- The window -------------------------------------------------
            //
            // Frame first, then glass, then the frame's own bars over it. The
            // order is the construction order of a real window, which is why
            // there is no z-index or offset fudging anywhere below.
            RoundedRectangle(cornerRadius: 2)
                .fill(Tone.frameWood)
                .frame(width: winW + casing * 2, height: winH + casing * 2)
                .offset(x: winX - casing, y: winY - casing)

            Rectangle()
                .fill(Tone.windowPane)
                .frame(width: winW, height: winH)
                .offset(x: winX, y: winY)

            // City light along the bottom third of the glass. A hard-edged band
            // here is correct: the blur this view is seen through does the
            // softening, so the band is drawn as what it is.
            Rectangle()
                .fill(Tone.cityGlow)
                .frame(width: winW, height: winH * 0.30)
                .offset(x: winX, y: winY + winH * 0.70)

            // One vertical mullion and two horizontal rails. These bars are the
            // reason anyone can tell it is a window: a frame alone is a panel,
            // and a panel with a cross in it is a window. The lower rail sits
            // exactly on the top edge of the city glow, so the lit band reads as
            // a lower pane rather than as a rectangle painted on the glass.
            Rectangle()
                .fill(Tone.frameWood)
                .frame(width: bar, height: winH)
                .offset(x: winX + winW * 0.5 - bar / 2, y: winY)

            Rectangle()
                .fill(Tone.frameWood)
                .frame(width: winW, height: bar)
                .offset(x: winX, y: winY + winH * 0.42 - bar / 2)

            Rectangle()
                .fill(Tone.frameWood)
                .frame(width: winW, height: bar)
                .offset(x: winX, y: winY + winH * 0.70 - bar / 2)

            Rectangle()
                .fill(Tone.skirting)
                .frame(width: winW + casing * 3, height: sill)
                .offset(x: winX - casing * 1.5, y: winY + winH + casing)

            // --- The door ---------------------------------------------------
            RoundedRectangle(cornerRadius: 2)
                .fill(Tone.frameWood)
                .frame(width: doorW + casing * 2, height: doorH + casing)
                .offset(x: doorX - casing, y: doorY - casing)

            Rectangle()
                .fill(Tone.door)
                .frame(width: doorW, height: doorH)
                .offset(x: doorX, y: doorY)

            // The hall light. Four points tall, which at nine points of blur
            // on this canvas is a smear rather than a line — and that smear is
            // the loss the chapter is about. It may not be thicker than the
            // door's own casing or it stops reading as light *under* a door.
            Rectangle()
                .fill(Tone.hallLight)
                .frame(width: doorW - hallLight * 2, height: hallLight)
                .offset(x: doorX + hallLight, y: doorY + doorH - hallLight)

            Circle()
                .fill(Tone.handle)
                .frame(width: handle, height: handle)
                .offset(x: doorX + doorW - handle * 3, y: doorY + doorH * 0.46)
        }
    }

    /// The duvet: the only surface at arm's length, so the only thing that keeps
    /// its edges while the wall loses its own.
    ///
    /// The corner radius is large and the panel overhangs the frame on both
    /// sides, which is deliberate: the curve has to be *visible* inside the
    /// picture, or a rectangle across the bottom is a skirt of paint rather than
    /// the thing the phone is resting on.
    private func duvet(w: CGFloat, h: CGFloat) -> some View {
        // An ellipse, not a rounded rectangle. A rounded rectangle whose
        // corners are outside the frame is a rectangle, and a rectangle across
        // the bottom of the picture is a step; an ellipse two canvases wide has
        // a top edge that falls about four per cent from the middle to the
        // sides, and that shallow arc is what makes the near field read as a
        // mass you are lying under rather than a surface you are standing on.
        Ellipse()
            .fill(Tone.duvet)
            .frame(width: w * 2.0, height: h * 0.62)
            .offset(x: -w * 0.5, y: h * 0.72)
    }

    /// The phone, in the hand, at the bottom of the frame.
    ///
    /// Every dimension here is a fraction of the canvas *width*, not a fixed
    /// number of points, and that is not tidiness — it is the only way the
    /// object stays an object. The phone is seven centimetres wide at
    /// thirty-five centimetres from the eye, so it subtends about eleven
    /// degrees, which is a fixed fraction of a forty-degree frame. A fixed
    /// 160-point phone is a phone on an iPhone and a business card on an iPad,
    /// and the first screenshot of this scene was a business card: nearly square,
    /// with a bezel radius that belonged to a different object.
    ///
    /// The lines are a page of text, not a chat: full lines and a short last one
    /// is what reading looks like, and it is the only text the eye can resolve
    /// in this room. Nothing here is ever blurred — the whole chapter turns on
    /// that being visible.
    private func phone(w: CGFloat, h: CGFloat) -> some View {
        let phoneW = w * 0.30
        let phoneH = w * 0.61
        let pad = w * 0.043
        let corner = w * 0.042
        // Thinner than they look like they should be: a text line is about a
        // third of its leading, and at 0.011 w these bars read as a list of
        // controls rather than as a page. 0.0075 w with the same gap reads as
        // type, which is what the chapter needs it to be.
        let lineH = max(2, w * 0.0075)
        let gap = w * 0.020
        let inner = phoneW - pad * 2
        let lines: [CGFloat] = [0.52, 0.92, 0.88, 0.95, 0.60, 0.90, 0.86, 0.93, 0.79, 0.33]

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: corner)
                .fill(Tone.phoneBody)
                .frame(width: phoneW, height: phoneH)
                .overlay(
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(Tone.phoneEdge, lineWidth: max(1, w * 0.0022))
                )
                // It is resting on the duvet, so it gets a shadow like anything
                // else in this project that touches a surface.
                .contactShadow(height: 0.33, strength: 0.9, canvasWidth: w)

            VStack(alignment: .leading, spacing: gap) {
                ForEach(lines.indices, id: \.self) { row in
                    RoundedRectangle(cornerRadius: lineH / 2)
                        .fill(AppTheme.chalk.opacity(row == 0 ? 0.55 : 0.82))
                        .frame(width: inner * lines[row], height: row == 0 ? lineH * 1.4 : lineH)
                }
            }
            .padding(.horizontal, pad)
            .padding(.top, pad)
        }
        .frame(width: phoneW, height: phoneH, alignment: .topLeading)
        .offset(x: (w - phoneW) / 2, y: h * 0.58)
    }
}
