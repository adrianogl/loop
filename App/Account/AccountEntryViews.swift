import SwiftUI

private typealias E = AccountEntryConstants

struct AccountEntryWordmark: View {
    var large = false

    var body: some View {
        LoopWordmark(size: large ? E.wordmarkLarge : E.wordmarkSmall)
            .padding(.top, large ? E.largeMarkTop : E.smallMarkTop)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AccountEntryTopBar: View {
    var trailing: String?
    let back: () -> Void

    var body: some View {
        HStack {
            Button(action: back) {
                Image(systemName: E.backSymbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .frame(width: E.minTap, height: E.minTap, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(E.back)
            Spacer()
            if let trailing {
                Text(trailing).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(height: E.topBarHeight)
    }
}

struct AccountEntryFooter: View {
    let prompt: String
    let link: String
    let action: () -> Void

    var body: some View {
        HStack {
            Text(prompt).foregroundStyle(BrandColors.dim)
            Spacer()
            Button(link, action: action)
                .fontWeight(.semibold)
                .foregroundStyle(BrandColors.accent)
                .buttonStyle(.plain)
                .frame(minHeight: E.minTap)
                .contentShape(Rectangle())
        }
        .font(.footnote)
    }
}

struct AccountEntryMessage: View {
    let error: String?
    var notice: String?

    var body: some View {
        if let error {
            DSResultLine(tone: AccountEntryText.tone(for: error), text: error)
        } else if let notice {
            DSResultLine(tone: .good, text: notice)
        }
    }
}

struct AccountEntryScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: E.sectionSpacing) { content }
                .frame(maxWidth: AccountConstants.formMaxWidth)
                .padding(.horizontal, E.horizontalPadding)
                .padding(.bottom, E.bottomPadding)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(BrandBackground())
    }
}
