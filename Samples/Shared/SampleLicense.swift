import Foundation

/// Where the sample apps get their Face SDK license: the entry for this app's bundle
/// identifier in Licenses.plist, bundled with every sample app.
///
/// A bundle identifier with a suffix (QSV_BUNDLE_ID_SUFFIX in the project's build settings,
/// such as ai.qazsmartvision.facedemo.acme) uses the entry of the identifier it extends: the
/// sample licenses also cover "ai.qazsmartvision.facedemo.*".
enum SampleLicense {
    /// The license for this app in Licenses.plist, or nil when none is set.
    static var current: String? {
        guard let id = Bundle.main.bundleIdentifier,
              let url = Bundle.main.url(forResource: "Licenses", withExtension: "plist"),
              let licenses = NSDictionary(contentsOf: url) as? [String: String] else { return nil }
        // The exact identifier, or else the longest one this identifier extends.
        let key = licenses[id] != nil ? id
            : licenses.keys.filter { id.hasPrefix($0 + ".") }.max { $0.count < $1.count }
        guard let key, let license = licenses[key]?.trimmed, !license.isEmpty else { return nil }
        return license
    }
}

/// Thrown when the app has no license to pass to the SDK.
struct MissingLicenseError: LocalizedError {
    var errorDescription: String? {
        "No license for \(Bundle.main.bundleIdentifier ?? "this app"). Add one to Licenses.plist."
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
