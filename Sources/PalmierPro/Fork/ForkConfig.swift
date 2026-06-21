import Foundation

/// Fork-specific configuration. Keeps upstream merge conflicts localized to small
/// hook points that delegate here instead of rewriting Palmier cloud integration.
enum ForkConfig {
    enum BackendMode: String, Sendable {
        case palmier
        case custom
    }

    /// When true, Palmier Clerk/Convex billing is bypassed and generation uses `CustomGenerationBackend`.
    static let usesCustomBackend: Bool = backendMode == .custom

    /// Hide credits, subscriptions, and Palmier sign-in gates.
    static let billingDisabled: Bool = usesCustomBackend

    static let backendMode: BackendMode = {
        if let raw = ProcessInfo.processInfo.environment["PALMIER_BACKEND_MODE"]?.lowercased(),
           let mode = BackendMode(rawValue: raw) {
            return mode
        }
        if let raw = infoPlistString("PalmierBackendMode")?.lowercased(),
           let mode = BackendMode(rawValue: raw) {
            return mode
        }
        // Default fork behavior: custom backend unless Palmier cloud keys are explicitly configured.
        if BackendConfig.isPalmierCloudConfigured {
            return .palmier
        }
        return .custom
    }()

    static var customBackendURL: URL? {
        if let raw = ProcessInfo.processInfo.environment["PALMIER_CUSTOM_BACKEND_URL"],
           let url = URL(string: raw), !raw.isEmpty {
            return url
        }
        return infoPlistString("PalmierCustomBackendURL").flatMap { URL(string: $0) }
    }

    static var customBackendConfigured: Bool {
        customBackendURL != nil
    }

    static var bundledModelsResourceName: String { "custom-models" }

    private static func infoPlistString(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty
        else { return nil }
        return value
    }
}
