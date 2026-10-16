import Foundation

public struct TrackingResult: Sendable {
    public let carrier: String?
    public let carrierCode: Int?
    public let phase: DeliveryPhase
    public let lastEvent: String?
    public let location: String?
    public let estimatedDelivery: Date?
    public let statusMessage: String

    public static func parseRegistration(_ data: Data) throws -> Int? {
        let payload = try responseData(data)
        if let accepted = (payload["accepted"] as? [[String: Any]])?.first {
            return accepted["carrier"] as? Int
        }
        if let rejected = (payload["rejected"] as? [[String: Any]])?.first {
            let error = rejected["error"] as? [String: Any]
            if error?["code"] as? Int == -18019901 { return rejected["carrier"] as? Int }
            throw TrackingError.provider(message(from: error))
        }
        throw TrackingError.invalidResponse
    }

    public static func parseDetails(_ data: Data) throws -> TrackingResult {
        let payload = try responseData(data)
        if let rejected = (payload["rejected"] as? [[String: Any]])?.first {
            let error = rejected["error"] as? [String: Any]
            let code = error?["code"] as? Int
            if code == -18019902 { throw TrackingError.notRegistered }
            if code == -18019909 { return pending() }
            throw TrackingError.provider(message(from: error))
        }
        guard let accepted = (payload["accepted"] as? [[String: Any]])?.first else {
            throw TrackingError.invalidResponse
        }
        guard let info = accepted["track_info"] as? [String: Any] else {
            return pending(carrierCode: accepted["carrier"] as? Int)
        }
        let status = ((info["latest_status"] as? [String: Any])?["status"] as? String) ?? "NotFound"
        let event = info["latest_event"] as? [String: Any]
        let metrics = info["time_metrics"] as? [String: Any]
        let estimate = metrics?["estimated_delivery_date"] as? [String: Any]
        let provider = (((info["tracking"] as? [String: Any])?["providers"] as? [[String: Any]])?.first?["provider"] as? [String: Any])
        let phase: DeliveryPhase
        switch status.lowercased() {
        case "delivered": phase = .delivered
        case "outfordelivery": phase = .outForDelivery
        case "availableforpickup": phase = .availableForPickup
        case "exception", "failedattempt", "expired", "returned", "returning": phase = .attention
        case "notfound", "inforeceived": phase = .awaiting
        default: phase = .inTransit
        }
        let dateText = (estimate?["to"] as? String) ?? (estimate?["from"] as? String)
        return TrackingResult(carrier: provider?["name"] as? String,
                              carrierCode: accepted["carrier"] as? Int,
                              phase: phase,
                              lastEvent: event?["description"] as? String,
                              location: event?["location"] as? String,
                              estimatedDelivery: dateText.flatMap(parseDate),
                              statusMessage: status == "NotFound" ? "Registrado; ainda sem eventos" : "Atualizado pela 17TRACK")
    }

    private static func responseData(_ data: Data) throws -> [String: Any] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TrackingError.invalidResponse
        }
        if let code = root["code"] as? Int, code != 0 {
            throw TrackingError.provider(root["message"] as? String ?? "Erro \(code) da 17TRACK")
        }
        guard let payload = root["data"] as? [String: Any] else { throw TrackingError.invalidResponse }
        return payload
    }

    private static func message(from error: [String: Any]?) -> String {
        if error?["code"] as? Int == -18019908 { return "Cota de rastreios da 17TRACK esgotada" }
        if error?["code"] as? Int == -18019903 { return "Transportadora não identificada; este código precisa de mais dados" }
        return error?["message"] as? String ?? "Código não aceito pela 17TRACK"
    }

    private static func pending(carrierCode: Int? = nil) -> TrackingResult {
        TrackingResult(carrier: nil, carrierCode: carrierCode, phase: .awaiting,
                       lastEvent: nil, location: nil, estimatedDelivery: nil,
                       statusMessage: "Registrado; aguardando os primeiros eventos")
    }

    private static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}
