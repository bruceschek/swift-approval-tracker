import Foundation

struct PersistenceStore {
    private static var fileURL: URL {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("approval_readings.json")
    }

    static func save(_ readings: [ApprovalReading]) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(readings)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("[PersistenceStore] save failed: \(error)")
        }
    }

    static func load() -> [ApprovalReading] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode([ApprovalReading].self, from: data)
        } catch {
            print("[PersistenceStore] load failed: \(error)")
            return []
        }
    }

    /// Convenience for debug inspection
    static var filePath: String { fileURL.path }
}
