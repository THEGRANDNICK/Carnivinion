import SwiftUI

/// The sheets of the Podium, like the web's: a game's result, a player, a title, all titles and the fame moment.
enum PodiumSheet: Identifiable, Hashable {
    case result(UUID), player(String), title(String, player: String?), allTitles

    var id: Self { self }
}

/// A title's medal: the web's cream medal with a bronze, silver or gold ring (`.badge.t?`).
struct Medal: View {
    let id: String
    var size: CGFloat = 22
    var locked = false

    var body: some View {
        let ring: Color = switch Podium.title(id)?.tier ?? .bronze {
        case .bronze: Color(hex: 0xB9773E)
        case .silver: Color(hex: 0xA9B2BD)
        case .gold: Color(hex: 0xD6A032)
        }
        Image("badge-\(id)", label: Text(t("b_\(id)")))
            .resizable()
            .scaledToFit()
            .padding(size * 0.12)
            .frame(width: size, height: size)
            .background(Circle().fill(RadialGradient(colors: [Color(hex: 0xFFF8E2), Color(hex: 0xF6E2A8)],
                                                                 center: UnitPoint(x: 0.35, y: 0.3),
                                                     startRadius: 0, endRadius: size * 0.7)))
            .overlay(Circle().strokeBorder(ring, lineWidth: max(1.5, size / 14)))
            .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
            .grayscale(locked ? 1 : 0)
            .opacity(locked ? 0.55 : 1)
    }
}

