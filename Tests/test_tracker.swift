#!/usr/bin/env swift

// Smoke test — compiles and runs the implementation files directly.
// Usage: swift test_tracker.swift

// Pull in the implementation (relative to this file's directory)
#sourceLocation(file: "Sources/DesktopAssistant/TokenManager.swift", line: 1)
// -- included via compile flags below --

import Foundation
import Security

// ── inline the implementation so `swift test_tracker.swift` works standalone ──

// MARK: TokenManager (from TokenManager.swift)

struct OAuthToken {
    let accessToken: String
    let expiresAt: Date
}

enum TokenError: LocalizedError {
    case notFound, expired
    var errorDescription: String? {
        switch self {
        case .notFound:  return "No credentials found. Run `claude` in terminal to authenticate."
        case .expired:   return "All credentials are expired. Run `claude` in terminal to re-authenticate."
        }
    }
}

final class TokenManager {
    static let shared = TokenManager()

    func resolveToken() throws -> OAuthToken {
        let candidates = [readKeychain(), readCredentialsFile()].compactMap { $0 }
        guard !candidates.isEmpty else { throw TokenError.notFound }
        let best = candidates.max(by: { $0.expiresAt < $1.expiresAt })!
        guard best.expiresAt > Date() else { throw TokenError.expired }
        return best
    }

    private struct RawCredentials: Decodable {
        struct OAuth: Decodable { let accessToken: String; let expiresAt: Double }
        let claudeAiOauth: OAuth
        var token: OAuthToken {
            OAuthToken(accessToken: claudeAiOauth.accessToken,
                       expiresAt: Date(timeIntervalSince1970: claudeAiOauth.expiresAt / 1000))
        }
    }

    private func readKeychain() -> OAuthToken? {
        let query: [String: Any] = [
            kSecClass as String:        kSecClassGenericPassword,
            kSecAttrService as String:  "Claude Code-credentials",
            kSecReturnData as String:   true,
            kSecMatchLimit as String:   kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let raw = try? JSONDecoder().decode(RawCredentials.self, from: data)
        else { return nil }
        return raw.token
    }

    private func readCredentialsFile() -> OAuthToken? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/.credentials.json")
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(RawCredentials.self, from: data)
        else { return nil }
        return raw.token
    }
}

// MARK: UsageClient (from UsageClient.swift)

struct UsageData {
    struct Window { let utilization: Double; let resetsAt: Date }
    let fiveHour: Window
    let sevenDay: Window
}

enum UsageError: LocalizedError {
    case unauthorized, decodeFailed
    case httpError(Int)
    var errorDescription: String? {
        switch self {
        case .unauthorized:       return "Unauthorized — run `claude` to re-authenticate."
        case .httpError(let c):   return "HTTP \(c)"
        case .decodeFailed:       return "Failed to parse usage response."
        }
    }
}

final class UsageClient {
    func fetchUsage(token: String) async throws -> UsageData {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.setValue("Bearer \(token)",    forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20",   forHTTPHeaderField: "anthropic-beta")
        req.setValue("claude-code/2.0.31", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json",   forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: req)
        let http = response as! HTTPURLResponse
        switch http.statusCode {
        case 200:   break
        case 401:   throw UsageError.unauthorized
        default:    throw UsageError.httpError(http.statusCode)
        }

        struct RawUsage: Decodable {
            struct RawWindow: Decodable {
                let utilization: Double
                let resetsAt: String
                enum CodingKeys: String, CodingKey { case utilization; case resetsAt = "resets_at" }
            }
            let fiveHour: RawWindow
            let sevenDay: RawWindow
            enum CodingKeys: String, CodingKey { case fiveHour = "five_hour"; case sevenDay = "seven_day" }
        }
        guard let raw = try? JSONDecoder().decode(RawUsage.self, from: data) else {
            throw UsageError.decodeFailed
        }
        return UsageData(
            fiveHour: .init(utilization: raw.fiveHour.utilization, resetsAt: parseISO(raw.fiveHour.resetsAt)),
            sevenDay: .init(utilization: raw.sevenDay.utilization, resetsAt: parseISO(raw.sevenDay.resetsAt))
        )
    }
}

func parseISO(_ string: String) -> Date {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: string) { return d }
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: string) ?? .distantFuture
}

// MARK: - Smoke test

func relativeTime(_ date: Date) -> String {
    let s = date.timeIntervalSinceNow
    if s <= 0 { return "now" }
    let m = Int(s / 60); let h = m / 60
    return h > 0 ? "\(h)h \(m % 60)m" : "\(m)m \(Int(s) % 60)s"
}

await {
    print("=== Claude Plan Usage Tracker — smoke test ===\n")

    // Part 1
    let token: OAuthToken
    do {
        token = try TokenManager.shared.resolveToken()
        let remaining = relativeTime(token.expiresAt)
        print("✅ Token resolved — expires in \(remaining)")
    } catch {
        print("❌ \(error.localizedDescription)")
        return
    }

    // Part 2
    do {
        let usage = try await UsageClient().fetchUsage(token: token.accessToken)
        print("\n📊 Usage:")
        print("  5-hour:  \(usage.fiveHour.utilization)%   resets in \(relativeTime(usage.fiveHour.resetsAt))")
        print("  7-day:   \(usage.sevenDay.utilization)%   resets in \(relativeTime(usage.sevenDay.resetsAt))")
    } catch {
        print("❌ \(error.localizedDescription)")
    }
}()
