import Foundation
import Security
import TrackingCore

struct TrackingClient {
    static func fetch(code: String, trackerId: String?, token: String) async throws -> Ship24Result {
        let url: URL
        var request: URLRequest
        if let trackerId {
            guard let encoded = trackerId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { throw TrackingError.invalidResponse }
            url = URL(string: "https://api.ship24.com/public/v1/trackers/\(encoded)/results")!
            request = URLRequest(url: url)
            request.httpMethod = "GET"
        } else {
            url = URL(string: "https://api.ship24.com/public/v1/trackers/track")!
            request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.httpBody = try JSONSerialization.data(withJSONObject: ["trackingNumber": code])
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 75
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw TrackingError.invalidResponse }
        if !(200..<300).contains(http.statusCode) {
            if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errors = root["errors"] as? [[String: Any]], let first = errors.first {
                let apiMessage = first["message"] as? String ?? "Erro da Ship24 (\(http.statusCode))"
                if apiMessage.localizedCaseInsensitiveContains("no active subscription") {
                    throw TrackingError.subscriptionRequired
                }
                throw TrackingError.provider(apiMessage)
            }
            throw TrackingError.provider("Erro da Ship24 (\(http.statusCode))")
        }
        return try Ship24Result.parse(data)
    }
}

enum TokenStore {
    private static let service = "br.com.encomendasbar.ship24"
    private static let account = "api-token"

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String) -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return true }
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
