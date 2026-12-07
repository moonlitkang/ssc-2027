import SwiftUI

/// A desk top seen from behind: wider at the bottom edge, narrower at the far edge.
struct DeskShape: Shape {
    var inset: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Two shoulders rising from the bottom edge to the neck.
struct ShoulderShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let shoulderY = rect.minY + rect.height * 0.16
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.midX, y: shoulderY),
            control: CGPoint(x: rect.minX + rect.width * 0.20, y: rect.minY + rect.height * 0.02)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.maxX - rect.width * 0.20, y: rect.minY + rect.height * 0.02)
        )
        path.closeSubpath()
        return path
    }
}

/// Back of a seated student: head, neck, and the slope of two shoulders.
///
/// The first version was a head floating over a rounded rectangle. Real
/// shoulders slope and a real neck is narrower than the head, and without those
/// two facts the silhouette reads as a stone.
struct StudentSilhouette: View {
    var width: CGFloat

    var body: some View {
        // Proportions matter more at this size than at 60 pt.
        //
        // A wide head sitting straight on a wide shoulder arc reads as a
        // boulder, which is what the first attempt at a large foreground row
        // produced: two rocks in front of the board. A head about a third of
        // the shoulder width, a visible neck, and shoulders that fall away
        // rather than bulge is enough to make it a person.
        ZStack {
            ShoulderShape()
                .fill(AppTheme.head)
                .frame(width: width, height: width * 0.40)
                .offset(y: width * 0.34)

            Rectangle()
                .fill(AppTheme.head)
                .frame(width: width * 0.13, height: width * 0.12)
                .offset(y: width * 0.14)

            Ellipse()
                .fill(AppTheme.head)
                .frame(width: width * 0.34, height: width * 0.42)
                .offset(y: -width * 0.05)
        }
        .frame(width: width, height: width * 0.80)
    }
}

/// First-person view from your seat.
///
/// Three rules:
/// 1. How many rows sit between you and the board grows with the act. Row 3 →
///    one row of heads in front. Row 7 → three. The seat change is shown, not
///    narrated.
/// 2. Every surface is blurred by how far away it is, and by nothing else. That
///    includes the heads in front of you and your own desk, which means at row
///    seven the front of the room goes soft while the page under your hand stays
///    readable. An earlier version of this comment claimed the heads stayed
///    sharp; the code never did that, and the comment was the thing that was
///    wrong.
/// 3. Nothing floats. The floor line, the skirting board and the teacher's
///    desk legs all agree on where the ground is.
struct ClassroomScene: View {
    let act: Act

    /// A single number used to be handed in here — a blur radius — and every
    /// far surface got the same one. Now the eye is handed in, and each surface
    /// is blurred by how far away it actually is. See `Optics`.
    let defocus: Defocus

    /// 0 = far, 1 = middle, 2 = near.
    private var slots: [Int] {
        switch act.id {
        case 0: return [2]
        case 1: return [1, 2]
        default: return [0, 1, 2]
        }
    }

    /// How much of the view the far wall fills, relative to the act the board is
    /// sized for.
    ///
    /// Everything on that wall is a fixed object at a fixed place, so as the
    /// seat moves back it takes up a share of the view that falls as the
    /// reciprocal of the distance. Without this the board, the eye chart, the
    /// timetable and the teacher's desk were all the same size in September and
    /// in December, and the only thing on screen that said "further back" was
    /// the number of heads — the room never actually receded.
    ///
    /// By December the board is 54% of the size it was in September.
    private var perspective: CGFloat {
        CGFloat(Act.referenceBoardDistance / act.boardDistance)
    }

