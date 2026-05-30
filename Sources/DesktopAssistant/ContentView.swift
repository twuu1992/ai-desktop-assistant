import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch viewModel.state {
            case .loading:
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding()

            case .loaded(let usage):
                VStack(alignment: .leading, spacing: 16) {
                    UsageRowView(
                        title: "5 hours",
                        iconName: "clock_loader_10",
                        window: usage.fiveHour,
                        resetLabel: timeRemaining(until: usage.fiveHour.resetsAt)
                    )
                    UsageRowView(
                        title: "Weekly",
                        iconName: "calendar_clock",
                        window: usage.sevenDay,
                        resetLabel: "Resets \(usage.sevenDay.resetsAt.formatted(date: .abbreviated, time: .omitted))"
                    )
                }
                .padding()

                Divider()

                HStack {
                    if let updated = viewModel.lastUpdated {
                        Text("Updated \(updated, style: .relative) ago")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Refresh") {
                        Task { await viewModel.refresh() }
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)

            case .error(let message):
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                        .font(.callout)
                    Text("Run `claude` in terminal to re-authenticate.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
        }
        .frame(width: 280)
    }

    private func timeRemaining(until date: Date) -> String {
        let s = date.timeIntervalSinceNow
        guard s > 0 else { return "Resetting…" }
        let h = Int(s) / 3600
        let m = (Int(s) % 3600) / 60
        return h > 0 ? "Resets in \(h)h \(m)m" : "Resets in \(m)m"
    }
}

// MARK: - Usage row

private struct UsageRowView: View {
    let title: String
    let iconName: String
    let window: UsageData.Window
    let resetLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(iconName)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 14, height: 14)
                Text(title)
                    .font(.headline)
                Spacer()
                Text("\(Int(window.utilization))%")
                    .font(.headline)
                    .monospacedDigit()
            }
            ProgressView(value: window.utilization / 100)
                .tint(tint(for: window.utilization))
            Text(resetLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func tint(for utilization: Double) -> Color {
        switch utilization {
        case ..<60:  return .green
        case ..<85:  return .yellow
        default:     return .red
        }
    }
}
