import SwiftUI

/// The room has one light, and it is the window on the left wall.
///
/// Everything that stands on the floor throws its shadow down and to the right,
/// and the length of that shadow is a function of how tall the thing is. That is
/// the entire rule. It sounds too simple to be worth a file, but the failure it
/// prevents is the most common one in hand-built 2D scenes: each object gets a
/// shadow chosen by eye, one of them points left, and the room stops being a
/// room. Nothing about that error is visible in code review and everything about
/// it is visible in the picture.
///
/// `docs/plan/ART_CONTRACT.md` §2. Guard G04 enforces the direction.
enum LightRig {

    /// Shadow offset per unit of object height, in points per unit at a
    /// 360 pt canvas — the width of the narrowest device this runs on. A
    /// 0.16-high desk pushes its shadow about 10 pt.
    static let offsetPerHeight: CGFloat = 0.28

    /// What the offsets above are quoted at. Larger canvases scale up.
    static let referenceWidth: CGFloat = 360

    /// Shadow length scales with height, so a tall object reads as further
    /// from the floor than a short one. This is the only thing that
    /// distinguishes "a head" from "a box" without drawing a floor.
    static let radiusPerHeight: CGFloat = 14

    /// The floor is not black. A shadow in a lit room is the floor colour with
    /// the light taken out, and never more than a fifth of the way down —
    /// beyond that the object looks like it is hovering over a hole.
    static let maxOpacity: CGFloat = 0.22
}

/// A shadow cast by something standing on the floor.
///
/// `height` is the object's height as a fraction of the canvas height — the same
/// units the scene already uses for `w` and `h`. Everything else follows from it,
/// which is the point: there is no way to pass this modifier a shadow that
/// disagrees with the light.
struct ContactShadow: ViewModifier {
    var height: CGFloat
    var strength: CGFloat = 1
    var canvasWidth: CGFloat = LightRig.referenceWidth

    func body(content: Content) -> some View {
        let lift = max(0.02, min(1, height))
        let reach = lift * LightRig.offsetPerHeight * canvasWidth
        return content.shadow(
            color: AppTheme.ink.opacity(
                min(LightRig.maxOpacity, 0.06 + lift * 0.5) * strength
            ),
            radius: min(6, 1.2 + lift * LightRig.radiusPerHeight),
            x: reach,
            y: reach
        )
    }
}

extension View {
    /// Shadow for something resting on the floor. See `LightRig`.
    func contactShadow(
        height: CGFloat,
        strength: CGFloat = 1,
        canvasWidth: CGFloat = LightRig.referenceWidth
    ) -> some View {
        modifier(ContactShadow(height: height, strength: strength, canvasWidth: canvasWidth))
    }
}
