import Foundation

// MARK: - Public types

struct UsageData {
    struct Window {
        let utilization: Double   // 0–100
        let resetsAt: Date
    }
    let fiveHour: Window
    let sevenDay: Window
}

enum UsageError: LocalizedError {
    case unauthorized
    case httpError(Int)
    case decodeFailed

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Unauthorized — token is invalid. Run `claude` in terminal to re-authenticate."
        case .httpError(let code):
            return "Usage API returned HTTP \(code)."
        case .decodeFailed:
            return "Failed to parse usage response."
        }
    }
}

// MARK: - UsageClient

final class UsageClient {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchUsage(token: String) async throws -> UsageData {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        request.setValue("Bearer \(token)",    forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20",   forHTTPHeaderField: "anthropic-beta")
        request.setValue("claude-code/2.0.31", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json",   forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.data(for: request)
        let http = response as! HTTPURLResponse

        switch http.statusCode {
        case 200:       break
        case 401:       throw UsageError.unauthorized
        default:        throw UsageError.httpError(http.statusCode)
        }

        guard let raw = try? JSONDecoder().decode(RawUsage.self, from: data) else {
            throw UsageError.decodeFailed
        }
        return raw.toUsageData()
    }
}

// MARK: - Private decoding

private extension UsageClient {

    struct RawUsage: Decodable {
        struct RawWindow: Decodable {
            let utilization: Double
            let resetsAt: String

            enum CodingKeys: String, CodingKey {
                case utilization
                case resetsAt = "resets_at"
            }
        }
        let fiveHour: RawWindow
        let sevenDay: RawWindow

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }

        func toUsageData() -> UsageData {
            UsageData(
                fiveHour: .init(utilization: fiveHour.utilization, resetsAt: parseISO(fiveHour.resetsAt)),
                sevenDay: .init(utilization: sevenDay.utilization, resetsAt: parseISO(sevenDay.resetsAt))
            )
        }

        private func parseISO(_ string: String) -> Date {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = f.date(from: string) { return d }
            f.formatOptions = [.withInternetDateTime]
            return f.date(from: string) ?? .distantFuture
        }
    }
}
