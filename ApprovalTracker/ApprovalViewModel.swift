import Foundation
import BackgroundTasks
import Observation

@Observable
@MainActor
final class ApprovalViewModel: Sendable {
    static let bgTaskIdentifier = "com.bruceschechter.ApprovalTracker.refresh"

    var readings: [ApprovalReading] = []
    var isLoading = false
    var errorMessage: String?

    private var pollTask: Task<Void, Never>?

    init() {
        readings = PersistenceStore.load()
    }

    // MARK: - Polling

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.fetchAndStore()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15 * 60))
                guard !Task.isCancelled else { return }
                await self.fetchAndStore()
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    // MARK: - Fetch

    func fetchAndStore() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let parsed = try await ApprovalService.fetch()
            let reading = ApprovalReading(
                id: UUID(),
                fetchedAt: .now,
                pageUpdatedAt: parsed.pageUpdatedAt,
                approval: parsed.approval,
                disapproval: parsed.disapproval,
                netApproval: parsed.netApproval
            )
            readings.insert(reading, at: 0)
            if readings.count > 10 {
                readings = Array(readings.prefix(10))
            }
            PersistenceStore.save(readings)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Background refresh

    func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.bgTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
