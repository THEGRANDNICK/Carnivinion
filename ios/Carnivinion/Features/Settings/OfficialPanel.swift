import SwiftUI

/// The rulebooks' kingdoms that fit the owned boxes, each to put on the table (web `renderSaved` official list);
/// with `daily`, only the kingdom of the day (#88).
struct OfficialSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var daily: RecommendedKingdom?

    var body: some View {
        let list = daily.map { [$0] } ?? model.engine().recommendedForCollection()
        ParchmentSheet(title: t(daily == nil ? "officialT" : "dailyT")) {
            Text(daily == nil ? "\(t("officialHint")) (\(list.count))" : t("dailyHint")).font(.text(15)).foregroundStyle(Theme.muted)
            if list.isEmpty { Text(t("noOfficial")) }
            LazyVStack(spacing: 12) {
                ForEach(list.indices, id: \.self) { index in item(list[index]) }
            }
        }
    }

    private func item(_ kingdom: RecommendedKingdom) -> some View {
        var boxes: [String] = []
        for key in kingdom.s + kingdom.l { if let box = model.boxOf(key), !boxes.contains(box) { boxes.append(box) } }
        let cards = kingdom.s.map(model.cardName).joined(separator: ", ")
            + (kingdom.l.isEmpty ? "" : " | " + kingdom.l.map(model.cardName).joined(separator: ", "))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(boxes, id: \.self) { Emblem(box: $0, size: 28) }
                Text(kingdom.n).font(.card(18)).padding(.leading, 4)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(([kingdom.n] + boxes.map(model.boxName)).joined(separator: ", "))
            Text(cards).font(.text(14.5)).foregroundStyle(Theme.muted)
            Button(t("playThis")) {
                dismiss()
                model.playRecommended(kingdom)
            }
            .buttonStyle(StallButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sunk))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line, lineWidth: 1))
    }
}