/// "Who played – who won?" (web `resultSheet`): names as chips, a crown and points per player, tie question, save.
struct ResultSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID
    @State private var result = GameResult()
    @State private var points: [String: String] = [:]
    @State private var newName = ""
    /// Counts the taps on "Add" without a name: the field shakes.
    @State private var nameless = 0
    @State private var deleteArmed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The rows come and go with a gliding height.
    private var glide: Animation? { reduceMotion ? nil : .smooth(duration: 0.3) }

    var body: some View {
        ParchmentSheet(title: t("resultT")) {
            Text(t("resHintShort")).font(.text(15)).foregroundStyle(Theme.muted)
            WrapLayout(spacing: Theme.Space.s, leading: true) {
                ForEach(names, id: \.self) { name in
                    let on = result.p.contains(name)
                    Button(name) { withAnimation(glide) { toggle(name) } }
                        .buttonStyle(.plain)
                        .woodChip(on: on)
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            // the largest text needs the whole line for each
            let entry = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            entry {
                TextField(t("newName"), text: $newName)
                    .fairField()
                    .submitLabel(.done)
                    .onSubmit { _ = withAnimation(glide, addName) }
                    .shakes(nameless)
                Button("＋ " + t("addPlayer")) {
                    if !withAnimation(glide, addName) { nameless += 1 }
                }
                .buttonStyle(StallButtonStyle())
            }
            if !result.p.isEmpty {
                Panel {
                    ForEach(result.p, id: \.self) { name in row(name) }
                }
                if !result.manual && result.w.count > 1 { tieBox.transition(reduceMotion ? .opacity : .popUp) }
            }
            // deleting the whole game lives on its card in the history, not next to "save"
            if model.history.first(where: { $0.id == gameID })?.result != nil {
                Button(deleteArmed ? t("reallyDelete") : t("delResult")) {
                    guard deleteArmed else { deleteArmed = true; return }
                    model.removeResult(for: gameID)
                    dismiss()
                }
                .buttonStyle(StallButtonStyle(danger: true))
            }
        }
        // "save" stays at the bottom, in thumb reach, with one status line above it while the result is incomplete
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Theme.Space.s) {
                if let missing = result.missing {
                    Text(t(missing)).font(.text(14)).foregroundStyle(Theme.muted)
                }
                Button(action: save) { Text(t("saveResult")).frame(maxWidth: .infinity) }
                    .buttonStyle(StallButtonStyle(current: true))
                    .disabled(result.missing != nil)
                    .opacity(result.missing != nil ? 0.5 : 1)
                    .accessibilityIdentifier("saveResult")
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.vertical, Theme.Space.s)
            .frame(maxWidth: .infinity)
            .background(Theme.surface)
        }
        .onAppear(perform: load)
        .task(id: deleteArmed) {
            guard deleteArmed else { return }
            try? await Task.sleep(for: .seconds(4))
            deleteArmed = false
        }
    }

    private var names: [String] {
        var all = model.settings.people
        for name in result.p where !all.contains(name) { all.append(name) }
        return all
    }

    private func row(_ name: String) -> some View {
        let crowned = result.w.contains(name)
        // at the largest text sizes the points drop under a name they would squeeze
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(RowLayout(minLabel: .infinity)) : AnyLayout(HStackLayout(spacing: Theme.Space.s))
        return layout {
            HStack(spacing: Theme.Space.s) {
                Button { crown(name) } label: {
                    IconSwap(value: crowned) { Image(systemName: $0 ? "crown.fill" : "crown").accessibilityHidden(true) }
                        .font(.system(size: 20))
                        .foregroundStyle(crowned ? Theme.gold : Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("winnerOf", ["n": name]))
                .accessibilityAddTraits(crowned ? .isSelected : [])
                WholeWords(name).font(.text(17).weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: Theme.Space.s) {
                ScorePadButton(gameID: gameID, player: name) { points[name] = "\($0)"; readPoints() }
                TextField(t("ptsShort"), text: Binding(get: { points[name] ?? "" }, set: { points[name] = $0; readPoints() }))
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.trailing)
                    .frame(width: large ? 150 : 70)
                    .fairField()
            }
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.xs)
        .overlay(alignment: .bottom) { DashedLine() }
    }

    /// "Tie! Who took fewer turns?" (web `tieBox`): picking one crowns them alone, by hand.
    private var tieBox: some View {
        VStack(spacing: 8) {
            Text(t("tieQ")).font(.text(16).weight(.bold))
            FlowRow(items: result.w + [""]) { name in
                Button(name.isEmpty ? t("tieSame") : "👑 \(name)") {
                    withAnimation(glide) {
                        result.manual = true
                        if !name.isEmpty { result.w = [name] }
                    }
                    FairAudio.shared.play(.tin)
                }
                .buttonStyle(StallButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sunk))
    }

    private func load() {
        guard let game = model.history.first(where: { $0.id == gameID }) else { return }
        result = game.result ?? GameResult(p: model.settings.lastPlayers)
        points = result.pts.mapValues { $0.formatted(.number.grouping(.never)) }
    }

    private func toggle(_ name: String) {
        if let index = result.p.firstIndex(of: name) {
            result.p.remove(at: index)
            result.w.removeAll { $0 == name }
        } else {
            result.p.append(name)
        }
        FairAudio.shared.play(.tin)
    }

    /// False when nothing usable was typed.
    private func addName() -> Bool {
        let name = String(newName.filter { !"~|!".contains($0) }.trimmingCharacters(in: .whitespaces).prefix(24))
        guard !name.isEmpty else { return false }
        if !model.settings.people.contains(name) { model.settings.people.append(name) }
        if !result.p.contains(name) { result.p.append(name) }
        newName = ""
        return true
    }

    /// The crown by hand: from then on the points no longer move it (web `data-rw`).
    private func crown(_ name: String) {
        result.manual = true
        result.w = result.w.contains(name) ? result.w.filter { $0 != name } : [name]
        FairAudio.shared.play(.tin)
    }

    /// Like the web's `readPts`: a comma counts as a point, anything else that is no number is no points.
    private func readPoints() {
        result.pts = [:]
        for (name, text) in points where result.p.contains(name) {
            let value = text.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "−", with: "-")
            if let number = Double(value), number.isFinite { result.pts[name] = number }
        }
        withAnimation(glide) { result.autoCrown() }   // the tie question may come or go
    }

    private func save() {
        readPoints()
        guard result.missing == nil else { return }
        model.saveResult(result, for: gameID)
        let winners = result.w.filter(result.p.contains)
        model.toast = "\(t("resSaved")) – \(winners.joined(separator: " & ")) \(winners.count > 1 ? "(\(t("wonTie")))" : t("won")) 👑"
        FairAudio.shared.fanfare()
        dismiss()
    }
}

