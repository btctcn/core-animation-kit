import Foundation

enum HeroMode: String {
    case portal
    case snapshot
}

enum HeroAutoAction: String {
    case push
    case pop
    case none
}

struct HeroLaunchOptions {

    let mode: HeroMode
    let safeMode: Bool
    let chrome: Bool
    let duration: TimeInterval
    let freezeProgress: CGFloat?
    let auto: HeroAutoAction
    let openIndex: Int

    init(defaults: UserDefaults = .standard) {
        func string(_ key: String) -> String? { defaults.string(forKey: key) }

        mode = string("mode").flatMap(HeroMode.init(rawValue:)) ?? .portal
        safeMode = (string("safe").map { $0 == "1" || $0 == "true" }) ?? false
        chrome = (string("chrome").map { !($0 == "0" || $0 == "false") }) ?? true
        duration = string("duration").flatMap(Double.init).map { max($0, 0.2) } ?? 0.65
        freezeProgress = string("freeze").flatMap(Double.init).map { CGFloat(min(max($0, 0), 1)) }
        auto = string("auto").flatMap(HeroAutoAction.init(rawValue:)) ?? .none
        openIndex = string("open").flatMap(Int.init) ?? 0
    }
}
