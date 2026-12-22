import SwiftUI
import UIKit

/// Refined Bootstrap 5.3 design system with a polished executive palette
/// (Midnight Slate, Deep Sapphire, Forest Teal, Burnished Amber, and Crimson)
/// supporting both Light and Dark mode.
enum BSColor {
    // Refined semantic colors
    static let primary = adaptive(
        light: UIColor(red: 29 / 255, green: 78 / 255, blue: 216 / 255, alpha: 1.0),    // #1D4ED8 Deep Sapphire
        dark: UIColor(red: 59 / 255, green: 130 / 255, blue: 246 / 255, alpha: 1.0)    // #3B82F6 Luminous Cobalt
    )
    static let secondary = adaptive(
        light: UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1.0),   // #475569 Slate 600
        dark: UIColor(red: 148 / 255, green: 163 / 255, blue: 184 / 255, alpha: 1.0)   // #94A3B8 Slate 400
    )
    static let success = adaptive(
        light: UIColor(red: 15 / 255, green: 118 / 255, blue: 110 / 255, alpha: 1.0),  // #0F766E Forest Teal
        dark: UIColor(red: 20 / 255, green: 184 / 255, blue: 166 / 255, alpha: 1.0)    // #14B8A6 Teal 500
    )
    static let info = adaptive(
        light: UIColor(red: 2 / 255, green: 132 / 255, blue: 199 / 255, alpha: 1.0),   // #0284C7 Steel Sky
        dark: UIColor(red: 56 / 255, green: 189 / 255, blue: 248 / 255, alpha: 1.0)    // #38BDF8 Sky 400
    )
    static let warning = adaptive(
        light: UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1.0),   // #D97706 Burnished Amber
        dark: UIColor(red: 245 / 255, green: 158 / 255, blue: 11 / 255, alpha: 1.0)    // #F59E0B Amber 500
    )
    static let danger = adaptive(
        light: UIColor(red: 190 / 255, green: 18 / 255, blue: 60 / 255, alpha: 1.0),   // #BE123C Deep Crimson
        dark: UIColor(red: 244 / 255, green: 63 / 255, blue: 94 / 255, alpha: 1.0)     // #F43F5E Rose 500
    )
    static let indigo = adaptive(
        light: UIColor(red: 67 / 255, green: 56 / 255, blue: 202 / 255, alpha: 1.0),   // #4338CA Slate Indigo
        dark: UIColor(red: 129 / 255, green: 140 / 255, blue: 248 / 255, alpha: 1.0)   // #818CF8 Indigo 400
    )
    static let orange = adaptive(
        light: UIColor(red: 194 / 255, green: 65 / 255, blue: 12 / 255, alpha: 1.0),   // #C2410C Terracotta Copper
        dark: UIColor(red: 251 / 255, green: 146 / 255, blue: 60 / 255, alpha: 1.0)    // #FB923C Orange 400
    )
    static let dark = Color(red: 15 / 255, green: 23 / 255, blue: 42 / 255)            // #0F172A Midnight Slate
    static let light = Color(red: 244 / 255, green: 246 / 255, blue: 249 / 255)        // #F4F6F9 Cool Alabaster

    // Adaptive surfaces & hairline borders
    static let bodyBackground = adaptive(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),                   // #FFFFFF
        dark: UIColor(red: 17 / 255, green: 24 / 255, blue: 39 / 255, alpha: 1.0)      // #111827 Slate 900
    )

    static let tertiaryBackground = adaptive(
        light: UIColor(red: 244 / 255, green: 246 / 255, blue: 249 / 255, alpha: 1.0), // #F4F6F9
        dark: UIColor(red: 26 / 255, green: 34 / 255, blue: 52 / 255, alpha: 1.0)      // #1A2234
    )

    static let secondaryBackground = adaptive(
        light: UIColor(red: 233 / 255, green: 238 / 255, blue: 245 / 255, alpha: 1.0), // #E9EEF5
        dark: UIColor(red: 36 / 255, green: 48 / 255, blue: 68 / 255, alpha: 1.0)      // #243044
    )

    static let border = adaptive(
        light: UIColor(red: 216 / 255, green: 224 / 255, blue: 235 / 255, alpha: 1.0), // #D8E0EB
        dark: UIColor(red: 45 / 255, green: 59 / 255, blue: 82 / 255, alpha: 1.0)      // #2D3B52
    )

    static let navbarBackground = adaptive(
        light: UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1.0),    // #0F172A Midnight Slate
        dark: UIColor(red: 11 / 255, green: 17 / 255, blue: 32 / 255, alpha: 1.0)      // #0B1120 Obsidian Slate
    )

    static let bodyText = adaptive(
        light: UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1.0),    // #0F172A
        dark: UIColor(red: 241 / 255, green: 245 / 255, blue: 249 / 255, alpha: 1.0)   // #F1F5F9
    )

    static let mutedText = adaptive(
        light: UIColor(red: 82 / 255, green: 96 / 255, blue: 117 / 255, alpha: 1.0),   // #526075
        dark: UIColor(red: 148 / 255, green: 163 / 255, blue: 184 / 255, alpha: 1.0)   // #94A3B8
    )

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

enum BSVariant {
    case primary
    case secondary
    case success
    case info
    case warning
    case danger
    case dark
    case light

    var fillColor: Color {
        switch self {
        case .primary: return BSColor.primary
        case .secondary: return BSColor.secondary
        case .success: return BSColor.success
        case .info: return BSColor.info
        case .warning: return BSColor.warning
        case .danger: return BSColor.danger
        case .dark: return BSColor.dark
        case .light: return BSColor.tertiaryBackground
        }
    }

