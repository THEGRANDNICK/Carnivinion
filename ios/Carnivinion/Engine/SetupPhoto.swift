import Foundation

/// Which table piece a `setup:<piece>` picture shows (web `setupTargets` / `setupPhoto`): the bundle names its
/// pictures loosely ("setup_Tavermat", "setup_Coffers-Villagers mat"), so the name is matched by aliases and patterns.
enum SetupPhoto {
    private static let alias: [String: [String]] = [
        "tavermat": ["tavern"], "tavernmat": ["tavern"], "nativevillagemat": ["native"], "islandmat": ["island"],
        "pirateshipmat": ["pirateship"], "traderoutemat": ["trade"], "coffersmat": ["coffers"], "villagersmat": ["villagers"],
        "coffersvillagersmat": ["coffers", "villagers"], "exilemat": ["exile"], "favorsmat": ["favors"], "favortokens": ["favors"],
        "favorstokens": ["favors"], "trashmat": ["trash"], "debttokens": ["debt"], "suntokens": ["sun"], "journeytoken": ["advjourney"],
        "banemarker": ["bane"], "vptokens": ["vp"], "victorytokens": ["vp"], "blackmarketdeck": ["blackmarket"],
        "actiontoken": ["advaction"], "buytoken": ["advbuy"], "cardtoken": ["advcard"],
        "cointoken": ["advcoin", "coffers", "pirateship", "trade"], "cointokens": ["advcoin", "coffers", "pirateship", "trade"],
        "plusactiontoken": ["advaction"], "plusbuytoken": ["advbuy"], "pluscardtoken": ["advcard"], "pluscointoken": ["advcoin"],
        "minuscardtoken": ["advminuscard"], "minuscointoken": ["advminuscoin"], "minuscosttoken": ["advminuscost"],
        "trashingtoken": ["advtrashing"], "estatetoken": ["advestate"], "woodencubes": ["projects"], "cubes": ["projects"],
    ]

    private static let patterns: [(String, String)] = [
        ("taver", "tavern"), ("nativevillage", "native"), ("island", "island"), ("pirate", "pirateship"), ("traderoute", "trade"),
        ("exile", "exile"), ("favor", "favors"), ("debt", "debt"), ("sun", "sun"), ("journey", "advjourney"),
        ("minuscard", "advminuscard"), ("minuscoin", "advminuscoin"), ("minuscost|twocost", "advminuscost"),
        ("trashing", "advtrashing"), ("estatetoken", "advestate"), ("pluscard|cardtoken", "advcard"),
        ("plusaction|actiontoken", "advaction"), ("plusbuy|buytoken", "advbuy"), ("pluscoin", "advcoin"), ("adventure", "adv"),
        ("vp|victory|pointtoken", "vp"), ("bane", "bane"), ("blackmarket", "blackmarket"), ("trash", "trash"),
        ("embargo", "embargo"), ("obelisk", "obelisk"),
    ]

    /// The pieces a picture named `id` shows, as the table's mat keys (`exile`, `tavern`, `trash` …), or nil.
    static func targets(_ id: String) -> [String]? {
        let id = id.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        if let known = alias[id] { return known }
        var out: [String] = []
        if id.contains("coffer") { out.append("coffers") }
        if id.contains("villager") { out.append("villagers") }
        for (pattern, target) in patterns where id.range(of: pattern, options: .regularExpression) != nil && !out.contains(target) {
            out.append(target)
        }
        return out.isEmpty ? nil : out
    }

    /// The picture for the mat or token `piece` among the stored keys: the one showing the fewest other pieces.
    static func key(for piece: String, in keys: some Collection<String>) -> String? {
        var best: (key: String, count: Int)?
        for key in keys.sorted() where key.hasPrefix("setup:") {
            guard let shows = targets(String(key.dropFirst(6))), shows.contains(piece) else { continue }
            if shows.count < best?.count ?? .max { best = (key, shows.count) }
        }
        return best?.key
    }
}
