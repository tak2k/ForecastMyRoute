import SwiftUI
import UIKit

/// Bootstrap 5.3 semantic color palette and reusable SwiftUI UI primitives
/// with full Light & Dark mode support.
enum BSColor {
    // Core semantic colors (Bootstrap 5.3)
    static let primary = Color(red: 13 / 255, green: 110 / 255, blue: 253 / 255)      // #0D6EFD
    static let secondary = Color(red: 108 / 255, green: 117 / 255, blue: 125 / 255)   // #6C757D
    static let success = Color(red: 25 / 255, green: 135 / 255, blue: 84 / 255)       // #198754
    static let info = Color(red: 13 / 255, green: 202 / 255, blue: 240 / 255)         // #0DCAF0
    static let warning = Color(red: 255 / 255, green: 193 / 255, blue: 7 / 255)       // #FFC107
    static let danger = Color(red: 220 / 255, green: 53 / 255, blue: 69 / 255)        // #DC3545
    static let indigo = Color(red: 102 / 255, green: 16 / 255, blue: 242 / 255)       // #6610F2
    static let orange = Color(red: 253 / 255, green: 126 / 255, blue: 20 / 255)       // #FD7E14
    static let dark = Color(red: 33 / 255, green: 37 / 255, blue: 41 / 255)           // #212529
    static let light = Color(red: 248 / 255, green: 249 / 255, blue: 250 / 255)       // #F8F9FA

    // Adaptive Bootstrap 5.3 surfaces & borders
    static let bodyBackground = adaptive(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),                 // #FFFFFF
        dark: UIColor(red: 33 / 255, green: 37 / 255, blue: 41 / 255, alpha: 1.0)    // #212529
    )

    static let tertiaryBackground = adaptive(
        light: UIColor(red: 248 / 255, green: 249 / 255, blue: 250 / 255, alpha: 1.0), // #F8F9FA
        dark: UIColor(red: 43 / 255, green: 48 / 255, blue: 53 / 255, alpha: 1.0)      // #2B3035
    )

    static let secondaryBackground = adaptive(
        light: UIColor(red: 233 / 255, green: 236 / 255, blue: 239 / 255, alpha: 1.0), // #E9ECEF
        dark: UIColor(red: 52 / 255, green: 58 / 255, blue: 64 / 255, alpha: 1.0)      // #343A40
    )

    static let border = adaptive(
        light: UIColor(red: 222 / 255, green: 226 / 255, blue: 230 / 255, alpha: 1.0), // #DEE2E6
        dark: UIColor(red: 73 / 255, green: 80 / 255, blue: 87 / 255, alpha: 1.0)      // #495057
    )

    static let navbarBackground = adaptive(
        light: UIColor(red: 33 / 255, green: 37 / 255, blue: 41 / 255, alpha: 1.0),    // #212529 (navbar-dark bg-dark)
        dark: UIColor(red: 24 / 255, green: 27 / 255, blue: 31 / 255, alpha: 1.0)
    )

    static let bodyText = adaptive(
        light: UIColor(red: 33 / 255, green: 37 / 255, blue: 41 / 255, alpha: 1.0),    // #212529
        dark: UIColor(red: 222 / 255, green: 226 / 255, blue: 230 / 255, alpha: 1.0)   // #DEE2E6
    )

    static let mutedText = adaptive(
        light: UIColor(red: 108 / 255, green: 117 / 255, blue: 125 / 255, alpha: 1.0), // #6C757D
        dark: UIColor(red: 173 / 255, green: 181 / 255, blue: 189 / 255, alpha: 1.0)   // #ADB5BD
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
        case .warning, .info: return BSColor.dark
        case .light: return BSColor.bodyText
        default: return .white
        }
    }

    var subtleBackground: Color {
        fillColor.opacity(0.14)
    }

    var subtleBorder: Color {
        fillColor.opacity(0.38)
    }

    var subtleForeground: Color {
        switch self {
        case .warning: return Color(red: 153 / 255, green: 116 / 255, blue: 4 / 255)
        case .info: return Color(red: 5 / 255, green: 120 / 255, blue: 145 / 255)
        case .light: return BSColor.bodyText
        default: return fillColor
        }
    }
}

enum BSRadius {
    static let sm: CGFloat = 4
    static let md: CGFloat = 6
    static let lg: CGFloat = 8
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
        case .sm: return 10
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
                    ? (configuration.isPressed ? variant.fillColor.opacity(0.12) : BSColor.bodyBackground)
                    : variant.fillColor.opacity(configuration.isPressed ? 0.85 : 1.0),
                in: RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                    .stroke(
                        variant == .light ? BSColor.border : variant.fillColor,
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
                    .font(.caption2.weight(.bold))
            }
            Text(text)
                .font(.caption2.weight(.bold))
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
                .font(.subheadline.weight(.bold))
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
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

// MARK: - Bootstrap Progress Bar (.progress / .progress-bar)

struct BSProgressBar: View {
    let value: Double // 0...100
    let color: Color
    var height: CGFloat = 10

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
