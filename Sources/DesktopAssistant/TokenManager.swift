import Foundation
import Security

// MARK: - Public types

struct OAuthToken {
    let accessToken: String
    let expiresAt: Date
}

enum TokenError: LocalizedError {
    case notFound
    case expired

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "No credentials found. Run `claude` in terminal to authenticate."
        case .expired:
            return "All credentials are expired. Run `claude` in terminal to re-authenticate."
        }
    }
}

// MARK: - TokenManager

final class TokenManager {
    static let shared = TokenManager()

    /// Returns the best available token (latest expiresAt across all sources).
    /// Throws `TokenError` if no valid token exists.
    func resolveToken() throws -> OAuthToken {
        let candidates = [readKeychain(), readCredentialsFile()].compactMap { $0 }
        guard !candidates.isEmpty else { throw TokenError.notFound }

        let best = candidates.max(by: { $0.expiresAt < $1.expiresAt })!
        guard best.expiresAt > Date() else { throw TokenError.expired }
        return best
    }
}

// MARK: - Private source readers

private extension TokenManager {

    // Shared JSON structure for both sources
    struct RawCredentials: Decodable {
        struct OAuth: Decodable {
            let accessToken: String
            let expiresAt: Double   // milliseconds since epoch
        }
        let claudeAiOauth: OAuth

        var token: OAuthToken {
            OAuthToken(
                accessToken: claudeAiOauth.accessToken,
                expiresAt: Date(timeIntervalSince1970: claudeAiOauth.expiresAt / 1000)
            )
        }
    }

    func readKeychain() -> OAuthToken? {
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

    func readCredentialsFile() -> OAuthToken? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/.credentials.json")
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(RawCredentials.self, from: data)
        else { return nil }
        return raw.token
    }
}
