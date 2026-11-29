import Foundation

/// Launch arguments for scripted screenshots, e.g.
/// `simctl launch … com.coreanimationkit.GlassPlayground -pause 1 -refraction 0`.
enum LaunchOptions {

    static func bool(_ key: String, default fallback: Bool) -> Bool {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: key) != nil else { return fallback }
        return defaults.bool(forKey: key)
    }

    static func double(_ key: String, default fallback: Double) -> Double {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: key) != nil else { return fallback }
        return defaults.double(forKey: key)
    }
}