/// The podium itself (web `podiumSheet`): the three stands, the table of the ranked and the not-yet-ranked.
struct PodiumStandings: View {
    /// One height for the row of buttons under the table, whether a medal, a letter or an icon is in it (owner 2026-12-19).
    private static let row: CGFloat = 24
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let show: (PodiumSheet) -> Void
    @State private var celebration = 0
    @State private var rule = false
    /// The scores on the stands roll up from zero when the podium opens (#159).
    @State private var counted = false
    private var large: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        // the podium ranks the current quarter; titles count every game
        let season = Podium.Season(.now)
        let all = Podium.standings(Podium.games(model.playedGames, in: season))
        let ranked = all.filter { $0.games >= Podium.minGames }, waiting = all.filter { $0.games < Podium.minGames }
        let titles = Podium.players(model.playedGames, owned: model.engine().ownedBoxes())
        if model.playedGames.isEmpty {
            EmptyState(icon: "crown", text: t("podiumEmpty"))
        } else {
            VStack(spacing: Theme.Space.m) {
                Text(t("season", ["s": season.label]))
                    .font(.text(15).weight(.heavy))
                    .foregroundStyle(Theme.text)
                    .halo()
                    .accessibilityIdentifier("season")
                if ranked.isEmpty {
                    // no pale stands before anyone is ranked: one sentence says when the podium fills
                    Text(t("podiumWaiting", ["n": "\(Podium.minGames)"]))
                        .font(.fair(22))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.center)
                        .halo()
                        .padding(.vertical, Theme.Space.l)
                } else {
                    ZStack {
                        HStack(alignment: .bottom, spacing: Theme.Space.s) {
                            ForEach([1, 0, 2], id: \.self) { place in
                                stand(place < ranked.count ? ranked[place] : nil, place: place + 1, titles: titles)
                            }
                        }
                        Confetti(trigger: celebration)
                    }
                }
                if !all.isEmpty { Panel {
                    tableRow(["#", "", t("scoreCol"), t("colWins"), t("colGames"), t("colBest")], header: true)
                    ForEach(Array(ranked.enumerated()), id: \.element.name) { index, s in
                        Button { show(.player(s.name)) } label: {
                            tableRow(["\(index + 1)", s.name, percent(s.score), "\(s.wins)", "\(s.games)", best(s.best)],
                                     titles: shown(s.name, titles))
                        }
                        .buttonStyle(.plain)
                    }
                    if !waiting.isEmpty {
                        tableRow(["", t("unranked").replacingOccurrences(of: "{n}", with: "\(Podium.minGames)")], header: true)
                        ForEach(waiting, id: \.name) { s in
                            Button { show(.player(s.name)) } label: {
                                tableRow(["–", s.name, "–", "\(s.wins)", "\(s.games)", best(s.best)], titles: shown(s.name, titles))
                                    .opacity(0.65)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } }
                // at the largest text sizes one under the other, each as high as its word
                let row = large ? nil : Self.row
                let buttons = large ? AnyLayout(VStackLayout(spacing: Theme.Space.s)) : AnyLayout(HStackLayout(spacing: Theme.Space.s))
                buttons {
                    Button { show(.allTitles) } label: { Label { Text(t("achAll")) } icon: { Medal(id: "legend") }.frame(height: row) }
                    // how the podium counts, only when asked
                    Button { rule = true } label: { Image(systemName: "info").font(.system(size: 16, weight: .bold)).frame(height: row) }
                        .accessibilityLabel(t("podiumHow"))
                        .accessibilityIdentifier("podiumHow")
                        .popover(isPresented: $rule) {
                            WholeWords(t("podiumRule") + "\n\n" + t("seasonRule")).font(.text(15)).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true).padding(16).frame(width: 300)
                                .modifier(LargeTextScroll())
                                .presentationCompactAdaptation(.popover)
                                .presentationBackground(Theme.surface)
                        }
                    // a friend's results as a QR code (#35, U14), in the same row (owner 2026-12-19)
                    Button { model.scanning = true } label: { Label(t("scan"), systemImage: "qrcode.viewfinder").frame(height: row) }
                        .accessibilityIdentifier("podiumScan")
                }
                .buttonStyle(StallButtonStyle())
                // below the buttons, seen when scrolling down (owner 2026-12-20)
                pastSeasons(season)
            }
            .onAppear {
                counted = true
                celebration += 1
                FairAudio.shared.fanfare()
            }
        }
    }

