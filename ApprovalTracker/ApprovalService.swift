import Foundation
import SwiftSoup

struct ParsedApprovalData: Sendable {
    let approval: Double?
    let disapproval: Double?
    let netApproval: Double?
    let pageUpdatedAt: Date?
}

enum ApprovalServiceError: Error {
    case invalidResponse(statusCode: Int)
    case invalidEncoding
}

struct ApprovalService {
    static let pageURL = URL(string: "https://www.natesilver.net/p/trump-approval-ratings-nate-silver-bulletin")!

    static func fetch() async throws -> ParsedApprovalData {
        var request = URLRequest(url: pageURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ApprovalServiceError.invalidResponse(statusCode: http.statusCode)
        }
        guard let html = String(data: data, encoding: .utf8) else {
            throw ApprovalServiceError.invalidEncoding
        }

        return try parse(html: html)
    }

    // Exposed for testing without a network call
    static func parse(html: String) throws -> ParsedApprovalData {
        let doc = try SwiftSoup.parse(html)
        let pageText = try doc.text()

        return ParsedApprovalData(
            approval: parsePercent(from: pageText, keyword: "approve"),
            disapproval: parsePercent(from: pageText, keyword: "disapprove"),
            netApproval: parseNetApproval(from: pageText),
            pageUpdatedAt: parseStructuredDate(from: doc) ?? parseDateFromText(pageText)
        )
    }

    // MARK: - Value parsers

    private static func parsePercent(from text: String, keyword: String) -> Double? {
        let patterns = [
            "(?i)\(keyword)[^\\d]{0,40}(\\d+\\.?\\d*)\\s*%",
            "(?i)(\\d+\\.?\\d*)\\s*%\\s*\(keyword)",
        ]
        return firstCapture(from: text, patterns: patterns).flatMap(Double.init)
    }

    private static func parseNetApproval(from text: String) -> Double? {
        let patterns = [
            #"(?i)net approval[^\d\-+]{0,60}(-?\d+\.?\d*)"#,
            #"(?i)(-\d+\.?\d*|\+\d+\.?\d*)\s*(?:net approval|net approval rating)"#,
        ]
        return firstCapture(from: text, patterns: patterns).flatMap(Double.init)
    }

    // MARK: - Date parsers

    /// Prefer structured JSON-LD dateModified/datePublished over plain-text heuristics.
    private static func parseStructuredDate(from doc: Document) -> Date? {
        guard let scripts = try? doc.select("script[type='application/ld+json']").array() else { return nil }
        let iso = ISO8601DateFormatter()

        for script in scripts {
            guard let json = try? script.html(),
                  let data = json.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }

            for key in ["dateModified", "datePublished"] {
                if let str = obj[key] as? String, let date = iso.date(from: str) {
                    return date
                }
            }
        }
        return nil
    }

    private static func parseDateFromText(_ text: String) -> Date? {
        let monthNames = "(?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:tember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)"
        let dateCapture = "(\(monthNames)\\s+\\d{1,2},?\\s*\\d{4})"
        let patterns = [
            "(?i)updated\\s+\(dateCapture)",
            dateCapture,
        ]

        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US")

        for pattern in patterns {
            guard let raw = firstCapture(from: text, patterns: [pattern]) else { continue }
            let dateStr = raw.trimmingCharacters(in: .whitespaces)
            for format in ["MMMM d, yyyy", "MMMM d yyyy", "MMM d, yyyy", "MMM d yyyy"] {
                fmt.dateFormat = format
                if let date = fmt.date(from: dateStr) { return date }
            }
        }
        return nil
    }

    // MARK: - Regex helper

    private static func firstCapture(from text: String, patterns: [String]) -> String? {
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let nsRange = NSRange(text.startIndex..., in: text)
            guard let match = regex.firstMatch(in: text, range: nsRange),
                  match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: text)
            else { continue }
            return String(text[range])
        }
        return nil
    }
}
