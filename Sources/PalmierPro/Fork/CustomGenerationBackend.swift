import Foundation

/// HTTP generation backend for the fork. Expects a small companion API that mirrors
/// Palmier's job lifecycle without Convex.
enum CustomGenerationBackend {
    static func uploadReference(fileURL: URL, contentType: String) async throws -> String {
        let base = try requireBaseURL()
        let url = base.appendingPathComponent("v1/uploads")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        let (data, response) = try await URLSession.shared.upload(for: request, fromFile: fileURL)
        try assertOK(data: data, response: response)
        struct Body: Decodable { let url: String }
        return try JSONDecoder().decode(Body.self, from: data).url
    }

    static func submit(
        model: String,
        params: BackendGenerationParams,
        projectId: String?
    ) async throws -> String {
        let base = try requireBaseURL()
        let url = base.appendingPathComponent("v1/generations")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = SubmitBody(model: model, params: params, projectId: projectId)
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try assertOK(data: data, response: response)
        struct Resp: Decodable { let jobId: String }
        return try JSONDecoder().decode(Resp.self, from: data).jobId
    }

    static func fetchJob(id: String) async throws -> BackendGenerationJob? {
        let base = try requireBaseURL()
        let url = base.appendingPathComponent("v1/generations/\(id)")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 404 {
            return nil
        }
        try assertOK(data: data, response: response)
        return try JSONDecoder().decode(BackendGenerationJob.self, from: data)
    }

    static func pollJob(id: String) -> AsyncStream<BackendGenerationJob?> {
        AsyncStream { continuation in
            let task = Task {
                do {
                    while !Task.isCancelled {
                        let job = try await fetchJob(id: id)
                        continuation.yield(job)
                        guard let job else {
                            try await Task.sleep(nanoseconds: 1_500_000_000)
                            continue
                        }
                        switch job.status {
                        case .succeeded, .failed:
                            continuation.finish()
                            return
                        case .queued, .running:
                            try await Task.sleep(nanoseconds: 2_000_000_000)
                        }
                    }
                    continuation.finish()
                } catch {
                    Log.generation.error("Custom job poll failed id=\(id): \(error.localizedDescription)")
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func assertOK(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw CustomBackendError.transport("Non-HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw CustomBackendError.http(status: http.statusCode, body: detail)
        }
    }

    private static func requireBaseURL() throws -> URL {
        guard let url = ForkConfig.customBackendURL else {
            throw CustomBackendError.notConfigured(
                "Set PALMIER_CUSTOM_BACKEND_URL (or PalmierCustomBackendURL in Info.plist) to your generation API base URL."
            )
        }
        return url
    }

    private struct SubmitBody: Encodable {
        let model: String
        let params: BackendGenerationParams
        let projectId: String?
    }
}

enum CustomBackendError: LocalizedError {
    case notConfigured(String)
    case missingResource(String)
    case transport(String)
    case http(status: Int, body: String)

    var errorDescription: String? {
        switch self {
        case .notConfigured(let msg): msg
        case .missingResource(let name): "Missing bundled resource: \(name).json"
        case .transport(let msg): msg
        case .http(let status, let body):
            "Generation API error (\(status)): \(body.prefix(500))"
        }
    }
}