    /// The roll of honour: each past quarter as a small podium with its top three, two side by side.
    @ViewBuilder private func pastSeasons(_ now: Podium.Season) -> some View {
        let past = Podium.pastSeasons(model.playedGames, now: now)
        if !past.isEmpty {
            Text(t("pastSeasons")).font(.text(15).weight(.heavy)).foregroundStyle(Theme.text).halo()
                .padding(.top, Theme.Space.m)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Space.s), count: large ? 1 : 2),
                      spacing: Theme.Space.s) {
                ForEach(past, id: \.season) { entry in
                    Panel {
                        VStack(spacing: 6) {
                            Text(entry.season.label).font(.text(14).weight(.heavy)).foregroundStyle(Theme.muted)
                            HStack(alignment: .bottom, spacing: 4) {
                                ForEach([1, 0, 2], id: \.self) { place in
                                    miniStand(place < entry.top.count ? entry.top[place].name : nil, place: place + 1)
                                }
                            }
                        }
                        .padding(Theme.Space.s)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("pastSeason")
                }
            }
        }
    }

    /// A past season's stand: the name over a small block in the podium's colours.
    private func miniStand(_ name: String?, place: Int) -> some View {
        VStack(spacing: 3) {
            // one size for all three names; a long one ends in "…"
            Text(name ?? " ").font(.text(12.5).weight(.bold)).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.tail)
                .minimumScaleFactor(large ? 0.3 : 1)
            Text("\(place)")
                .font(Figures.fair(19)).offset(y: -19 * Figures.fairDrop)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(Theme.paleGold)
                .frame(maxWidth: .infinity)
                .frame(height: [46, 36, 28][place - 1])
                .background(RoundedRectangle(cornerRadius: 4).fill(place == 1 ? Theme.red : place == 2 ? Theme.blue : Theme.green))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.gold, lineWidth: 1.5))
                .opacity(name == nil ? 0.35 : 1)
        }
        .frame(maxWidth: .infinity)
    }

    private func shown(_ name: String, _ titles: [String: Podium.Player]) -> [String] {
        Podium.shown(titles[name]?.earned ?? [], picked: model.settings.profiles[name]?.show)
    }

    private func percent(_ score: Double) -> String { "\(Int((score * 100).rounded())) %" }
    private func best(_ value: Double?) -> String { value.map { $0.formatted(.number.grouping(.never)) } ?? "–" }

    /// One stand: 1 in the middle and highest, the crown on the winner (web `.pstand`).
    private func stand(_ s: Podium.Standing?, place: Int, titles: [String: Podium.Player]) -> some View {
        VStack(spacing: 4) {
            if let s {
                if place == 1 {
                    Image(systemName: "crown.fill").foregroundStyle(Theme.gold).font(.system(size: 26)).accessibilityHidden(true)
                }
                Text(s.name).font(.fair(18)).lineLimit(1).minimumScaleFactor(large ? 0.3 : 0.6)
                HStack(spacing: 2) { ForEach(shown(s.name, titles), id: \.self) { Medal(id: $0, size: 20) } }
                Text("\(percent(counted ? s.score : 0)) · \(s.wins) \(t(s.wins == 1 ? "win1" : "wins"))")
                    .rolls(counted ? s.score : 0)
                    .font(.text(12.5)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(large ? 0.3 : 0.7)
            }
            Text("\(place)")
                .font(Figures.fair(30)).offset(y: -30 * Figures.fairDrop)   // the stand has one size
                .foregroundStyle(Theme.paleGold)
                .frame(maxWidth: .infinity)
                .frame(height: [110, 80, 60][place - 1])
                .background(RoundedRectangle(cornerRadius: 6).fill(place == 1 ? Theme.red : place == 2 ? Theme.blue : Theme.green))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 2))
                .shadow(color: .black.opacity(0.3), radius: 4, y: 4)
                .opacity(s == nil ? 0.35 : 1)
        }
        .foregroundStyle(Theme.text)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func tableRow(_ cells: [String], header: Bool = false, titles: [String] = []) -> some View {
        // at the largest text sizes the numbers stand under the name
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            HStack(spacing: 6) {
                Text(cells[0]).frame(width: 22, alignment: .leading)
                let medals = ForEach(titles, id: \.self) { Medal(id: $0, size: 16) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 3) {
                        ZStack(alignment: .leading) {
                            // it fits if the name does at its smallest here
                            if !large { Text(cells[1]).font(.text(10.5)).fixedSize().hidden() }
                            Text(cells[1]).lineLimit(large ? 2 : 1).frame(idealWidth: 1)
                        }
                        medals
                    }
                    // a long name has the line to itself, its medals under it
                    VStack(alignment: .leading, spacing: 3) {
                        Text(cells[1]).minimumScaleFactor(0.3)
                        HStack(spacing: 3) { medals }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if cells.count > 2 {
                HStack(spacing: 6) {
                    ForEach(2..<cells.count, id: \.self) { i in
                        Text(cells[i]).frame(width: large ? nil : i == 2 ? 62 : 40, alignment: .trailing)
                            .frame(maxWidth: large ? .infinity : nil, alignment: .trailing)
                            .fontWeight(i == 2 && !header ? .bold : .regular)
                    }
                }
            }
        }
        .font(header ? .text(12.5).weight(.bold) : .text(15))
        .foregroundStyle(header ? Theme.muted : Theme.text)
        .lineLimit(1)
        .minimumScaleFactor(large ? 0.3 : 0.7)
        .padding(.horizontal, 12)
        .padding(.vertical, header ? 6 : 10)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { DashedLine() }
    }
}

