import Foundation

public struct Ship24Result: Sendable {
    public let trackerId: String
    public let carrier: String?
    public let phase: DeliveryPhase
    public let lastEvent: String?
    public let location: String?
    public let estimatedDelivery: Date?
    public let statusMessage: String

    public static func parse(_ data: Data) throws -> Ship24Result {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw TrackingError.invalidResponse }
        if let errors = root["errors"] as? [[String: Any]], let first = errors.first {
            throw TrackingError.provider(first["message"] as? String ?? first["code"] as? String ?? "Erro da Ship24")
        }
        guard let payload = root["data"] as? [String: Any],
              let trackings = payload["trackings"] as? [[String: Any]],
              let tracking = trackings.first,
              let tracker = tracking["tracker"] as? [String: Any],
              let trackerId = tracker["trackerId"] as? String, !trackerId.isEmpty else {
            throw TrackingError.invalidResponse
        }
        let shipment = tracking["shipment"] as? [String: Any]
        let events = tracking["events"] as? [[String: Any]] ?? []
        let latest = events.first
        let milestone = (shipment?["statusMilestone"] as? String) ?? (latest?["statusMilestone"] as? String) ?? "pending"
        let phase: DeliveryPhase
        switch milestone {
        case "delivered": phase = .delivered
        case "out_for_delivery": phase = .outForDelivery
        case "available_for_pickup": phase = .availableForPickup
        case "exception", "failed_attempt", "return_to_sender", "returned": phase = .attention
        case "pending", "info_received": phase = .awaiting
        default: phase = .inTransit
        }
        let code: String? = {
            if let first = latest?["courierCode"] as? String { return first }
            if let codes = tracker["courierCode"] as? [String] { return codes.first }
            return tracker["courierCode"] as? String
        }()
        let carrier = code.map { $0.localizedCaseInsensitiveContains("correios") ? "Correios" : $0.replacingOccurrences(of: "-", with: " ").capitalized }
        let delivery = shipment?["delivery"] as? [String: Any]
        let courierEstimate = delivery?["courierEstimatedDeliveryDate"] as? [String: Any]
        let dateText = (courierEstimate?["to"] as? String) ?? (delivery?["estimatedDeliveryDate"] as? String)
        let estimate = dateText.flatMap(parseDate)
        return Ship24Result(trackerId: trackerId, carrier: carrier, phase: phase,
                            lastEvent: latest?["status"] as? String,
                            location: latest?["location"] as? String,
                            estimatedDelivery: estimate,
                            statusMessage: events.isEmpty ? "Acompanhamento iniciado; ainda sem eventos" : "Atualizado pela Ship24")
    }

    private static func parseDate(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }
}
