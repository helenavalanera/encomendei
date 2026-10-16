import Foundation

public struct CarrierInfo: Identifiable, Equatable, Sendable {
    public let code: Int
    public let name: String
    public let country: String
    public let website: String
    public var id: Int { code }

    public var websiteURL: URL? { TrackingLink.validated(website) }

    public var iconURL: URL? {
        guard let host = websiteURL?.host else { return nil }
        return URL(string: "https://\(host)/favicon.ico")
    }
}

public enum CarrierCatalog {
    // Códigos e sites da lista pública de transportadoras da 17TRACK, consultada em 2026-10-16.
    public static let featured: [CarrierInfo] = [
        CarrierInfo(code: 2151, name: "Correios Brazil", country: "BR", website: "http://www.correios.com.br/"),
        CarrierInfo(code: 191915, name: "Anjunexpress", country: "BR", website: "https://anjunexpress.com/home"),
        CarrierInfo(code: 101052, name: "Jadlog", country: "BR", website: "https://www.jadlog.com.br/"),
        CarrierInfo(code: 100457, name: "Loggi Express BR", country: "BR", website: "https://www.loggi.com/"),
        CarrierInfo(code: 101415, name: "Total Express", country: "BR", website: "https://www.totalexpress.com.br/"),
        CarrierInfo(code: 100797, name: "J&T Express (BR)", country: "BR", website: "https://www.jtexpress.com.br/"),
        CarrierInfo(code: 100887, name: "Kangu", country: "BR", website: "https://www.kangu.com.br/"),
        CarrierInfo(code: 100575, name: "GFL Logística", country: "BR", website: "http://www.gflogistica.com.br/"),
        CarrierInfo(code: 101386, name: "GOLLOG", country: "BR", website: "https://www.gollog.com.br/"),
        CarrierInfo(code: 100727, name: "Americanas Entrega", country: "BR", website: "https://www.directlog.com.br/"),
        CarrierInfo(code: 101117, name: "rastreaê", country: "BR", website: "https://rastreae.com.br/"),
        CarrierInfo(code: 101332, name: "Shopee Express Brasil (SPX)", country: "BR", website: "https://spx.com.br/en"),
        CarrierInfo(code: 100256, name: "Nobordist", country: "BR", website: "https://www.nobordist.com/"),
        CarrierInfo(code: 100375, name: "Brazil Border", country: "BR", website: "https://bbexp.com.br/"),
        CarrierInfo(code: 100955, name: "SPFLY LOGÍSTICA", country: "BR", website: "https://spflylogistica.com.br/"),
        CarrierInfo(code: 101499, name: "J&T Cargo (BR)", country: "BR", website: "https://www.jtcargo.com.br/"),
        CarrierInfo(code: 100001, name: "DHL Express", country: "DE", website: "https://mydhl.express.dhl/"),
        CarrierInfo(code: 7047, name: "DHL eCommerce US", country: "DE", website: "https://www.dhl.com/us-en/home/tracking/tracking-ecommerce.html"),
        CarrierInfo(code: 100002, name: "UPS", country: "US", website: "https://www.ups.com/"),
        CarrierInfo(code: 100003, name: "FedEx", country: "US", website: "https://www.fedex.com/"),
        CarrierInfo(code: 21051, name: "USPS", country: "US", website: "https://www.usps.com/"),
        CarrierInfo(code: 3011, name: "China Post", country: "CN", website: "https://www.ems.com.cn/qps/yjcx/"),
        CarrierInfo(code: 190271, name: "Cainiao", country: "CN", website: "https://track.cainiao.com/orderTrack"),
        CarrierInfo(code: 190008, name: "YunExpress", country: "CN", website: "https://www.yunexpress.com/"),
        CarrierInfo(code: 190012, name: "YANWEN", country: "CN", website: "https://www.yw56.com.cn/"),
        CarrierInfo(code: 190094, name: "4PX", country: "CN", website: "https://www.4px.com/"),
        CarrierInfo(code: 19131, name: "Singapore Post", country: "SG", website: "http://www.singpost.com/"),
        CarrierInfo(code: 100029, name: "Asendia", country: "FR", website: "http://www.asendia.com/"),
        CarrierInfo(code: 100308, name: "Amazon Shipping + Amazon MCF", country: "US", website: "https://track.amazon.com/"),
        CarrierInfo(code: 7041, name: "DHL Paket", country: "DE", website: "https://www.dhl.de/en/privatkunden/pakete-empfangen/verfolgen.html"),
    ]

    public static func find(code: Int?) -> CarrierInfo? {
        guard let code else { return nil }
        return featured.first { $0.code == code }
    }

    public static func search(_ query: String) -> [CarrierInfo] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return featured }
        return featured.filter { $0.name.localizedStandardContains(text) || $0.country.localizedStandardContains(text) }
    }

    public static func trackingPage(for number: String) -> URL? {
        var components = URLComponents(string: "https://www.17track.net/pt")
        components?.queryItems = [URLQueryItem(name: "nums", value: number)]
        return components?.url
    }

    public static func externalTracker(for carrierCode: Int?) -> URL? {
        guard carrierCode == 101332 else { return nil }
        return URL(string: "https://www.4tracking.net/pt/carriers/shopee-express-brazil")
    }
}
