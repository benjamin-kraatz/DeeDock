import Foundation

/// Which Core AI bundle the query service loads (`CoreAIModels`).
///
/// The installed folder (`ModelFiles.installed`, where the app puts its download) wins whenever it holds the bundle.
/// Only without it does the service look at a development override, so a stale override can't hide a real install:
/// the `LOOKOUT_MODELS` environment variable, then the `LookoutModelsFolder` default in the service's own defaults
/// domain (`defaults write <app identifier>.LookoutQueryService LookoutModelsFolder <folder>`). Either names a models
/// folder that holds the bundle. XPC services don't inherit the app's environment, so the default is the practical
/// override for a service launched by the app.
enum QueryModelLocation {
    static let environmentKey = "LOOKOUT_MODELS"
    static let defaultsKey = "LookoutModelsFolder"

    /// The bundle to run on: the installed folder's, then the overrides'. Nil while none of them holds one.
    static func models(environment: [String: String] = ProcessInfo.processInfo.environment,
                       defaults: UserDefaults = .standard) -> CoreAIModels? {
        let overrides = [environment[environmentKey], defaults.string(forKey: defaultsKey)]
            .compactMap { $0 }.filter { !$0.isEmpty }.map { URL(fileURLWithPath: $0, isDirectory: true) }
        return ([ModelFiles.installed] + overrides).lazy.compactMap(CoreAIModels.locate(in:)).first
    }
}
