//
//  Theme.swift
//  Concordancia Biblica
//
//  The app's visual constants, in one place.
//
//  Colours are sampled from the app icon, so the product and its icon share an
//  identity.
//
//  THREE SURFACES, AND NO OTHERS:
//
//    Brand   solid `Brand.blue`, white text        verse panel, hero cards,
//                                                  selected chips
//    Card    secondarySystemGroupedBackground      search results, favourites
//    Page    systemGroupedBackground               everything behind
//
//  There is deliberately no gradient. The icon keeps its cyan→blue sweep, but
//  the UI does not: a gradient means text contrast varies along it, which is
//  what produced a verse panel with black text sitting beside hero cards with
//  white text. One brand surface, one text colour, nothing to drift toward.
//
//  Shape follows size, not screen: `cardRadius` for full-width surfaces,
//  `chipRadius` for anything inline. No capsules.
//
//  Every screen opens with a solid `Brand.blue` header that fills the status
//  bar. System navigation bars are hidden — Liquid Glass over a brand colour
//  was unreliable — and replaced with `BrandHeader`. Reading surfaces below
//  stay neutral; colour behind body text hurts legibility.
//

import SwiftUI

enum Brand {
    /// #07C7FF — the icon's top-left.
    static let cyan = Color(red: 0.027, green: 0.780, blue: 1.000)
    /// #1767F6 — the icon's bottom-right.
    static let blue = Color(red: 0.090, green: 0.404, blue: 0.965)

    /// A translucent blue that keeps its presence in both appearances.
    ///
    /// A fixed opacity can't: 12% blue reads clearly over a light page but
    /// composites to almost pure black over a dark one, which made the
    /// highlighted verse nearly invisible in dark mode.
    private static func tint(light: Double, dark: Double) -> Color {
        Color(UIColor { traits in
            UIColor(blue).withAlphaComponent(
                traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Inline fills — chapter-count pills, unselected chapter chips.
    static let subtleFill = tint(light: 0.12, dark: 0.26)

    /// The verse you navigated to, in the chapter reader and the context
    /// section. Deliberately stronger than `subtleFill`: this one has to be
    /// findable at a glance, the other is just a quiet backdrop.
    ///
    /// Blue, not cyan: every other accent in the app is blue, and a cyan
    /// highlight sitting next to blue pills read as a second accent colour.
    static let focusTint = tint(light: 0.16, dark: 0.34)
}

enum Metric {
    /// Any full-width surface: cards, the verse panel.
    static let cardRadius: CGFloat = 14
    /// Anything inline: chips, pills, tints, small controls.
    static let chipRadius: CGFloat = 10
    /// Screen edge padding.
    static let gutter: CGFloat = 16
    static let cardPadding: CGFloat = 14
    /// Vertical gap between cards.
    static let stackGap: CGFloat = 10
    /// Comfortable reading measure — keeps lines from running the full width
    /// of an iPad.
    static let readingWidth: CGFloat = 640
}

// MARK: - Card

private struct VerseCard: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(Metric.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                // In dark mode a drop shadow reads as mud, so the card is
                // separated by a hairline instead.
                RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.08 : 0),
                                  lineWidth: 1)
            )
            .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.06),
                    radius: 6, y: 2)
    }
}

extension View {
    /// The app's primary surface: a neutral, subtly elevated card.
    func verseCard() -> some View {
        modifier(VerseCard())
    }

    /// Expands content to fill full available width on all devices including iPad.
    func readingWidth() -> some View {
        frame(maxWidth: .infinity)
    }
}

// MARK: - Reference label

/// "ANTIGUO TESTAMENTO", "EN CONTEXTO · GÉNESIS 10", "208 VERSÍCULOS…" — the
/// quiet uppercase label above a group.
///
/// Extracted because three screens had each written the same four modifiers
/// by hand, which is exactly how the reference label ended up with two
/// different colours.
struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }
}

/// "GÉNESIS 18:24" — used everywhere a verse reference appears, so references
/// read as one consistent, deliberate element.
///
/// Both variants live here so no screen hand-rolls its own; the verse panel
/// previously did, which is how the label ended up with two different colours.
struct ReferenceLabel: View {
    enum Style {
        /// On a neutral card or page.
        case standard
        /// On the brand surface, where everything is white.
        case onBrand
    }

    let text: String
    var style: Style = .standard

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .textCase(.uppercase)
            .tracking(style == .onBrand ? 1.2 : 0.6)
            .foregroundStyle(style == .onBrand
                             ? AnyShapeStyle(.white.opacity(0.85))
                             : AnyShapeStyle(Brand.blue))
    }
}

// MARK: - Brand header

/// The blue band at the top of every screen. Root tabs use `.large`; pushed
/// screens use `.inline` with a `BrandBackButton`.
struct BrandHeader<Leading: View, Trailing: View>: View {
    enum Style {
        case large
        case inline
    }

