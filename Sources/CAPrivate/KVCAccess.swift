import Foundation

/// Small, defensive KVC bridge for private objects.
///
/// KVC access to an unknown key raises an Objective-C exception that Swift
/// cannot catch, so every accessor first checks that the object answers the
/// corresponding getter/setter selector. That turns a missing or renamed
/// private property into `nil` / a no-op instead of a crash.
package enum KVCAccess {

    package static func canGet(_ object: NSObject, _ key: String) -> Bool {
        object.responds(to: NSSelectorFromString(key))
    }

    package static func canSet(_ object: NSObject, _ key: String) -> Bool {
        object.responds(to: NSSelectorFromString(setterName(for: key)))
    }

    package static func get(_ object: NSObject, _ key: String) -> Any? {
        guard canGet(object, key) else { return nil }
        return object.value(forKey: key)
    }

    package static func getBool(_ object: NSObject, _ key: String) -> Bool? {
        (get(object, key) as? NSNumber)?.boolValue
    }

    @discardableResult
    package static func set(_ object: NSObject, _ key: String, _ value: Any?) -> Bool {
        guard canSet(object, key) else { return false }
        object.setValue(value, forKey: key)
        return true
    }

    @discardableResult
    package static func setBool(_ object: NSObject, _ key: String, _ value: Bool) -> Bool {
        set(object, key, NSNumber(value: value))
    }

    /// Sets a key without the `responds(to:)` pre-check.
    ///
    /// Some private classes implement KVC directly rather than declaring
    /// properties — `CAFilter` keeps its inputs in a dictionary, so it answers
    /// `setValue:forKey:` but not `setInputRadius:`. Use this only for such
    /// objects; the selector guard would otherwise silently drop the value.
    package static func forceSet(_ object: NSObject, _ key: String, _ value: Any?) {
        object.setValue(value, forKey: key)
    }

    private static func setterName(for key: String) -> String {
        "set" + key.prefix(1).uppercased() + key.dropFirst() + ":"
    }
}
