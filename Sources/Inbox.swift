import Foundation

func localized(_ english: String, _ chinese: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}

struct Note {
    let url: URL
    let title: String
    let excerpt: String

    var obsidianURL: URL {
        var parts = URLComponents()
        parts.scheme = "obsidian"
        parts.host = "open"
        parts.queryItems = [URLQueryItem(name: "path", value: url.path)]
        // A literal plus can be decoded as a space by URLSearchParams.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }
}

private extension String {
    func replacing(_ pattern: String, with value: String = "") -> String {
        replacingOccurrences(of: pattern, with: value, options: .regularExpression)
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var readable: String {
        self.replacing(#"!\[\[[^\]]+\]\]|!\[[^\]]*\]\([^)]*\)"#)
            .replacing(#"\[\[[^\]|]*\|([^\]]+)\]\]"#, with: "$1")
            .replacing(#"\[\[([^\]]+)\]\]"#, with: "$1")
            .replacing(#"\[([^\]]+)\]\([^)]+\)"#, with: "$1")
            .replacing(#"<[^>]+>|\*\*|__|==|`"#)
            .replacing(#"^\s*(?:>\s*|[-*+]\s+|\d+[.)]\s+|\[[ xX]\]\s*)+"#)
            .replacing(#"\s+"#, with: " ").trimmed
    }
}

func readNote(_ url: URL) throws -> Note {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let bytes = try handle.read(upToCount: 131072) ?? Data()
    let text = String(decoding: bytes, as: UTF8.self)
        .trimmingCharacters(in: CharacterSet(charactersIn: "\u{feff}"))
    let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .newlines) }
    var fields: [String: String] = [:]
    var start = 0
    if lines.first?.trimmed == "---",
       let end = lines.indices.dropFirst().first(where: { ["---", "..."].contains(lines[$0].trimmed) }) {
        start = end + 1
        for i in 1..<end {
            let line = lines[i]
            guard line.first?.isWhitespace == false, let split = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<split]).lowercased()
            guard ["title", "标题", "summary", "description", "摘要"].contains(key) else { continue }
            var value = String(line[line.index(after: split)...]).trimmed
            if ["|", ">", "|-", ">-", "|+", ">+"].contains(value) {
                value = lines[(i+1)..<end].prefix { $0.first?.isWhitespace == true || $0.isEmpty }
                    .map { $0.trimmed }.joined(separator: " ")
            }
            fields[key] = value.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")).readable
        }
    }
    let body = lines.dropFirst(start)
    let heading = body.first(where: { $0.hasPrefix("# ") }).map { String($0.dropFirst(2)).readable }
    let filename = url.deletingPathExtension().lastPathComponent
    let title = [fields["title"], fields["标题"], heading, filename].compactMap { $0 }.first { !$0.isEmpty } ?? filename
    var excerpt = [fields["summary"], fields["摘要"], fields["description"]].compactMap { $0 }.first {
        !$0.isEmpty && $0 != title && $0 != "null" && !$0.hasPrefix("http")
    } ?? ""
    if excerpt.isEmpty {
        var fence: String?
        for line in body {
            let raw = line.trimmed
            if let marker = fence {
                if raw.hasPrefix(marker) { fence = nil }
                continue
            }
            if raw.hasPrefix("```") || raw.hasPrefix("~~~") { fence = String(raw.prefix(3)); continue }
            if raw.isEmpty || raw.hasPrefix("#") || raw.hasPrefix("|") || raw.hasPrefix("<!--")
                || raw.hasPrefix("> [!") || raw == "---" { continue }
            let cleaned = raw.readable
            if cleaned.isEmpty || cleaned == title || cleaned.hasPrefix("http") { continue }
            excerpt += (excerpt.isEmpty ? "" : " ") + cleaned
            if excerpt.count >= 180 { break }
        }
    }
    let fallback = localized("Open the note to read more.", "打开原文，查看完整笔记。")
    return Note(url: url, title: title, excerpt: excerpt.isEmpty ? fallback : String(excerpt.prefix(320)))
}

enum InboxError: LocalizedError {
    case empty, unreadable
    var errorDescription: String? {
        switch self {
        case .empty: return localized("No .md files found. Right-click to change folders.", "没有找到 .md 笔记。右键可更换文件夹。")
        case .unreadable: return localized("Check folder access and offline availability.", "请检查文件访问权限和云端文件下载状态。")
        }
    }
}

final class Inbox {
    private let roots: [URL]
    private var seen = Set<URL>()
    private var last: URL?
    init(roots: [URL]) {
        self.roots = roots.map { $0.standardizedFileURL }.sorted { $0.pathComponents.count > $1.pathComponents.count }
    }

    func sourceFolder(for url: URL) -> String {
        roots.first { url.pathComponents.starts(with: $0.pathComponents) }?.lastPathComponent ?? "NoteRecall"
    }

    func files() throws -> [URL] {
        let manager = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey]
        var folders = roots
        var visited = Set<String>()
        var result: [URL] = []
        var incomplete = false
        while let folder = folders.popLast() {
            guard visited.insert(folder.standardizedFileURL.path).inserted else { continue }
            guard let info = try? folder.resourceValues(forKeys: [.isSymbolicLinkKey]),
                  info.isSymbolicLink == false,
                  let entries = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                  options: [.skipsHiddenFiles]) else {
                incomplete = true
                continue
            }
            for url in entries {
                guard let info = try? url.resourceValues(forKeys: Set(keys)) else { incomplete = true; continue }
                guard info.isSymbolicLink == false else { continue }
                if info.isDirectory == true { folders.append(url) }
                else if info.isRegularFile == true && url.pathExtension.lowercased() == "md" { result.append(url.standardizedFileURL) }
            }
        }
        if result.isEmpty && incomplete { throw InboxError.unreadable }
        return result
    }

    func draw() throws -> Note {
        let files = try files()
        guard !files.isEmpty else { throw InboxError.empty }
        seen.formIntersection(files)
        // Try unread notes first. If the only ones left are unavailable in iCloud,
        // restart the deck with readable entries. Avoid repeating across the boundary.
        for pass in 0..<2 {
            var candidates = files.filter { !seen.contains($0) }.shuffled()
            if candidates.count > 1, let last, let i = candidates.firstIndex(of: last) {
                candidates.append(candidates.remove(at: i))
            }
            for file in candidates {
                if let note = try? readNote(file) {
                    seen.insert(file)
                    last = file
                    return note
                }
            }
            if pass == 0 { seen.removeAll() }
        }
        throw InboxError.unreadable
    }
}
