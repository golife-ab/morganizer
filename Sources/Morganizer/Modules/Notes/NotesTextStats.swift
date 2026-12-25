import Foundation

public enum NotesTextStats {
    public static func characterCount(for text: String) -> Int {
        text.count
    }

    public static func wordCount(for text: String) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        return trimmed
            .split { $0.isWhitespace }
            .count
    }
}