    /// Where a fixed point on the far wall lands once the seat has moved back.
    ///
    /// A fixed object recedes towards the vanishing point, which is wherever the
    /// eye is pointing — the middle of the frame. So a point keeps its bearing
    /// but closes on the centre by the same factor its size shrinks by.
    private func receded(_ value: CGFloat, of total: CGFloat) -> CGFloat {
        total * 0.5 + (value - total * 0.5) * perspective
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack(alignment: .topLeading) {
                room(w: w, h: h)
                window(w: w, h: h)
                clock(w: w, h: h)
                board(w: w, h: h)
                eyeChart(w: w, h: h)
                timetable(w: w, h: h)
                teacherDesk(w: w, h: h)
                    // The desk stands on the floor, so it casts. The shadow is
                    // applied inside the blur on purpose: a shadow in a
                    // defocused part of the room is itself defocused, and
                    // putting it outside would have drawn a crisp dark edge
                    // around a blurred desk — the one thing that would have
                    // made the blur look like an effect instead of an eye.
                    .contactShadow(height: 0.16, canvasWidth: w)
                    .blur(radius: defocus.radius(at: Defocus.Distance.teacherDesk, width: w))

                ForEach(slots, id: \.self) { slot in
                    deskRow(slot: slot, w: w, h: h)
                        .contactShadow(height: 0.22, canvasWidth: w)
                        .blur(radius: defocus.radius(at: Defocus.Distance.headsAhead, width: w))
                }

                yourDesk(w: w, h: h)
                    .contactShadow(height: 0.07, canvasWidth: w)
                    .blur(radius: defocus.radius(at: Defocus.Distance.yourDesk, width: w))
            }
            .clipped()
        }
    }

    // MARK: - The room itself

    private func room(w: CGFloat, h: CGFloat) -> some View {
        let wallBottom = h * 0.585

        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [AppTheme.wallTop, AppTheme.wall],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: w, height: wallBottom)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [AppTheme.floorDeep, AppTheme.floor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: w, height: h - wallBottom)
                .offset(y: wallBottom)

            // A skirting board: without it the wall colour stops dead against
            // the floor and the room reads as two stacked swatches.
            Rectangle()
                .fill(AppTheme.skirting)
                .frame(width: w, height: h * 0.013)
                .offset(y: wallBottom - h * 0.004)

            ceiling(w: w, h: h)
        }
    }

    private func ceiling(w: CGFloat, h: CGFloat) -> some View {
        Rectangle()
            .fill(AppTheme.ceiling)
            .frame(width: w, height: h * 0.056)
            .overlay(
                HStack(spacing: w * 0.26) {
                    Capsule()
                        .fill(AppTheme.chalk.opacity(0.80))
                        .frame(width: w * 0.20, height: 3.5)
                    Capsule()
                        .fill(AppTheme.chalk.opacity(0.52))
                        .frame(width: w * 0.11, height: 3.5)
                }
                .blur(radius: 1.5)
                .offset(y: h * 0.010)
            )
    }

    // MARK: - The wall

    /// A window, on the side wall.
    ///
    /// Added for the last act: once the board shrinks to 54% the wall around it
    /// is a large area of nothing, and an empty area of nothing reads as a
    /// drawing that was not finished rather than as a room you are sitting
    /// further back in. Two objects near the edges are enough to make the space
    /// read as wall.
    ///
    /// It does not recede the way the far wall does. It is beside the player, not
    /// in front, so its bearing barely changes as the seat moves back — only its
    /// apparent size does. Sliding it towards the centre along with the board
    /// would have pushed it into the board.
    private func window(w: CGFloat, h: CGFloat) -> some View {
        let ww = w * 0.17 * (0.55 + 0.45 * perspective)
        let wh = h * 0.33 * (0.55 + 0.45 * perspective)
        let frame = max(1, ww * 0.035)

        return ZStack {
            Rectangle()
                .fill(AppTheme.paper.opacity(0.92))

            // Four panes.
            Rectangle()
                .fill(AppTheme.woodLight)
                .frame(width: frame, height: wh)
            Rectangle()
                .fill(AppTheme.woodLight)
                .frame(width: ww, height: frame)

            Rectangle()
                .strokeBorder(AppTheme.wood, lineWidth: frame)
        }
        .frame(width: ww, height: wh)
        .position(x: w * 0.085, y: h * 0.30)
    }

    /// A clock, high on the wall directly above the board.
    ///
    /// Its hands are fixed at twenty to four. That is the last lesson of the
    /// day, which is when a board is hardest to read and when nobody is at their
    /// best — and it is the same time in all three acts, because the point is
    /// not that time passes but that the room does not change.
    ///
    /// It hangs from the board rather than from a fraction of the wall. At a
    /// fixed fraction it drifted into the eye chart as the seat moved back —
    /// two pale circles side by side, one of them with hands on it.
    private func clock(w: CGFloat, h: CGFloat) -> some View {
        let size = w * 0.085 * perspective
        let rim = max(0.8, size * 0.026)
        let hand = max(0.8, size * 0.020)

        // Same expression as the board's top edge, so the gap is constant.
        let boardTop = h * 0.5 + (h * 0.115 - h * 0.5) * perspective

        return ZStack {
            // A pale face, not a paper-coloured one. Filled with `paper` the
            // clock was the same value as the wall behind it and the only
            // things left visible were a thin rim and two stubby hands, which
            // at screenshot size read as a caret "^" floating on a white
            // rectangle — a rendering bug, to anyone looking at it.
            Circle()
                .fill(AppTheme.chalk.opacity(0.92))
            Circle()
                .strokeBorder(AppTheme.ink.opacity(0.30), lineWidth: rim)

            // Quarter ticks at 12, 3, 6 and 9.
            //
            // Without them the two hands are just two lines meeting at a point,
            // and two lines meeting at a point is a caret no matter which way
            // it is turned. The ticks are what make it a face — they cost four
            // rectangles and do more than any amount of hand-tuning.
            ForEach(0..<4, id: \.self) { quarter in
                Rectangle()
                    .fill(AppTheme.ink.opacity(0.34))
                    .frame(width: hand, height: size * 0.055)
                    .offset(y: -size * 0.42)
                    .rotationEffect(.degrees(Double(quarter) * 90))
            }

            // Three o'clock, drawn orthogonally: a hand up and a hand right is
            // unmistakable at any size, where 4:40 puts both hands in the lower
            // half and the result is the caret again.
            Rectangle()
                .fill(AppTheme.ink.opacity(0.50))
                .frame(width: hand * 1.4, height: size * 0.36)
                .offset(y: -size * 0.18)
            Rectangle()
                .fill(AppTheme.ink.opacity(0.50))
                .frame(width: size * 0.26, height: hand * 1.4)
                .offset(x: size * 0.13)

            Circle()
                .fill(AppTheme.ink.opacity(0.50))
                .frame(width: hand * 1.8, height: hand * 1.8)
        }
        .frame(width: size, height: size)
        .position(x: receded(w * 0.5, of: w), y: boardTop - size * 0.78)
    }

    private func board(w: CGFloat, h: CGFloat) -> some View {
        let boardW = w * 0.56 * perspective
        let boardH = h * 0.32 * perspective
        let totalH = boardH + 18

        // A fixed object recedes towards the vanishing point, which is where the
        // eye is pointing — the middle of the frame. Pinning the board's top-left
        // corner at a fixed fraction of the canvas and shrinking it instead made
        // it slide into the corner as the seat moved back, which reads as "the
        // board got smaller", not as "you got further away".
        //
        // So the corner is interpolated towards the centre of the frame by the
        // same factor the size is scaled by. At perspective 1 it is exactly where
        // it has always been; at 0.538 it has moved most of the way in.
        let left = w * 0.5 + (w * 0.05 - w * 0.5) * perspective
        let top = h * 0.5 + (h * 0.115 - h * 0.5) * perspective

        return VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(AppTheme.board)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle()
                        .fill(AppTheme.chalk.opacity(0.05))
                        .frame(height: boardH * 0.18)
                }
                .clipShape(RoundedRectangle(cornerRadius: 4))

                boardText(w: w)
                    .padding(.horizontal, boardW * 0.07)
                    .blur(radius: defocus.radius(at: act.boardDistance, width: w))
            }
            .frame(width: boardW, height: boardH)
            .padding(4)
            .background(AppTheme.wood)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            chalkTray(width: boardW)
        }
        .frame(width: boardW + 8, height: totalH, alignment: .top)
        .position(x: left + (boardW + 8) / 2, y: top + totalH / 2)
    }

    private func boardText(w: CGFloat) -> some View {
        // Everything chalked scales with the drawing. The blur radius already
        // does — it is derived from the width — but the letter sizes used to be
        // absolute points, so the same act was sharp on a phone and fog on an
        // iPad, and the only number that decides whether a word can be read
        // (radius over glyph size) changed with the device. Scaling the type by
        // the same factor pins that ratio, and makes `referenceWidth` mean what
        // its name says.
        //
        // The perspective factor is the same idea one level down: chalk written
        // at a fixed size on a fixed board occupies a share of the view that
        // falls as you move away from it. Without it the letters stayed the same
        // size while the board shrank, which is not how either of those things
        // works.
        //
        // The note is chalked at roughly a third of the problem's size, so the
        // same blur radius swallows it a full row before it swallows the
        // problem. That difference is the argument of the second act.
        let scale = w / Optics.referenceWidth * perspective
        return VStack(alignment: .leading, spacing: act.fontSize * 0.26 * scale) {
            ChalkText(text: act.heading, size: act.fontSize * 0.44 * scale, seed: 3)
            ChalkText(text: act.problem, size: act.fontSize * scale, seed: 11, weight: .medium)
            ChalkText(text: act.note, size: act.fontSize * 0.32 * scale, seed: 23)
                .opacity(0.78)
        }
        .rotationEffect(.degrees(-0.5))
    }

    private func chalkTray(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(AppTheme.chalk.opacity(0.22))
                .frame(height: 6)

            HStack(spacing: 4) {
                Capsule()
                    .fill(AppTheme.chalk.opacity(0.62))
                    .frame(width: 20, height: 4)
                Capsule()
                    .fill(AppTheme.chalk.opacity(0.36))
                    .frame(width: 13, height: 4)
                Spacer()
                RoundedRectangle(cornerRadius: 2)
                    .fill(AppTheme.chalk.opacity(0.30))
                    .frame(width: 26, height: 9)
            }
            .padding(.horizontal, 8)
            .offset(y: -4)
        }
        .frame(height: 8)
        .padding(.horizontal, 6)
    }

    /// The eye chart on the side wall. It belongs to the subject, and it goes soft too.
    private func eyeChart(w: CGFloat, h: CGFloat) -> some View {
        let cw = w * 0.23 * perspective
        let rows: [(String, CGFloat)] = [
            ("E", 0.30),
            ("E E", 0.185),
            ("E E E", 0.125),
            ("E E E E", 0.085),
            ("E E E E E", 0.056)
        ]

        return VStack(spacing: cw * 0.030) {
            ForEach(0..<5, id: \.self) { index in
                Text(rows[index].0)
                    .font(.system(size: cw * rows[index].1, weight: .bold, design: .monospaced))
            }
        }
        .foregroundColor(AppTheme.ink.opacity(0.70))
        .frame(width: cw)
        .padding(.vertical, cw * 0.09)
        .background(AppTheme.chalk.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .overlay(
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(AppTheme.ink.opacity(0.12), lineWidth: 0.6)
        )
        .blur(radius: defocus.radius(at: Defocus.Distance.wallChart, width: w))
        .position(x: receded(w * 0.805, of: w), y: receded(h * 0.215, of: h))
    }

    /// The wall timetable. It gives the empty wall a second thing to be.
    private func timetable(w: CGFloat, h: CGFloat) -> some View {
        let tw = w * 0.112 * perspective
        let th = h * 0.088 * perspective

        return VStack(alignment: .leading, spacing: th * 0.13) {
            ForEach(0..<5, id: \.self) { index in
                HStack(spacing: tw * 0.07) {
                    Rectangle()
                        .fill(AppTheme.ink.opacity(0.26))
                        .frame(width: tw * (0.38 - CGFloat(index) * 0.030), height: 1.6)
                    Rectangle()
                        .fill(AppTheme.ink.opacity(0.13))
                        .frame(width: tw * 0.20, height: 1.6)
                }
            }
        }
        .padding(.horizontal, tw * 0.12)
        .padding(.top, th * 0.14)
        .frame(width: tw, height: th, alignment: .topLeading)
        .background(AppTheme.paper)
        .overlay(
            Rectangle()
                .strokeBorder(AppTheme.ink.opacity(0.10), lineWidth: 0.6)
        )
        .blur(radius: defocus.radius(at: Defocus.Distance.wallChart, width: w))
        // Right-aligned with the eye chart above it, and low enough that the two
        // cards no longer touch. They used to overlap by a few points, which at
        // row 7's blur turned into one white smear with two centres.
        .position(x: receded(w * 0.862, of: w), y: receded(h * 0.405, of: h))
    }

    // MARK: - Front of the room

    private func teacherDesk(w: CGFloat, h: CGFloat) -> some View {
        let deskW = w * 0.24 * perspective
        let topH = h * 0.020
        let bodyH = h * 0.052
        let legH = h * 0.030
        let legW = w * 0.013
        let totalH = topH + bodyH + legH
        let floorY = h * 0.585

        return ZStack(alignment: .top) {
            // Legs run from under the top down to the floor, and a cross bar
            // keeps the whole thing from reading as a floating slab.
            ZStack(alignment: .top) {
                HStack {
                    Rectangle()
                        .fill(AppTheme.wood)
                        .frame(width: legW, height: bodyH + legH)
                    Spacer()
                    Rectangle()
                        .fill(AppTheme.wood)
                        .frame(width: legW, height: bodyH + legH)
                }
                .frame(width: deskW * 0.78)
                .offset(y: topH)

                Rectangle()
                    .fill(AppTheme.wood.opacity(0.72))
                    .frame(width: deskW * 0.78, height: 2.5)
                    .offset(y: topH + (bodyH + legH) * 0.70)
            }

            VStack(spacing: 0) {
                Rectangle()
                    .fill(AppTheme.woodLight)
                    .frame(height: topH)

                ZStack(alignment: .top) {
                    Rectangle()
                        .fill(AppTheme.desk)
                    VStack(spacing: bodyH * 0.20) {
                        Rectangle()
                            .fill(AppTheme.wood.opacity(0.20))
                            .frame(height: 1)
                        Rectangle()
                            .fill(AppTheme.wood.opacity(0.20))
                            .frame(height: 1)
                    }
                    .padding(.top, bodyH * 0.26)
                }
                .frame(height: bodyH)
            }
            .frame(width: deskW)

            // a stack of exercise books on the desk
            HStack(spacing: 3) {
                Rectangle()
                    .fill(AppTheme.notebook)
                    .frame(width: deskW * 0.16, height: 4)
                Rectangle()
                    .fill(AppTheme.notebook.opacity(0.85))
                    .frame(width: deskW * 0.16, height: 4)
                Rectangle()
                    .fill(AppTheme.chalk.opacity(0.65))
                    .frame(width: deskW * 0.09, height: 3)
            }
            .offset(y: -4)
        }
        .frame(width: deskW, height: totalH)
        .position(x: receded(w * 0.34, of: w), y: floorY - totalH / 2)
    }

    private func deskRow(slot: Int, w: CGFloat, h: CGFloat) -> some View {
        let widths: [CGFloat] = [0.42, 0.58, 0.76]

        // Height first, position second. Both are measurements now.
        //
        // Off a 2064×2752 screenshot: the board's lower edge lands at 40.7% of
        // the frame in September and 43.0% in December, while the nearest
        // head's top landed at 61.6% — twenty-one per cent of the picture was
        // empty wall, and the occlusion check scored 0.0% against an 8%
        // requirement.
        //
        // Moving the rows up did not fix it, because position was never the
        // problem: the silhouettes were about 0.06 of the frame tall. A person
        // seated a metre and a half away with their head three quarters of a
        // metre above the desk cannot be that small — size is what puts a head
        // in front of the board. So each row is given a real height, and its
        // position is derived from where its desk surface sits.
        let deskY: [CGFloat] = [0.545, 0.565, 0.585]   // surface, per row
        // Sized from the reveal instead of from the complaint.
        //
        // At 0.21 the nearest row covered 44% of the board's lower band — in
        // the December shot the board was effectively gone, and in the reveal
        // shot, where the whole point is that the equation becomes readable,
        // it was still half hidden behind two shapes. Occlusion that hides the
        // thing the next scene exists to show is not the mechanic any more.
        //
        // These put every row's top at about 41% of the frame: a few per cent
        // into a board whose lower edge sits at 40.7-43%, so the heads are in
        // the way without being the picture.
        let personH: [CGFloat] = [0.115, 0.140, 0.165]

        // Target: 10-15% of the board's lower band, at both acts. Enough that
        // a head is visibly in the way; not enough to hide an equation that
        // the next scene is built to reveal.
        let bw = w * widths[slot]
        let deskH = h * 0.028
        // `StudentSilhouette` is 0.80 as tall as it is wide, so height is set
        // by handing it the width that produces it.
        let studentW = personH[slot] * h / 0.80
        // The silhouette is lifted clear of the desk surface, so the block is
        // taller than the two pieces added together.
        let blockH = personH[slot] * h + deskH * 0.45

        return ZStack(alignment: .bottom) {
            HStack(spacing: bw * 0.24) {
                StudentSilhouette(width: studentW)
                    .offset(y: -deskH * 0.45)
                StudentSilhouette(width: studentW * 0.96)
                    .offset(y: -deskH * 0.45)
            }

            ZStack(alignment: .top) {
                DeskShape(inset: bw * 0.045)
                    .fill(AppTheme.desk)
                Rectangle()
                    .fill(AppTheme.woodLight)
                    .frame(height: 2.5)
                Rectangle()
                    .fill(AppTheme.wood.opacity(0.16))
                    .frame(height: 2)
                    .offset(y: 2.5)
            }
            .frame(width: bw, height: deskH)
        }
        .frame(width: bw)
        .position(x: w * 0.5, y: deskY[slot] * h - blockH / 2)
    }

    // MARK: - Your desk

    private func yourDesk(w: CGFloat, h: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(AppTheme.woodLight)
                .frame(height: 4)
            Rectangle()
                .fill(AppTheme.desk)
                .offset(y: 4)

            // An open notebook, already waiting. It pays off one scene later.
            RoundedRectangle(cornerRadius: 3)
                .fill(AppTheme.paper)
                .frame(width: w * 0.26, height: h * 0.042)
                .overlay(
                    VStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle()
                                .fill(AppTheme.ink.opacity(0.09))
                                .frame(height: 1)
                        }
                    }
                    .padding(.horizontal, 12)
                )
                .rotationEffect(.degrees(-1.2))
                .offset(x: w * 0.12, y: h * 0.012)

            // a pencil, sharp because it is close
            HStack(spacing: 0) {
                Rectangle()
                    .fill(AppTheme.notebook)
                    .frame(width: w * 0.13, height: 5)
                PencilTip()
                    .fill(AppTheme.inkSoft)
                    .frame(width: 9, height: 5)
            }
            .rotationEffect(.degrees(-4))
            .offset(x: -w * 0.22, y: h * 0.028)
        }
        .frame(width: w, height: h * 0.075)
        .position(x: w * 0.5, y: h * 0.972)
    }
}

struct PencilTip: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
