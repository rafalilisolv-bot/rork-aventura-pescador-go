// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import Foundation

struct BackendError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Acesso ao servidor do jogo (contas, progresso e comunidade).
enum Backend {
    static var base: String { Config.allValues["EXPO_PUBLIC_SUPABASE_URL"] ?? "" }
    static var anon: String { Config.allValues["EXPO_PUBLIC_SUPABASE_ANON_KEY"] ?? "" }

    static func imageURL(_ path: String) -> URL? { URL(string: "\(base)/storage/v1/object/public/memes/\(path)") }

    @discardableResult
    static func send(_ path: String, method: String = "GET", body: Data? = nil, prefer: String? = nil, auth: AuthManager) async throws -> Data {
        func attempt(_ token: String) async throws -> (Data, Int) {
            guard let url = URL(string: base + path) else { throw BackendError(message: "Servidor indisponível.") }
            var r = URLRequest(url: url)
            r.httpMethod = method
            r.httpBody = body
            r.timeoutInterval = 30
            r.setValue(anon, forHTTPHeaderField: "apikey")
            r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let prefer { r.setValue(prefer, forHTTPHeaderField: "Prefer") }
            let (data, response) = try await URLSession.shared.data(for: r)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let token = await auth.accessToken() else { throw BackendError(message: "Sem conexão com a sua conta. Tente novamente.") }
        var (data, status) = try await attempt(token)
        if status == 401, let renewed = await auth.accessToken(rejected: token) { (data, status) = try await attempt(renewed) }
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw BackendError(message: message ?? "Algo deu errado (\(status)). Tente novamente.")
        }
        return data
    }

    static func action(_ body: [String: String], auth: AuthManager) async throws {
        try await send("/functions/v1/community", method: "POST", body: JSONEncoder().encode(body), auth: auth)
    }
}

#endif
