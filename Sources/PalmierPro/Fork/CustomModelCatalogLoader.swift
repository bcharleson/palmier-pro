import Foundation

enum CustomModelCatalogLoader {
    /// Loads bundled `custom-models.json` (or a remote catalog when configured).
    @MainActor
    static func load(into catalog: ModelCatalog) async {
        do {
            let entries = try await fetchEntries()
            catalog.applyForkEntries(entries)
        } catch {
            Log.generation.error("Custom model catalog load failed: \(error.localizedDescription)")
            catalog.setForkLoadError(error.localizedDescription)
        }
    }

    private static func fetchEntries() async throws -> [CatalogEntry] {
        if ForkConfig.customBackendConfigured,
           let base = ForkConfig.customBackendURL {
            let url = base.appendingPathComponent("models")
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let (data, response) = try await URLSession.shared.data(for: request)
            try CustomGenerationBackend.assertOK(data: data, response: response)
            return try JSONDecoder().decode([CatalogEntry].self, from: data)
        }
        return try loadBundled()
    }

    private static func loadBundled() throws -> [CatalogEntry] {
        guard let url = Bundle.main.url(forResource: ForkConfig.bundledModelsResourceName, withExtension: "json")
        else {
            throw CustomBackendError.missingResource(ForkConfig.bundledModelsResourceName)
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([CatalogEntry].self, from: data)
    }
}