/// A player's games and titles (web `playerSheet`): the three shown, the earned, those still to hunt, rename and delete.
struct PlayerSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let name: String
    let show: (PodiumSheet) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var newName = ""
    @State private var deleteArmed = false

    var body: some View {
        let me = Podium.players(model.playedGames, owned: model.engine().ownedBoxes())[name]
        let earned = me?.earned ?? []
        let shown = Podium.shown(earned, picked: model.settings.profiles[name]?.show)
        ParchmentSheet(title: t("playerT").replacingOccurrences(of: "{p}", with: name)) {
            heading(t("achShow"))
            HStack(spacing: Theme.Space.s) {
                ForEach(0..<3, id: \.self) { i in
                    if i < shown.count { Medal(id: shown[i], size: 44) } else {
                        Circle().strokeBorder(Theme.line, lineWidth: 2).background(Circle().fill(Theme.sunk)).frame(width: 44, height: 44)
                    }
                }
            }
            let got = Podium.titles.filter { earned.contains($0.id) }, hunt = Podium.titles.filter { !earned.contains($0.id) }
            if !got.isEmpty {
                Text(t("achShowHint")).font(.text(14)).foregroundStyle(Theme.muted)
                TitleGrid(ids: got.map(\.id), player: me, earned: true) { show(.title($0, player: name)) }
            }
            heading("\(t("achHunt")) (\(hunt.count))")
            TitleGrid(ids: hunt.map(\.id), player: me, earned: false) { show(.title($0, player: name)) }
            heading(t("games"))
            Panel {
                ForEach(model.history.filter { $0.result?.played.contains(name) ?? false }) { game in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(game.result!.w.contains(name) ? "👑 " : "")\(dateText(game))").font(.text(15).weight(.semibold))
                            Text(game.result!.played.map { n in
                                game.result!.pts[n].map { "\(n) (\($0.formatted(.number.grouping(.never))))" } ?? n
                            }
                                .joined(separator: ", "))
                                .font(.text(13.5)).foregroundStyle(Theme.muted)
                            // who entered it (web `addedBy`); older results do not know
                            Text(game.result!.by.isEmpty ? t("addedUnknown") : t("addedBy", ["d": game.result!.by]))
                                .font(.text(13.5)).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button(t("result")) { show(.result(game.id)) }.buttonStyle(StallButtonStyle())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { DashedLine() }
                }
            }
            heading(t("renameP"))
            Text(t("renameHint")).font(.text(14)).foregroundStyle(Theme.muted)
            let entry = typeSize.row(spacing: Theme.Space.s)
            entry {
                TextField(name, text: $newName).fairField().submitLabel(.done).onSubmit(rename)
                Button(t("renameDo"), action: rename).buttonStyle(StallButtonStyle())
            }
            Button(deleteArmed ? t("reallyDelete") : t("delPlayerGames").replacingOccurrences(of: "{p}", with: name)) {
                guard deleteArmed else { deleteArmed = true; return }
                let gone = model.deletePlayer(name)
                model.toast = t("deletedN").replacingOccurrences(of: "{n}", with: "\(gone)")
                dismiss()
            }
            .buttonStyle(StallButtonStyle(danger: true))
            .padding(.top, Theme.Space.s)
        }
        .task(id: deleteArmed) {
            guard deleteArmed else { return }
            try? await Task.sleep(for: .seconds(4))
            deleteArmed = false
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.fair(19)).padding(.top, Theme.Space.s).accessibilityAddTraits(.isHeader)
    }

    private func dateText(_ game: Game) -> String {
        game.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: Lang.code)))
    }

    private func rename() {
        let to = String(newName.filter { !"~|!".contains($0) }.trimmingCharacters(in: .whitespaces).prefix(24))
        guard !to.isEmpty, to != name else { return }
        model.renamePlayer(name, to: to)
        model.toast = t("renamed")
        dismiss()
    }
}

