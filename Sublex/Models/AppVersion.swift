import Foundation

enum AppVersion {
    static func label(version: String?, build: String?) -> String {
        let resolvedVersion = (version?.isEmpty == false) ? version! : "0"
        let resolvedBuild = (build?.isEmpty == false) ? build! : "0"
        return "Sublex \(resolvedVersion) (\(resolvedBuild))"
    }

    static func label(bundle: Bundle = .main) -> String {
        label(
            version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        )
    }
}
