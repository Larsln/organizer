import SwiftUI

/// The colors of the Organizer look; each one has a light and a dark value in the brand asset catalog.
///
/// Paper, surface, ink, line and herb are the house palette shared with Dinnertime. The petrol
/// accent is what makes this app Organizer; it is the asset `AccentColor`, which the system also
/// uses as the tint of every control. Orange is reserved for things that are out.
extension ShapeStyle where Self == Color {
    /// Everything tappable and primary buttons.
    static var accent: Color { Color("AccentColor") }
    /// Background of every screen.
    static var paper: Color { Color("Paper") }
    /// Cards and list rows.
    static var surface: Color { Color("Surface") }
    /// Wells: fields the app draws itself.
    static var sunken: Color { Color("Sunken") }
    /// A see-through fill for fields, chips and quiet buttons; it works on paper, on cards and on glass.
    static var well: Color { Color("Ink").opacity(0.07) }
    /// Hairlines and the borders of cards.
    static var line: Color { Color("Line") }
    /// Text.
    static var ink: Color { Color("Ink") }
    /// Secondary text.
    static var inkMuted: Color { Color("InkMuted") }
    /// Text and icons on the accent.
    static var onAccent: Color { Color("OnAccent") }
    /// Accent-colored text on light surfaces.
    static var accentDeep: Color { Color("AccentDeep") }
    /// Selected chips and code badges.
    static var accentSoft: Color { Color("AccentSoft") }
    /// Marks for "in place".
    static var herb: Color { Color("Herb") }
    /// Background of positive hints.
    static var herbSoft: Color { Color("HerbSoft") }
    /// Everything that is out of its place.
    static var out: Color { Color("Out") }
    /// Background of hints about things that are out.
    static var outSoft: Color { Color("OutSoft") }
    /// Destructive actions and errors.
    static var danger: Color { Color("Danger") }
}