/// Medal tiles: name and what it takes, or how far along (web `.achgrid`).
struct TitleGrid: View {
    let ids: [String]
    let player: Podium.Player?
    let earned: Bool
    let open: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 240 : 100), spacing: Theme.Space.m)],
                  spacing: Theme.Space.m) {
            ForEach(ids, id: \.self) { id in
                Button { open(id) } label: {
                    VStack(spacing: 4) {
                        Medal(id: id, size: 42, locked: !earned)
                        WholeWords(t("b_\(id)")).font(.fair(15))
                            .foregroundStyle(earned ? Theme.text : Theme.muted).multilineTextAlignment(.center)
                        Text(earned ? t("b_\(id)D") : progress(id) ?? t("b_\(id)D"))
                            .font(.text(12)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .top)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sunk))
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func progress(_ id: String) -> String? {
        player?.progress(id).map { t("achProgress").replacingOccurrences(of: "{a}", with: "\($0.0)")
            .replacingOccurrences(of: "{b}", with: "\($0.1)") }
    }
}

/// One title (web `achSheet`): what it takes, who has it, and showing it on the podium.
struct TitleSheet: View {
    @Environment(AppModel.self) private var model
    let id: String
    let player: String?
    let show: (PodiumSheet) -> Void

    var body: some View {
        let all = Podium.players(model.playedGames, owned: model.engine().ownedBoxes())
        let me = player.flatMap { all[$0] }
        let got = me?.earned.contains(id) ?? false
        let holders = all.values.filter { $0.earned.contains(id) }.map(\.name).sorted()
        let title = Podium.title(id)
        ParchmentSheet(title: t("b_\(id)")) {
            VStack(spacing: 8) {
                Medal(id: id, size: 84)
                Text(t("tier" + (title?.tier.rawValue.uppercased() ?? "B")) + (title?.holder == true ? " · " + t("achHolder") : ""))
                    .font(.text(14).weight(.bold)).foregroundStyle(Theme.muted)
                let progress = !got ? me?.progress(id).map { " · " + t("achProgress").replacingOccurrences(of: "{a}", with: "\($0.0)")
                    .replacingOccurrences(of: "{b}", with: "\($0.1)") } ?? "" : ""
                Text(t("b_\(id)D") + progress).font(.text(16)).multilineTextAlignment(.center)
                Text("\(t("achHolders")): \(holders.isEmpty ? t("achNobody") : holders.joined(separator: ", "))")
                    .font(.text(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                if got, let player {
                    let shown = Podium.shown(me?.earned ?? [], picked: model.settings.profiles[player]?.show)
                    Button(shown.contains(id) ? t("achUnpin") : t("achPin")) { pin(player, shown: shown) }
                        .buttonStyle(StallButtonStyle())
                }
            }
            .frame(maxWidth: .infinity)
            if let player {
                Button("‹ \(player)") { show(.player(player)) }.buttonStyle(StallButtonStyle())
            }
        }
    }

    private func pin(_ player: String, shown: [String]) {
        if shown.contains(id) {
            model.setShown(player, shown.filter { $0 != id })
        } else if shown.count >= 3 {
            model.warn(t("achMax3"))
            return
        } else {
            model.setShown(player, shown + [id])
        }
        FairAudio.shared.play(.tin)
    }
}

/// Every title, who holds it (web `allAchSheet`).
struct AllTitlesSheet: View {
    @Environment(AppModel.self) private var model
    let show: (PodiumSheet) -> Void

    var body: some View {
        let all = Podium.players(model.playedGames, owned: model.engine().ownedBoxes())
        ParchmentSheet(title: t("achAll")) {
            Panel {
                ForEach(Podium.titles, id: \.id) { title in
                    let holders = all.values.filter { $0.earned.contains(title.id) }.map(\.name).sorted()
                    Button { show(.title(title.id, player: nil)) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Medal(id: title.id, size: 38, locked: holders.isEmpty)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(t("b_\(title.id)"))  ").font(.fair(16)) + Text(t("tier" + title.tier.rawValue.uppercased()))
                                    .font(.text(12).weight(.bold)).foregroundColor(Theme.muted)
                                Text(t("b_\(title.id)D")).font(.text(13.5)).foregroundStyle(Theme.muted)
                                Text(holders.isEmpty ? t("achNobody") : holders.joined(separator: ", ")).font(.text(13.5).weight(.bold))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) { DashedLine() }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// "New leader!" and new titles after a result (web `celebrateChanges`): the throne, the medals, confetti and two fanfares.
struct FameSheet: View {
    @Environment(\.dismiss) private var dismiss
    let leader: (new: String, old: String?)?
    let gained: [(name: String, id: String)]
    let toPodium: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var celebration = 0

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            if let leader {
                Image(systemName: "crown.fill").font(.system(size: 54)).foregroundStyle(Theme.gold)
                WholeWords(t("newLeadT")).font(.fair(30)).multilineTextAlignment(.center)
                Text(leader.old.map { t("newLead").replacingOccurrences(of: "{a}", with: leader.new)
                    .replacingOccurrences(of: "{b}", with: $0) }
                     ?? t("firstLead").replacingOccurrences(of: "{a}", with: leader.new))
                    .font(.text(18).weight(.semibold)).multilineTextAlignment(.center)
            } else {
                WholeWords(t("newBadge")).font(.fair(30)).multilineTextAlignment(.center)
            }
            ForEach(Array(gained.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 12) {
                    Medal(id: item.id, size: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        WholeWords(item.name).font(.fair(18))
                        WholeWords(t("b_\(item.id)")).font(.text(15).weight(.heavy)).foregroundStyle(Theme.redText)
                        Text(t("b_\(item.id)D")).font(.text(13.5)).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.s) { buttons }
                VStack(spacing: Theme.Space.s) { buttons }
            }
            .buttonStyle(StallButtonStyle())
        }
        .foregroundStyle(Theme.text)
        .padding(Theme.Space.l)
        .modifier(LargeTextScroll())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.surface)
        .overlay { Confetti(trigger: celebration).allowsHitTesting(false) }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationContentInteraction(.scrolls)
        .task {
            celebration += 1
            FairAudio.shared.fanfare()
            FairAudio.shared.fanfare(delay: 0.65)
        }
        .sensoryFeedback(.success, trigger: celebration)
    }

    @ViewBuilder private var buttons: some View {
        Button { dismiss(); toPodium() } label: { Label(t("podium"), systemImage: "crown.fill") }
        Button(t("hooray")) { dismiss() }
    }
}
