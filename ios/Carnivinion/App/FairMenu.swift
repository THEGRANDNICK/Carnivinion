import SwiftUI

/// One row of a fairground menu (web `.langrow`): a title, an optional line under it; the current one is red.
struct FairChoice: Identifiable {
    /// Also the row's accessibility identifier, for the UI tests.
    var id: String
    var title: String
    var detail = ""
    var current = false
    var danger = false
    var enabled = true
    var action: () -> Void
}

/// A small parchment sheet as tall as what it holds (web `openSheet`): the title and the ✕ on top, then the content.
struct FairSmallSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 240

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                HStack(alignment: .center, spacing: Theme.Space.m) {
                    SheetTitle(title: title).frame(maxWidth: .infinity, alignment: .leading)
                    CloseButton { dismiss() }
                }
                content
            }
            .padding(Theme.Space.l)
            .background(GeometryReader { Color.clear.preference(key: FairSheetHeight.self, value: $0.size.height) })
        }
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(FairSheetHeight.self) { height = $0 }
        .foregroundStyle(Theme.text)
        .presentationDetents([.height(height)])
        .presentationBackground(Theme.surface)
        .presentationCornerRadius(16)
    }
}

private struct FairSheetHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The rows of a fairground menu; tapping one closes the sheet, and its action runs once the sheet is gone,
/// so it may open the next sheet.
struct FairMenuSheet: View {
    let title: String
    let choices: [FairChoice]
    let pick: (FairChoice) -> Void

    var body: some View {
        FairSmallSheet(title: title) {
            VStack(spacing: Theme.Space.s) {
                ForEach(choices) { choice in
                    Button { FairAudio.shared.play(.tap); pick(choice) } label: { row(choice) }
                        .buttonStyle(.plain)
                        .disabled(!choice.enabled)
                        .accessibilityAddTraits(choice.current ? .isSelected : [])
                        .accessibilityIdentifier(choice.id)
                }
            }
        }
    }

    private func row(_ choice: FairChoice) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(choice.title).font(.text(16.5, relativeTo: .body).weight(.bold))
            if !choice.detail.isEmpty {
                Text(choice.detail).font(.text(14, relativeTo: .subheadline))
                    .foregroundStyle(choice.current ? Theme.paleGold : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(choice.current ? Color.white : choice.danger ? Theme.redText : Theme.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 13)
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 12).fill(choice.current ? Theme.red : Theme.sunk))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .opacity(choice.enabled ? 1 : 0.45)
    }
}

private struct FairMenu: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let choices: () -> [FairChoice]
    @State private var picked: FairChoice?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            let action = picked?.action
            picked = nil
            action?()
        }, content: {
            FairMenuSheet(title: title, choices: choices()) { choice in
                picked = choice
                isPresented = false
            }
        })
    }
}

extension View {
    /// The fairground's menu instead of the system one (web `openSheet` with a list of rows).
    func fairMenu(_ isPresented: Binding<Bool>, title: String, choices: @escaping () -> [FairChoice]) -> some View {
        modifier(FairMenu(isPresented: isPresented, title: title, choices: choices))
    }
}

/// The ✕ of every sheet and page of its own (#35, D17): red on a sunk disc, 44 points to tap.
struct CloseButton: View {
    var id = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).accessibilityHidden(true)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.sunk))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.redText)
        .accessibilityLabel(t("closeS"))
        .accessibilityIdentifier(id)
    }
}
