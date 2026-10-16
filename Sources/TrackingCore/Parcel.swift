import Foundation

public enum DeliveryPhase: String, Codable, CaseIterable, Identifiable, Sendable {
    case awaiting = "Aguardando envio"
    case inTransit = "Em transporte"
    case outForDelivery = "Saiu para entrega"
    case availableForPickup = "Disponível para retirada"
    case delivered = "Entregue"
    case attention = "Atenção"

    public var id: String { rawValue }
}

public struct Parcel: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var carrier: String
    public var trackingCode: String
    public var trackingURL: URL?
    public var phase: DeliveryPhase
    public var lastEvent: String
    public var lastEventAt: Date?
    public var location: String
    public var estimatedDelivery: Date?
    public var updatedAt: Date
    public var lookupMessage: String?
    public var lastCheckedAt: Date?
    public var carrierCode: Int?
    public var selectedCarrierCode: Int?
    public var ship24TrackerId: String?
    public var seventeenTrackRegistered: Bool?

    public init(id: UUID = UUID(), title: String, carrier: String, trackingCode: String = "", trackingURL: URL? = nil, phase: DeliveryPhase = .awaiting, lastEvent: String = "", location: String = "", estimatedDelivery: Date? = nil, updatedAt: Date = .now) {
        self.id = id
        self.title = title
        self.carrier = carrier
        self.trackingCode = trackingCode
        self.trackingURL = trackingURL
        self.phase = phase
        self.lastEvent = lastEvent
        self.lastEventAt = nil
        self.location = location
        self.estimatedDelivery = estimatedDelivery
        self.updatedAt = updatedAt
        self.lookupMessage = nil
        self.lastCheckedAt = nil
        self.carrierCode = nil
        self.selectedCarrierCode = nil
        self.ship24TrackerId = nil
        self.seventeenTrackRegistered = nil
    }

    public func timingDescription(relativeTo now: Date = .now, calendar: Calendar = .current) -> String {
        if phase == .delivered { return "Entregue" }
        if phase == .outForDelivery { return "Saiu para entrega" }
        if phase == .availableForPickup { return "Pronta para retirada" }
        guard let estimatedDelivery else { return "Sem previsão" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: estimatedDelivery)).day ?? 0
        if days < 0 { return "Previsão vencida" }
        if days == 0 { return "Prevista para hoje" }
        if days == 1 { return "Prevista para amanhã" }
        return "Prevista em \(days) dias"
    }
}

public enum TrackingLink {
    public static func validated(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    public static func correiosURL(for code: String) -> URL? {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard cleaned.range(of: "^[A-Z]{2}[0-9]{9}BR$", options: .regularExpression) != nil else { return nil }
        var components = URLComponents(string: "https://rastreamento.correios.com.br/app/index.php")
        components?.queryItems = [URLQueryItem(name: "objetos", value: cleaned)]
        return components?.url
    }
}
