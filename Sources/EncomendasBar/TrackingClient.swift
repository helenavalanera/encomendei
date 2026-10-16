import Foundation
import Security
import TrackingCore

struct TrackingClient {
    static func fetch(code: String, token: String) async throws -> TrackingResult {
        let endpoint = URL(string: "https://api.17track.net/track/v2.4/getRealTimeTrackInfo")!
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "17token")
        request.timeoutInterval = 35
        request.httpBody = try JSONSerialization.data(withJSONObject: [["number": code, "cacheLevel": 0]])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw TrackingError.provider("Falha de comunicação com o 17TRACK")
        }
        return try TrackingResult.parse17Track(data)
    }
}

enum TokenStore {
    private static let service = "br.com.encomendasbar.17track"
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
