import Foundation

enum PiPMode: String {
    case both
    case portal
    case snapshot
}

enum PiPSourceKind: String {
    case frames
    case player
}

struct PiPLaunchOptions {

    let mode: PiPMode
    let source: PiPSourceKind
    let workaround: Bool
    let chrome: Bool
    let dumpLabel: String?

    init(defaults: UserDefaults = .standard) {
        func string(_ key: String) -> String? { defaults.string(forKey: key) }
        func bool(_ key: String, default value: Bool) -> Bool {
            string(key).map { $0 == "1" || $0 == "true" } ?? value
        }

        mode = string("mode").flatMap(PiPMode.init(rawValue:)) ?? .both
        source = string("source").flatMap(PiPSourceKind.init(rawValue:)) ?? .frames
        workaround = bool("workaround", default: true)
        chrome = bool("chrome", default: true)
        dumpLabel = string("dump")
    }
}
