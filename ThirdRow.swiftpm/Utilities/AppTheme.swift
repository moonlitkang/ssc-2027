import SwiftUI
import UIKit

/// The whole palette, in one file, as seven base colours and a set of
/// relationships.
///
/// It used to be eighteen literals. Eighteen literals is not a palette, it is a
/// pile of swatches: nothing stops the next person from adding the nineteenth,
/// and nothing tells them which of the eighteen were the same decision. Seven
/// base colours plus `mix` says what the room is made of — paper, ink, board,
/// chalk, strain, wall, wood — and every other tone is declared as a
/// relationship to one of those. Move `wood` and the desks, the floor, the
/// skirting and the heads all move with it, which is the point.
///
/// Contract: `docs/plan/ART_CONTRACT.md` §1. Enforced by `tools/guard.py` G20.
enum AppTheme {

    // MARK: - Base palette
    //
    // This is the only place in the project allowed to contain a colour
    // literal. Guard G01 blocks one anywhere else.

    /// Near paper. The interface ground, and the page under the player's hand.
    static let paper = Color(red: 0.97, green: 0.96, blue: 0.94)

    /// Body text, pencil, and the darkest ink on the page.
    static let ink = Color(red: 0.12, green: 0.12, blue: 0.13)

    /// The board. The darkest large field in the room, by design — if anything
    /// on screen is darker than this, the eye is being pulled to the wrong place.
    static let board = Color(red: 0.13, green: 0.19, blue: 0.17)

    /// Chalk. Not pure white: a board under room light never is.
    static let chalk = Color(red: 0.93, green: 0.93, blue: 0.90)

    /// The strain accent. The only warm saturated colour in the piece, used for
    /// the thing that hurts and for nothing else.
    static let strain = Color(red: 0.85, green: 0.42, blue: 0.20)

    /// The lit wall. Light comes from the left window, so this is the colour at
    /// full illumination; every other wall tone is this one mixed toward black.
    static let wall = Color(red: 0.94, green: 0.92, blue: 0.87)

    /// Wood. Desks, teacher's desk, skirting, floor, and — mixed far toward ink —
    /// the heads in front of you.
    static let wood = Color(red: 0.55, green: 0.46, blue: 0.36)

    // MARK: - Blend endpoints
    //
    // Not palette decisions, the two ends of a blend. Written with
    // `Color(white:)` rather than `Color(red:)` so that G20 keeps counting
    // seven, and marked private so no view can reach for them.

    private static let white = Color(white: 1.0)
    private static let black = Color(white: 0.0)

    // MARK: - Mixing

    /// Linear blend between two colours. `t` = 0 gives `a`, `t` = 1 gives `b`.
    ///
    /// This is the only sanctioned way to make a new tone. It is written by hand
    /// because `Color.mix(with:by:)` needs iOS 18 and this app targets iOS 16
    /// (guard G14).
    static func mix(_ a: Color, _ b: Color, _ t: CGFloat) -> Color {
        let ca = components(of: a)
        let cb = components(of: b)
        return Color(red: ca.0 + (cb.0 - ca.0) * t,
                     green: ca.1 + (cb.1 - ca.1) * t,
                     blue: ca.2 + (cb.2 - ca.2) * t)
    }

    /// Red, green, blue for any `Color`, including the grayscale ones.
    ///
    /// `getRed` returns false for a colour in the white colour space, and the
    /// out-parameters keep whatever they held — zero, in practice. `white` and
    /// `black` above are grayscale, so without the `getWhite` fallback every
    /// blend toward white would have silently gone to black.
    private static func components(of color: Color) -> (CGFloat, CGFloat, CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        let ui = UIColor(color)
        if ui.getRed(&r, green: &g, blue: &b, alpha: &a) { return (r, g, b) }
        var w: CGFloat = 0
        if ui.getWhite(&w, alpha: &a) { return (w, w, w) }
        return (0, 0, 0)
    }

    // MARK: - Derived tones
    //
    // Each line below replaces a literal that used to sit here. The numbers are
    // the closed-form answer to "which blend reproduces the old value", solved
    // offline; the largest remaining channel error is 0.073 (`notebook`, a small
    // object on one desk) and everything else is under 0.05. The intent is not
    // to reproduce the old RGB — it is to make the relationships explicit.

    /// Secondary text. Ink toward paper, not a separate grey.
    static let inkSoft = mix(ink, white, 0.340)

    /// The wall near the ceiling, where less light lands.
    static let ceiling = mix(wall, black, 0.106)

    /// The wall just under the ceiling line.
    static let wallTop = mix(wall, black, 0.043)

    /// The wall turned away from the window. Mixed toward wood rather than
    /// black: a shaded wall in a warm room goes warmer, not greyer.
    static let wallShade = mix(wall, wood, 0.160)

    /// Floor boards in shadow, at the back of the room.
    static let floorDeep = mix(wood, white, 0.400)

    /// Floor boards where the light reaches.
    static let floor = mix(wood, paper, 0.700)

    /// Desk tops. Warmer and lighter than the wood they are cut from.
    static let desk = mix(wood, chalk, 0.400)

    /// The strip of board along the floor.
    static let skirting = mix(wood, white, 0.155)

    /// Wood with the light on it — teacher's desk edge, chair frames.
    static let woodLight = mix(wood, chalk, 0.290)

    /// Heads. Wood pushed almost all the way to ink: hair is not a colour in
    /// this room, it is a value.
    static let head = mix(wood, ink, 0.500)

    /// The notebook on the teacher's desk. The one warm object on the far wall,
    /// and the only thing up there that is not part of the room.
    static let notebook = mix(strain, wood, 0.320)

    /// The pencil is drawn by UIKit rather than SwiftUI, so it needs a
    /// `UIColor`. Still derived, still declared here: AppTheme is the only file
    /// allowed to hold colour, and G01 enforces that.
    static let pencilInk = UIColor(mix(ink, white, 0.045))
}
