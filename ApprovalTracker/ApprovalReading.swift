import Foundation

struct ApprovalReading: Identifiable, Codable, Sendable {
    var id: UUID
    var fetchedAt: Date
    var pageUpdatedAt: Date?
    var approval: Double?
    var disapproval: Double?
    var netApproval: Double?
}
