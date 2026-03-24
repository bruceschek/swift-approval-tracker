import SwiftUI

struct ContentView: View {
    @Environment(ApprovalViewModel.self) private var viewModel

    var body: some View {
        NavigationStack {
            List {
                if let latest = viewModel.readings.first {
                    Section("Latest") {
                        CurrentReadingView(reading: latest)
                    }
                }

                Section(viewModel.readings.isEmpty ? "History" : "History (\(viewModel.readings.count) readings)") {
                    if viewModel.readings.isEmpty {
                        ContentUnavailableView(
                            "No Data Yet",
                            systemImage: "chart.line.downtrend.xyaxis",
                            description: Text("Tap refresh to fetch the latest approval ratings.")
                        )
                    } else {
                        ForEach(viewModel.readings) { reading in
                            ReadingRow(reading: reading)
                        }
                    }
                }
            }
            .navigationTitle("Trump Approval")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if viewModel.isLoading {
                        ProgressView()
                    } else {
                        Button {
                            Task { await viewModel.fetchAndStore() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                }
            }
            .alert("Fetch Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        .task {
            viewModel.startPolling()
        }
    }
}

// MARK: - Current reading (top card)

struct CurrentReadingView: View {
    let reading: ApprovalReading

    private var netColor: Color {
        guard let net = reading.netApproval else { return .primary }
        return net >= 0 ? .green : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let net = reading.netApproval {
                HStack {
                    Text("Net Approval")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%+.1f", net))
                        .font(.title.bold())
                        .foregroundStyle(netColor)
                }
            }

            Divider()

            HStack {
                ApprovalPill(label: "Approve", value: reading.approval, color: .green)
                Spacer()
                ApprovalPill(label: "Disapprove", value: reading.disapproval, color: .red)
            }

            Divider()

            if let updated = reading.pageUpdatedAt {
                LabeledDate(label: "Page updated", date: updated, style: .date)
            }
            LabeledDate(label: "Fetched", date: reading.fetchedAt, style: .relative)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - History row

struct ReadingRow: View {
    let reading: ApprovalReading

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 12) {
                    if let net = reading.netApproval {
                        Text(String(format: "Net %+.1f", net))
                            .font(.subheadline.bold())
                            .foregroundStyle(net >= 0 ? .green : .red)
                    }
                    if let a = reading.approval {
                        Text(String(format: "A %.1f%%", a))
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                    if let d = reading.disapproval {
                        Text(String(format: "D %.1f%%", d))
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                if let updated = reading.pageUpdatedAt {
                    Text("Page: \(updated.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            Text(reading.fetchedAt, style: .relative)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Reusable sub-views

struct ApprovalPill: View {
    let label: String
    let value: Double?
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let v = value {
                Text(String(format: "%.1f%%", v))
                    .font(.headline)
                    .foregroundStyle(color)
            } else {
                Text("—")
                    .font(.headline)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct LabeledDate: View {
    let label: String
    let date: Date
    let style: Text.DateStyle

    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(date, style: style)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
