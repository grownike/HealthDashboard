import SwiftUI

struct DashboardCard: View {
    let title: String
    let value: String
    let subtitle: String
    var symbolName: String?
    var size: DashboardTileSize = .regular
    var accent: Color = .blue
    @ViewBuilder var detail: () -> AnyView

    init(
        title: String,
        value: String,
        subtitle: String,
        symbolName: String? = nil,
        size: DashboardTileSize = .regular,
        accent: Color = .blue,
        detail: @escaping () -> AnyView = { AnyView(EmptyView()) }
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.size = size
        self.accent = accent
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: size.verticalSpacing) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(size.titleFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(value)
                        .font(.system(size: size.valueFontSize, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                }

                Spacer(minLength: 6)

                if let symbolName {
                    Image(systemName: symbolName)
                        .font(.system(size: size.symbolFontSize, weight: .semibold))
                        .foregroundStyle(accent)
                        .frame(width: size.symbolFrame, height: size.symbolFrame)
                        .background(accent.opacity(0.13), in: Circle())
                }
            }

            if size != .compact {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            detail()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: size.minimumHeight, alignment: .topLeading)
        .padding(size.padding)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.08))
        }
    }
}

private extension DashboardTileSize {
    var minimumHeight: CGFloat {
        switch self {
        case .compact:
            58
        case .regular:
            122
        case .large:
            170
        }
    }

    var padding: CGFloat {
        switch self {
        case .compact:
            10
        case .regular:
            14
        case .large:
            16
        }
    }

    var valueFontSize: CGFloat {
        switch self {
        case .compact:
            24
        case .regular:
            29
        case .large:
            34
        }
    }

    var verticalSpacing: CGFloat {
        switch self {
        case .compact:
            4
        case .regular:
            9
        case .large:
            11
        }
    }

    var titleFont: Font {
        switch self {
        case .compact:
            .caption
        case .regular, .large:
            .subheadline.weight(.semibold)
        }
    }

    var symbolFontSize: CGFloat {
        switch self {
        case .compact:
            13
        case .regular, .large:
            15
        }
    }

    var symbolFrame: CGFloat {
        switch self {
        case .compact:
            28
        case .regular, .large:
            32
        }
    }
}
