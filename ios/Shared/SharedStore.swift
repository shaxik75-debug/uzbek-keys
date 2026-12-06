import Foundation

/// Settings shared by the Uzbek Keys app and the keyboard through an App Group. by işax
///
/// The app shows the settings full screen and writes them here; the keyboard reads them
/// (it needs «Allow Full Access» for that). When the installation has no App Group, everything
/// falls back to the keyboard's own settings, changed with ⚙ inside the keyboard as before.
enum SharedStore {
    static let defaultGroup = "group.uz.uzbekkeys.app"

    /// Keyboard settings copied into the shared store the first time, so nothing set earlier is lost.
    static let settingKeys = ["langs", "lang", "enabled", "haptic", "fstyle", "phrases", "suggest", "shape", "height",
                              "weight", "theme", "volume", "cmode", "one", "oneSp", "brush", "ui", "transp", "bright",
                              "custom", "recent"]

    /// The App Group this installation can use: ours, or the one the signing tool put in the profile.
    static let group: String? = {
        var candidates = [defaultGroup]
        for g in profileGroups() where !candidates.contains(g) { candidates.append(g) }
        let fm = FileManager.default
        return candidates.first { fm.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
    }()

    /// Shared settings, or nil when there is no App Group.
    static let shared: UserDefaults? = {
        guard let g = group else { return nil }
        return UserDefaults(suiteName: g)
    }()

    /// App Groups listed in the provisioning profile inside this bundle (the app's or the keyboard's).
    private static func profileGroups() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let a = data.range(of: Data("<?xml".utf8)),
              let b = data.range(of: Data("</plist>".utf8), options: [], in: a.lowerBound..<data.endIndex)
        else { return [] }
        let xml = data.subdata(in: a.lowerBound..<b.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil) as? [String: Any],
              let ent = plist["Entitlements"] as? [String: Any],
              let groups = ent["com.apple.security.application-groups"] as? [String]
        else { return [] }
        return groups
    }

    /// Called by the keyboard: copies its own settings into the shared store once.
    static func migrate(from local: UserDefaults) {
        guard let d = shared, !d.bool(forKey: "migrated") else { return }
        for k in settingKeys where d.object(forKey: k) == nil {
            if let v = local.object(forKey: k) { d.set(v, forKey: k) }
        }
        d.set(true, forKey: "migrated")
    }
}
