import Foundation
import TrackingCore

struct TrackingClient {
    static func register(code: String, token: String) async throws -> Int? {
        let data = try await post("register", body: [["number": code]], token: token)
        return try TrackingResult.parseRegistration(data)
    }

    static func fetch(code: String, carrierCode: Int?, token: String) async throws -> TrackingResult {
        var item: [String: Any] = ["number": code]
        if let carrierCode, carrierCode > 0 { item["carrier"] = carrierCode }
        let data = try await post("gettrackinfo", body: [item], token: token)
        return try TrackingResult.parseDetails(data)
    }

    private static func post(_ endpoint: String, body: [[String: Any]], token: String) async throws -> Data {
        let url = URL(string: "https://api.17track.net/track/v2.4/\(endpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "17token")
        request.timeoutInterval = 45
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw TrackingError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw TrackingError.provider("Erro HTTP \(http.statusCode) da 17TRACK")
        }
        return data
    }
}