    let title: String
    var style: Style = .large
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    init(
        title: String,
        style: Style = .large,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.style = style
        self.leading = leading
        self.trailing = trailing
    }

    var body: some View {
        Group {
            switch style {
            case .large: largeBody
            case .inline: inlineBody
            }
        }
        .background {
            Brand.blue
                .ignoresSafeArea(edges: .top)
        }
    }

    private var largeBody: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(.horizontal, Metric.gutter)
        .padding(.bottom, 14)
    }

    private var inlineBody: some View {
        HStack(spacing: 10) {
            leading()
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 0)
            trailing()
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(.horizontal, Metric.gutter)
        .padding(.vertical, 10)
    }
}

extension BrandHeader where Leading == EmptyView, Trailing == EmptyView {
    init(
        title: String,
        style: Style = .large
    ) {
        self.init(
            title: title,
            style: style,
            leading: { EmptyView() },
            trailing: { EmptyView() }
        )
    }
}

extension BrandHeader where Leading == EmptyView {
    init(
        title: String,
        style: Style = .large,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.init(
            title: title,
            style: style,
            leading: { EmptyView() },
            trailing: trailing
        )
    }
}

extension BrandHeader where Trailing == EmptyView {
    init(
        title: String,
        style: Style = .large,
        @ViewBuilder leading: @escaping () -> Leading
    ) {
        self.init(
            title: title,
            style: style,
            leading: leading,
            trailing: { EmptyView() }
        )
    }
}

struct BrandBackButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
        }
        .accessibilityLabel("Atrás")
    }
}

/// Controls that sit on a white strip directly under the brand header — search
/// fields, segmented pickers, and the like.
struct BrandChromeStrip<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Color(.systemBackground))
    }
}

struct BrandSearchField: View {
    @Binding var text: String
    let prompt: String
    var focus: FocusState<Bool>.Binding?
    var onSubmit: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            Group {
                if let focus {
                    TextField(prompt, text: $text)
                        .focused(focus)
                } else {
                    TextField(prompt, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .onSubmit { onSubmit?() }
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, Metric.gutter)
        .padding(.vertical, 10)
    }
}

extension View {
    /// Wraps a screen with the brand header and hides the system navigation bar.
    func brandScreen<Chrome: View, Leading: View, Trailing: View>(
        title: String,
        style: BrandHeader<Leading, Trailing>.Style = .large,
        @ViewBuilder headerChrome: @escaping () -> Chrome,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) -> some View {
        VStack(spacing: 0) {
            BrandHeader(title: title, style: style, leading: leading, trailing: trailing)
            headerChrome()
            self
        }
        .toolbar(.hidden, for: .navigationBar)
        .statusBarStyle(.lightContent)
    }

    func brandScreen(
        title: String,
        style: BrandHeader<EmptyView, EmptyView>.Style = .large
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: { EmptyView() },
            leading: { EmptyView() },
            trailing: { EmptyView() }
        )
    }

    func brandScreen<Chrome: View>(
        title: String,
        style: BrandHeader<EmptyView, EmptyView>.Style = .large,
        @ViewBuilder headerChrome: @escaping () -> Chrome
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: headerChrome,
            leading: { EmptyView() },
            trailing: { EmptyView() }
        )
    }

    func brandScreen<Trailing: View>(
        title: String,
        style: BrandHeader<EmptyView, Trailing>.Style = .large,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: { EmptyView() },
            leading: { EmptyView() },
            trailing: trailing
        )
    }

    func brandScreen<Chrome: View, Trailing: View>(
        title: String,
        style: BrandHeader<EmptyView, Trailing>.Style = .large,
        @ViewBuilder headerChrome: @escaping () -> Chrome,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: headerChrome,
            leading: { EmptyView() },
            trailing: trailing
        )
    }

    func brandScreen<Leading: View>(
        title: String,
        style: BrandHeader<Leading, EmptyView>.Style = .large,
        @ViewBuilder leading: @escaping () -> Leading
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: { EmptyView() },
            leading: leading,
            trailing: { EmptyView() }
        )
    }

    func brandScreen<Leading: View, Trailing: View>(
        title: String,
        style: BrandHeader<Leading, Trailing>.Style = .large,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) -> some View {
        brandScreen(
            title: title,
            style: style,
            headerChrome: { EmptyView() },
            leading: leading,
            trailing: trailing
        )
    }

    func statusBarStyle(_ style: UIStatusBarStyle) -> some View {
        background(StatusBarStyleController(style: style))
    }
}

private struct StatusBarStyleController: UIViewControllerRepresentable {
    var style: UIStatusBarStyle

    func makeUIViewController(context: Context) -> Controller {
        Controller(style: style)
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.style = style
        controller.setNeedsStatusBarAppearanceUpdate()
    }

    final class Controller: UIViewController {
        var style: UIStatusBarStyle

        init(style: UIStatusBarStyle) {
            self.style = style
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override var preferredStatusBarStyle: UIStatusBarStyle { style }
    }
}
