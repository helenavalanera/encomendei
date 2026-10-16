import Foundation

public final class ParcelStore {
    public private(set) var parcels: [Parcel] = []
    public let fileURL: URL

    public init(fileURL: URL? = nil) throws {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            self.fileURL = base.appendingPathComponent("EncomendasBar", isDirectory: true).appendingPathComponent("encomendas.json")
        }
        try load()
    }

    public func upsert(_ parcel: Parcel) throws {
        let previous = parcels
        if let index = parcels.firstIndex(where: { $0.id == parcel.id }) {
            parcels[index] = parcel
        } else {
            parcels.append(parcel)
        }
        do { try save() } catch { parcels = previous; throw error }
    }

    public func remove(id: UUID) throws {
        let previous = parcels
        parcels.removeAll { $0.id == id }
        do { try save() } catch { parcels = previous; throw error }
    }

    private func load() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        parcels = try JSONDecoder().decode([Parcel].self, from: Data(contentsOf: fileURL))
    }

    private func save() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(parcels).write(to: fileURL, options: .atomic)
    }
}
