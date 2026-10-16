import Foundation

public struct TrackingResult: Sendable {
    public let carrier: String?
    public let carrierCode: Int?
    public let phase: DeliveryPhase
    public let lastEvent: String?
    public let lastEventAt: Date?
    public let location: String?
    public let estimatedDelivery: Date?
    public let statusMessage: String
    public let hasTrackingData: Bool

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
        guard let acceptedItems = payload["accepted"] as? [[String: Any]], !acceptedItems.isEmpty else {
            throw TrackingError.invalidResponse
        }
        let accepted = acceptedItems.first { item in
            guard let info = item["track_info"] as? [String: Any] else { return false }
            let status = (info["latest_status"] as? [String: Any])?["status"] as? String
            return status != nil && status != "NotFound"
        } ?? acceptedItems.first { $0["track_info"] is [String: Any] } ?? acceptedItems[0]
        guard let info = accepted["track_info"] as? [String: Any] else {
            return pending(carrierCode: accepted["carrier"] as? Int)
        }
        let status = ((info["latest_status"] as? [String: Any])?["status"] as? String) ?? "NotFound"
        let providers = ((info["tracking"] as? [String: Any])?["providers"] as? [[String: Any]]) ?? []
        let events = providers.flatMap { ($0["events"] as? [[String: Any]]) ?? [] }
        let event = (info["latest_event"] as? [String: Any]) ?? events.max {
            (eventDate($0) ?? .distantPast) < (eventDate($1) ?? .distantPast)
        }
        let metrics = info["time_metrics"] as? [String: Any]
        let estimate = metrics?["estimated_delivery_date"] as? [String: Any]
        let provider = providers.first?["provider"] as? [String: Any]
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
        let translated = (event?["description_translation"] as? [String: Any])?["description"] as? String
        let description = translated?.isEmpty == false ? translated : event?["description"] as? String
        let hasData = status != "NotFound" || event != nil
        return TrackingResult(carrier: provider?["name"] as? String,
                              carrierCode: accepted["carrier"] as? Int,
                              phase: phase,
                              lastEvent: description,
                              lastEventAt: event.flatMap(eventDate),
                              location: event?["location"] as? String,
                              estimatedDelivery: dateText.flatMap(parseDate),
                              statusMessage: hasData ? "Dados da 17TRACK" : "A 17TRACK ainda não encontrou eventos para este código",
                              hasTrackingData: hasData)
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
                       lastEvent: nil, lastEventAt: nil, location: nil, estimatedDelivery: nil,
                       statusMessage: "A 17TRACK ainda está buscando os eventos", hasTrackingData: false)
    }

    private static func eventDate(_ event: [String: Any]) -> Date? {
        if let value = event["time_iso"] as? String, let date = parseDate(value) { return date }
        if let value = event["time_utc"] as? String, let date = parseDate(value) { return date }
        if let raw = event["time_raw"] as? [String: Any], let value = raw["date"] as? String {
            return parseDate(value)
        }
        return nil
    }

    private static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withFullDate]
        return formatter.date(from: text)
    }
}
