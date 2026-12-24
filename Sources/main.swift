import AppKit

final class CardButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class ResizeGrip: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.tertiaryLabelColor.setStroke()
        let lines = NSBezierPath()
        for offset in [0, 4] {
            lines.move(to: CGPoint(x: 5 + offset, y: 6))
            lines.line(to: CGPoint(x: 13, y: 14 - offset))
        }
        lines.lineWidth = 1.5
        lines.lineCapStyle = .round
        lines.stroke()
    }
    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .crosshair)
    }
    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let before = window.frame
        let mouse = NSEvent.mouseLocation
        let area = window.screen?.visibleFrame ?? before
        while let update = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if update.type == .leftMouseUp { break }
            let now = NSEvent.mouseLocation
            let width = max(window.minSize.width, min(area.maxX - before.minX, before.width + now.x - mouse.x))
            let height = max(window.minSize.height, min(before.maxY - area.minY, before.height + mouse.y - now.y))
            window.setFrame(NSRect(x: before.minX, y: before.maxY - height, width: width, height: height), display: true)
        }
    }
}

final class Paper: NSView {
    let heading = NSTextField(labelWithString: "NoteRecall")
    let title = NSTextField(wrappingLabelWithString: "")
    let excerpt = NSTextField(wrappingLabelWithString: "")
    let icon = NSImageView()
    let openNote = CardButton()
    let nextNote = CardButton()
    let grip = ResizeGrip()

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit is NSTextField || hit is NSImageView ? self : hit
    }
    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 20, yRadius: 20)
        NSColor.windowBackgroundColor.setFill()
        shape.fill()
        NSColor.separatorColor.withAlphaComponent(0.32).setStroke()
        shape.stroke()
    }
    override init(frame: NSRect) {
        super.init(frame: frame)
        heading.font = .systemFont(ofSize: 12, weight: .semibold)
        heading.textColor = .secondaryLabelColor
        icon.image = NSImage(systemSymbolName: "tray", accessibilityDescription: nil)
        icon.contentTintColor = .systemPurple
        icon.imageScaling = .scaleProportionallyUpOrDown
        for label in [title, excerpt] {
            label.lineBreakMode = .byWordWrapping
            label.cell?.truncatesLastVisibleLine = true
            label.isSelectable = false
        }
        excerpt.textColor = .secondaryLabelColor
        for button in [openNote, nextNote] {
            button.bezelStyle = .inline
            button.isBordered = false
            button.font = .systemFont(ofSize: 12, weight: .medium)
            button.contentTintColor = .systemPurple
        }
        nextNote.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: localized("Next note", "换一篇"))
        nextNote.setAccessibilityLabel(localized("Next note", "换一篇"))
        nextNote.toolTip = localized("Next note", "换一篇")
        openNote.title = localized("Open ↗", "打开原文 ↗")
        openNote.setAccessibilityLabel(localized("Open note", "打开原文"))
        grip.toolTip = localized("Drag to resize", "拖动调整大小")
        for view in [icon, heading, title, excerpt, openNote, nextNote, grip] as [NSView] { addSubview(view) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        let small = w < 235
        let pad: CGFloat = small ? 13 : 17
        icon.frame = NSRect(x: pad + 1, y: 12, width: 15, height: 15)
        heading.frame = NSRect(x: pad + 21, y: 11, width: w - 2 * pad - 53, height: 18)
        nextNote.frame = NSRect(x: w - pad - 25, y: 6, width: 30, height: 26)
        let bodyWidth = w - 2 * pad
        title.font = .systemFont(ofSize: small ? 16 : 19, weight: .semibold)
        title.maximumNumberOfLines = 2
        let measured = title.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: bodyWidth, height: 1000)).height ?? 25
        let titleHeight = min(small ? 41 : 49, ceil(measured) + 1)
        title.frame = NSRect(x: pad, y: 37, width: bodyWidth, height: titleHeight)
        let excerptY = title.frame.maxY + 4
        excerpt.font = .systemFont(ofSize: small ? 12 : 14)
        excerpt.frame = NSRect(x: pad, y: excerptY, width: bodyWidth, height: max(0, h - 38 - excerptY))
        openNote.frame = NSRect(x: pad - 6, y: h - 32, width: 83, height: 25)
        grip.frame = NSRect(x: w - 24, y: h - 24, width: 20, height: 20)
    }
}

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var inbox: Inbox?
    private var choosing = false
    private let worker = DispatchQueue(label: "NoteRecall.read", qos: .utility)
    private let sizes = [NSSize(width: 170, height: 170), NSSize(width: 354, height: 170), NSSize(width: 354, height: 354)]
    private let paper = Paper(frame: .zero)
    private var panel: NSPanel!
    private var current: Note?
    private var loading = false
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        let savedSize = defaults.string(forKey: "size").map(NSSizeFromString) ?? sizes[1]
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: savedSize), styleMask: [.borderless, .nonactivatingPanel, .resizable],
                        backing: .buffered, defer: false)
        panel.title = "NoteRecall"
        panel.setAccessibilityLabel(panel.title)
        panel.minSize = sizes[0]
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.contentView = paper
        paper.openNote.target = self
        paper.openNote.action = #selector(openNote)
        paper.nextNote.target = self
        paper.nextNote.action = #selector(next)
        let menu = NSMenu()
        for (i, label) in [localized("Small", "小号"), localized("Medium", "中号"), localized("Large", "大号")].enumerated() {
            let item = menu.addItem(withTitle: label, action: #selector(applyPreset(_:)), keyEquivalent: "")
            item.tag = i
            item.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: localized("Next note", "换一篇"), action: #selector(next), keyEquivalent: "").target = self
        menu.addItem(withTitle: localized("Choose folders…", "选择文件夹…"), action: #selector(chooseFolders), keyEquivalent: "").target = self
        menu.addItem(withTitle: localized("Quit NoteRecall", "退出桌面卡片"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
        paper.menu = menu
        paper.title.stringValue = localized("Choosing a note…", "正在抽取笔记…")
        paper.openNote.isEnabled = false
        let origin = defaults.string(forKey: "position").map(NSPointFromString)
        if let origin { panel.setFrameOrigin(origin) }
        fitToScreen(initial: origin == nil)
        panel.delegate = self
        if let paths = defaults.stringArray(forKey: "folders"), !paths.isEmpty {
            useFolders(paths.map { URL(fileURLWithPath: $0, isDirectory: true) })
        } else {
            chooseFolders()
        }
    }

    private func useFolders(_ urls: [URL]) {
        timer?.invalidate()
        current = nil
        loading = false
        paper.openNote.isEnabled = false
        paper.heading.stringValue = "NoteRecall"
        paper.title.stringValue = localized("Choosing a note…", "正在抽取笔记…")
        paper.excerpt.stringValue = ""
        paper.needsLayout = true
        inbox = Inbox(roots: urls)
        panel.orderFrontRegardless()
        next()
    }

    @objc func chooseFolders() {
        guard !choosing else { return }
        choosing = true
        defer { choosing = false }
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        picker.message = localized("Choose folders whose Markdown notes may appear on your desktop.",
                                   "请选择允许在桌面上展示 Markdown 笔记的文件夹。")
        NSApp.activate(ignoringOtherApps: true)
        guard picker.runModal() == .OK, !picker.urls.isEmpty else {
            if inbox == nil { NSApp.terminate(nil) }
            return
        }
        UserDefaults.standard.set(picker.urls.map { $0.path }, forKey: "folders")
        useFolders(picker.urls)
    }

    private func fitToScreen(initial: Bool = false) {
        guard let area = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        var f = panel.frame
        f.size.width = min(area.width, max(sizes[0].width, f.width))
        f.size.height = min(area.height, max(sizes[0].height, f.height))
        if initial { f.origin = NSPoint(x: area.minX + 24, y: area.minY + 24) }
        f.origin.x = min(max(f.minX, area.minX), area.maxX - f.width)
        f.origin.y = min(max(f.minY, area.minY), area.maxY - f.height)
        if panel.frame != f { panel.setFrame(f, display: true) }
    }
    @objc func applyPreset(_ sender: NSMenuItem) {
        let size = sizes[sender.tag], old = panel.frame
        panel.setFrame(NSRect(x: old.minX, y: old.maxY - size.height, width: size.width, height: size.height), display: true)
        fitToScreen()
    }
    func windowDidResize(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromSize(panel.frame.size), forKey: "size")
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: "position")
        panel.invalidateShadow()
    }
    func windowDidMove(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: "position")
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) { if panel != nil { fitToScreen() } }

    @objc func next() {
        guard let inbox, !loading else { return }
        loading = true
        paper.nextNote.isEnabled = false
        timer?.invalidate()
        worker.async { [self, inbox] in
            let result = Result { try inbox.draw() }
            DispatchQueue.main.async { [self] in
                // A folder change can finish while the previous scan is running.
                guard self.inbox === inbox else { return }
                switch result {
                case .success(let note):
                    current = note
                    paper.heading.stringValue = inbox.sourceFolder(for: note.url)
                    paper.title.stringValue = note.title
                    paper.excerpt.stringValue = note.excerpt
                case .failure(let error):
                    current = nil
                    paper.heading.stringValue = "NoteRecall"
                    paper.title.stringValue = localized("No notes available", "暂时没有可显示的笔记")
                    paper.excerpt.stringValue = error.localizedDescription
                }
                paper.needsLayout = true
                paper.openNote.isEnabled = current != nil
                paper.nextNote.isEnabled = true
                loading = false
                timer = Timer.scheduledTimer(withTimeInterval: current == nil ? 60 : 30 * 60, repeats: false) { [weak self] _ in self?.next() }
                timer?.tolerance = 10
            }
        }
    }
    @objc func openNote() {
        guard let note = current else { return }
        if !FileManager.default.fileExists(atPath: note.url.path) {
            current = nil
            paper.openNote.isEnabled = false
            paper.excerpt.stringValue = localized("Note moved. Refresh to pick another.", "笔记已移动。点右上角刷新。")
        } else if !NSWorkspace.shared.open(note.obsidianURL) {
            paper.excerpt.stringValue = localized("Check that Obsidian is installed.", "请确认 Obsidian 可以启动，再试一次。")
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
app.run()
