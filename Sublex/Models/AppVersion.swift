import Foundation

enum AppVersion {
    static func label(version: String?, build: String?) -> String {
        func component(_ value: String?) -> String {
            guard let value, !value.isEmpty else { return "0" }
            return value
        }
        return "Sublex \(component(version)) (\(component(build)))"
    }

    static func label(bundle: Bundle = .main) -> String {
        label(
            version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        )
    }
}
