import Foundation

/// Launch arguments for scripted screenshots and deterministic runs, e.g.
/// `simctl launch … com.coreanimationkit.RippleDemo -impulse -frames 170 -dump -chrome 0`.
enum LaunchOptions {

    static func has(_ key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) != nil
    }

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

    static func int(_ key: String, default fallback: Int) -> Int {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: key) != nil else { return fallback }
        return defaults.integer(forKey: key)
    }
}