    var foregroundOnSolid: Color {
        switch self {
        case .light: return BSColor.bodyText
        default: return .white
        }
    }

    var subtleBackground: Color {
        fillColor.opacity(0.11)
    }

    var subtleBorder: Color {
        fillColor.opacity(0.32)
    }

    var subtleForeground: Color {
        switch self {
        case .warning: return Color(red: 161 / 255, green: 85 / 255, blue: 7 / 255)
        case .info: return Color(red: 3 / 255, green: 105 / 255, blue: 161 / 255)
        case .light: return BSColor.bodyText
        default: return fillColor
        }
    }
}

enum BSRadius {
    static let sm: CGFloat = 5
    static let md: CGFloat = 7
    static let lg: CGFloat = 10
    static let pill: CGFloat = 999
}

// MARK: - Bootstrap Button Style (.btn / .btn-outline-*)

enum BSButtonSize {
    case sm
    case md
    case lg

    var verticalPadding: CGFloat {
        switch self {
        case .sm: return 6
        case .md: return 9
        case .lg: return 12
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .sm: return 11
        case .md: return 14
        case .lg: return 18
        }
    }

    var font: Font {
        switch self {
        case .sm: return .caption.weight(.semibold)
        case .md: return .subheadline.weight(.semibold)
        case .lg: return .body.weight(.semibold)
        }
    }
}

struct BSButtonStyle: ButtonStyle {
    let variant: BSVariant
    var outlined: Bool = false
    var size: BSButtonSize = .md
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(size.font)
            .foregroundStyle(outlined ? variant.fillColor : variant.foregroundOnSolid)
            .padding(.vertical, size.verticalPadding)
            .padding(.horizontal, size.horizontalPadding)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                outlined
                    ? (configuration.isPressed ? variant.fillColor.opacity(0.10) : BSColor.bodyBackground)
                    : variant.fillColor.opacity(configuration.isPressed ? 0.86 : 1.0),
                in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                    .stroke(
                        variant == .light ? BSColor.border : variant.fillColor.opacity(outlined ? 0.75 : 1.0),
                        lineWidth: 1
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.99 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Bootstrap Badge (.badge)

struct BSBadge: View {
    let text: String
    var icon: String? = nil
    var variant: BSVariant = .primary
    var subtle: Bool = false
    var pill: Bool = true

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(subtle ? variant.subtleForeground : variant.foregroundOnSolid)
        .padding(.horizontal, pill ? 9 : 7)
        .padding(.vertical, 4)
        .background(
            subtle ? variant.subtleBackground : variant.fillColor,
            in: RoundedRectangle(cornerRadius: pill ? BSRadius.pill : BSRadius.sm, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: pill ? BSRadius.pill : BSRadius.sm, style: .continuous)
                .stroke(subtle ? variant.subtleBorder : Color.clear, lineWidth: 1)
        )
    }
}

// MARK: - Bootstrap Alert Banner (.alert)

struct BSAlertBanner: View {
    let variant: BSVariant
    let title: String
    var message: String? = nil
    var icon: String = "exclamationmark.triangle.fill"
    var trailingChevron: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(variant.subtleForeground)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(variant.subtleForeground)
                if let message, !message.isEmpty {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(BSColor.bodyText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            if trailingChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(variant.subtleForeground)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(variant.subtleBackground, in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .stroke(variant.subtleBorder, lineWidth: 1)
        )
    }
}

// MARK: - Bootstrap Card (.card with optional .card-header)

struct BSCard<Content: View>: View {
    let headerTitle: String?
    let headerIcon: String?
    let content: Content

    init(
        headerTitle: String? = nil,
        headerIcon: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.headerTitle = headerTitle
        self.headerIcon = headerIcon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let headerTitle {
                HStack(spacing: 8) {
                    if let headerIcon {
                        Image(systemName: headerIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BSColor.primary)
                    }
                    Text(headerTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BSColor.bodyText)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(BSColor.tertiaryBackground)

                Divider()
                    .overlay(BSColor.border)
            }

            content
        }
        .background(BSColor.bodyBackground)
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
                .stroke(BSColor.border, lineWidth: 1)
        )
        .shadow(color: BSColor.dark.opacity(0.08), radius: 8, y: 3)
    }
}

// MARK: - Bootstrap Progress Bar (.progress / .progress-bar)

struct BSProgressBar: View {
    let value: Double // 0...100
    let color: Color
    var height: CGFloat = 9

    var body: some View {
        GeometryReader { geo in
            let fraction = min(1.0, max(0.0, value / 100.0))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
                    .fill(BSColor.secondaryBackground)
                RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
                    .fill(color)
                    .frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Bootstrap Input Group (.input-group)

struct BSInputGroup<Field: View>: View {
    let icon: String
    let iconColor: Color
    let field: Field
    let clearAction: (() -> Void)?

    init(
        icon: String,
        iconColor: Color = BSColor.secondary,
        clearAction: (() -> Void)? = nil,
        @ViewBuilder field: () -> Field
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.clearAction = clearAction
        self.field = field()
    }

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                BSColor.tertiaryBackground
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 40, height: 42)

            Rectangle()
                .fill(BSColor.border)
                .frame(width: 1, height: 42)

            field
                .padding(.horizontal, 12)
                .frame(height: 42)

            if let clearAction {
                Button(action: clearAction) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(BSColor.mutedText)
                        .padding(.trailing, 10)
                }
                .buttonStyle(.plain)
            }
        }
        .background(BSColor.bodyBackground)
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .stroke(BSColor.border, lineWidth: 1)
        )
    }
}
