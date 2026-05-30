import SwiftUI

@MainActor
final class UsageViewModel: ObservableObject {

    enum State {
        case loading
        case loaded(UsageData)
        case error(String)
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var lastUpdated: Date?

    private var pollingTask: Task<Void, Never>?
    private let client = UsageClient()

    init() {
        start()
    }

    func start() {
        guard pollingTask == nil else { return }
        pollingTask = Task {
            await refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { break }
                await refresh()
            }
        }
    }

    func refresh() async {
        do {
            let token = try TokenManager.shared.resolveToken()
            let usage = try await client.fetchUsage(token: token.accessToken)
            state = .loaded(usage)
            lastUpdated = .now
        } catch {
            state = .error(error.localizedDescription)
        }
    }
}
