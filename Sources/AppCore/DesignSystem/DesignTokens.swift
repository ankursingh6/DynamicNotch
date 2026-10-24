import SwiftUI

// MARK: – Colour tokens

public extension Color {
    /// Primary background for notch pill
    static let notchBackground = Color.black
    /// Accent used for interactive elements
    static let notchAccent     = Color(red: 0.22, green: 0.55, blue: 1.0)
    /// Secondary text
    static let notchSecondary  = Color.white.opacity(0.55)
    /// Destructive
    static let notchDestructive = Color(red: 1.0, green: 0.27, blue: 0.27)
    /// Surface inside expanded panel
    static let notchSurface    = Color.white.opacity(0.08)
    /// Separator
    static let notchDivider    = Color.white.opacity(0.12)
}

// MARK: – Spacing

public enum Spacing {
    public static let xxs: CGFloat =  2
    public static let xs:  CGFloat =  4
    public static let sm:  CGFloat =  8
    public static let md:  CGFloat = 12
    public static let lg:  CGFloat = 16
    public static let xl:  CGFloat = 24
    public static let xxl: CGFloat = 32
}

// MARK: – Corner radii

public enum CornerRadius {
    public static let pill:     CGFloat = 18
    public static let card:     CGFloat = 14
    public static let button:   CGFloat = 8
    public static let tag:      CGFloat = 6
}

// MARK: – Typography

public extension Font {
    static let notchTitle      = Font.system(size: 13, weight: .semibold, design: .rounded)
    static let notchSubtitle   = Font.system(size: 11, weight: .medium,   design: .rounded)
    static let notchBody       = Font.system(size: 12, weight: .regular)
    static let notchCaption    = Font.system(size: 10, weight: .regular)
    static let notchMonospaced = Font.system(size: 14, weight: .medium,   design: .monospaced)
}

// MARK: – Icon sizes

public enum IconSize {
    public static let compact: CGFloat = 14
    public static let small:   CGFloat = 18
    public static let medium:  CGFloat = 22
    public static let large:   CGFloat = 28
}
