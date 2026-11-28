import Foundation

/// Launch arguments used by the screenshot scripts. `simctl launch` passes
/// `-key value` pairs which land in `UserDefaults` as strings.
struct LaunchOptions {

    let safeMode: Bool
    let chrome: Bool
    let scrollOffset: CGFloat
    let dumpLabel: String?

    init(defaults: UserDefaults = .standard) {
        func string(_ key: String) -> String? { defaults.string(forKey: key) }
        func double(_ key: String) -> Double? { string(key).flatMap(Double.init) }

        safeMode = (string("safe").map { $0 == "1" || $0 == "true" }) ?? false
        chrome = (string("chrome").map { !($0 == "0" || $0 == "false") }) ?? true
        scrollOffset = CGFloat(double("scroll") ?? 0)
        dumpLabel = string("dump")
    }
}
