import SwiftUI

/// Six sizes, and no seventh.
///
/// The project had twelve distinct numeric sizes — 9, 11, 12, 13, 14, 15, 16,
/// 17, 18, 21, 44, 68 — which is not a scale, it is a transcript of decisions
/// made one screen at a time. Nobody chooses 15 over 14 because the piece needs
/// a fifteenth of a point; they choose it because the last screen happened to
/// use 14 and this one needed to feel slightly larger. Four sizes were doing
/// one size's work.
///
/// The six steps are not evenly spaced and should not be. 13 to 15 to 17 is a
/// tight cluster for body text, where a single point is a real difference;
/// 21 to 44 is a jump, because a heading is a different kind of object. Even
/// spacing would make the small end coarse and the large end timid.
///
/// Weight and design stay at the call site. This file constrains *size*, which
/// is what drifts; it does not dictate that a heading must be medium, because
/// that depends on what the heading is doing.
enum TypeScale {

    /// Double, not CGFloat. `CGFloat` is not one of the raw types an enum may
    /// adopt — it is a struct, and the compiler only accepts the literal
    /// numeric types here. The conversion happens once, in `font`.
    enum Step: Double {
        /// Source lines, corner labels, the smallest legal text. 13 rather than
        /// 9: at 9 pt the attribution under the ending's statistic was below
        /// the size at which an iPhone renders text legibly, which makes it
        /// decoration that looks like information.
        case micro = 13

        /// Secondary body, buttons, most of the interface.
        case callout = 15

        /// Body text and anything the player is meant to read without effort.
        case body = 17

        /// Section headings.
        case title = 21

        /// The opening title.
        case display = 44

        /// The ending's counted seconds. Monospaced so the digits do not shift
        /// as they count.
        case numeral = 68
    }

    static func font(
        _ step: Step,
        _ weight: Font.Weight = .regular,
        _ design: Font.Design = .default
    ) -> Font {
        .system(size: CGFloat(step.rawValue), weight: weight, design: design)
    }
}
