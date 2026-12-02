import Foundation

public enum ElapsedTimeParser {
    /// Minutes without a suffix; h/m/s notation; H:MM or H:MM:SS.
    public static func parse(_ input: String) -> TimeInterval? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return nil }
        if text.contains(":") {
            let pieces = text.split(separator: ":", omittingEmptySubsequences: false)
            guard (2...3).contains(pieces.count),
                  pieces.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }),
                  let hours = Double(pieces[0]), let minutes = Double(pieces[1]),
                  minutes < 60 else { return nil }
            let seconds = pieces.count == 3 ? Double(pieces[2]) : 0
            guard let seconds, seconds < 60 else { return nil }
            return bounded(hours * 3600 + minutes * 60 + seconds)
        }
        if text.allSatisfy({ $0.isNumber }) {
            return Double(text).flatMap { bounded($0 * 60) }
        }
        guard let regex = try? NSRegularExpression(pattern: #"^(?:(\d+)h\s*)?(?:(\d+)m\s*)?(?:(\d+)s)?$"#),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let units: [Double] = [3600, 60, 1]
        var total: Double = 0
        var hasValue = false
        for index in 1...3 {
            if let range = Range(match.range(at: index), in: text), let value = Double(text[range]) {
                total += value * units[index - 1]
                hasValue = true
            }
        }
        return hasValue ? bounded(total) : nil
    }

    private static func bounded(_ seconds: Double) -> TimeInterval? {
        seconds.isFinite && seconds >= 0 && seconds <= 7 * 86400 ? seconds : nil
    }
}
