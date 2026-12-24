import Foundation

let fm = FileManager.default
let tmp = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString, isDirectory: true)
try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tmp) }

func write(_ path: String, _ contents: String) throws -> URL {
    let url = tmp.appendingPathComponent(path)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try contents.write(to: url, atomically: true, encoding: .utf8)
    return url.standardizedFileURL
}

var count = 0
func check(_ success: Bool, _ description: String) {
    guard success else { fatalError(description) }
    count += 1
    print("PASS", description)
}

let first = try write("Notes/A + B #1/回忆.md", """
---
title: "A title"
summary: >
  line one
  line two
---
# Other title
Body
""")
let second = try write("Notes/回忆.md", "# 标题\n\n```swift\nhidden\n```\n- **Read** [[page|this]] [link](https://example.org)")
let third = try write("Books/Blank.MD", "")
let root = second.deletingLastPathComponent()
let child = first.deletingLastPathComponent()
let books = third.deletingLastPathComponent()
let hidden = try write("Notes/.private/private.md", "ignore")
_ = try write("Notes/.draft.md", "ignore")
_ = try write("Notes/photo.png", "ignore")
try fm.createSymbolicLink(at: root.appendingPathComponent("alias.md"), withDestinationURL: hidden)
try fm.createSymbolicLink(at: child.appendingPathComponent("loop"), withDestinationURL: root)

let inbox = Inbox(roots: [root, child, books, root])
let files = try inbox.files()
check(files.count == 3 && Set(files) == Set([first, second, third]), "multiple and nested roots, hidden files, links, case")
check(inbox.sourceFolder(for: first) == child.lastPathComponent, "most specific folder")
let a = try readNote(first)
let b = try readNote(second)
let c = try readNote(third)
check(a.title == "A title" && a.excerpt == "line one line two", "front matter priority and folded summary")
check(b.title == "标题" && b.excerpt == "Read this link", "heading, code fences and inline Markdown")
check(c.title == "Blank" && !c.excerpt.isEmpty, "empty file fallback")
let path = URLComponents(url: a.obsidianURL, resolvingAgainstBaseURL: false)?.queryItems?.first
check(a.obsidianURL.absoluteString.hasPrefix("obsidian://open?path=") && path?.value == first.path
      && a.obsidianURL.absoluteString.contains("%2B") && a.obsidianURL != b.obsidianURL, "Unicode, spaces, plus and duplicate names")
var previous: URL?
for _ in 1...10 {
    let round = try (1...3).map { _ in try inbox.draw().url }
    precondition(Set(round) == Set(files) && round.first != previous, "unexpected repeat")
    previous = round.last
}
check(previous != nil, "ten shuffle rounds without immediate repeats")
try fm.removeItem(at: third)
let afterRemoval = try inbox.files()
check(!afterRemoval.contains(third), "refresh after deletion")
do {
    _ = try Inbox(roots: [books]).draw()
    fatalError("expected empty folder")
} catch InboxError.empty { check(true, "empty folder") }
do {
    _ = try Inbox(roots: [tmp.appendingPathComponent("missing")]).draw()
    fatalError("expected inaccessible folder")
} catch InboxError.unreadable { check(true, "inaccessible folder") }
let contents = "---\n标题: 摘录\n摘要: " + String(repeating: "字", count: 500) + "\n---"
let chinese = try write("Books/Long.md", contents)
let long = try readNote(chinese)
check(long.title == "摘录" && long.excerpt.count == 320, "Chinese metadata and excerpt limit")
check(try Data(contentsOf: chinese) == Data(contents.utf8), "source bytes unchanged")

let samples = Inbox(roots: [URL(fileURLWithPath: "Examples", isDirectory: true)])
let titles = try (1...2).map { _ in try samples.draw().title }
check(Set(titles) == ["A walk without headphones", "窗边的薄荷"], "both bundled examples parse")
print(count, "checks passed")
