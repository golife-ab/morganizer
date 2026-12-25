import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Text

extension NSAttributedString.Key { static let noteHead = NSAttributedString.Key("morganizerHead") }

/// A picture in a note, with the exact file it came from.
final class NotePicture: NSTextAttachment { var raw = Data() }

final class NoteTextView: NSTextView {
    /// The first line of a note started here is its title, like in Notes.
    private var titled = true
    private static let body = NSFont.systemFont(ofSize: 14.5)

    static func make() -> NoteTextView {
        let t = NoteTextView(usingTextLayoutManager: false)
        t.isRichText = true; t.allowsUndo = true; t.importsGraphics = false; t.drawsBackground = false
        t.textContainerInset = NSSize(width: 14, height: 6)
        t.isVerticallyResizable = true; t.isHorizontallyResizable = false; t.autoresizingMask = [.width]
        t.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        t.textContainer?.widthTracksTextView = true
        t.insertionPointColor = NSColor(Ink.focus)
        t.isAutomaticQuoteSubstitutionEnabled = false; t.isContinuousSpellCheckingEnabled = true; t.usesFontPanel = false
        t.registerForDraggedTypes([.fileURL, .png, .tiff, .string])
        t.setAccessibilityLabel("Note")
        t.typingAttributes = style(1)
        return t
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func cancelOperation(_ sender: Any?) { NoteWindow.shared.hide() }
    override func complete(_ sender: Any?) { NoteWindow.shared.hide() }

    static func style(_ head: Int, bold: Bool = false, italic: Bool = false, underline: Bool = false) -> [NSAttributedString.Key: Any] {
        var f = head == 1 ? NSFont.systemFont(ofSize: 21, weight: .bold) : head == 2 ? .systemFont(ofSize: 17.5, weight: .bold) : head == 3 ? .systemFont(ofSize: 15.5, weight: .semibold) : body
        if bold && head == 0 { f = NSFontManager.shared.convert(f, toHaveTrait: .boldFontMask) }
        if italic { f = NSFontManager.shared.convert(f, toHaveTrait: .italicFontMask) }
        let p = NSMutableParagraphStyle(); p.lineSpacing = 3; p.paragraphSpacing = head > 0 ? 5 : 2
        var a: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: NSColor.white.withAlphaComponent(0.93), .paragraphStyle: p]
        if head > 0 { a[.noteHead] = head }
        if italic { a[.obliqueness] = f.fontDescriptor.symbolicTraits.contains(.italic) ? 0 : 0.16 }
        if underline { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        return a
    }

    static func picture(_ data: Data) -> NSAttributedString? {
        guard let img = NSImage(data: data), img.size.width > 0 else { return nil }
        let a = NotePicture(); a.raw = data
        let k = min(1, 380 / img.size.width, 460 / img.size.height)
        a.image = img; a.bounds = CGRect(x: 0, y: 0, width: img.size.width * k, height: img.size.height * k)
        let s = NSMutableAttributedString(attachment: a); s.addAttributes(style(0), range: NSRange(location: 0, length: s.length)); return s
    }

    static func attributed(_ lines: [NoteLine]) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for (n, l) in lines.enumerated() {
            for p in l.pieces {
                if let d = p.image { if let s = picture(d) { out.append(s) } }
                else { out.append(NSAttributedString(string: p.text, attributes: style(l.head, bold: p.bold, italic: p.italic, underline: p.underline))) }
            }
            if n < lines.count - 1 { out.append(NSAttributedString(string: "\n", attributes: style(l.head))) }
        }
        return out
    }

    static func lines(_ s: NSAttributedString) -> [NoteLine] {
        var out: [NoteLine] = []
        let str = s.string as NSString
        var at = 0
        while at <= str.length {
            let end = str.rangeOfCharacter(from: .newlines, range: NSRange(location: at, length: str.length - at))
            let r = NSRange(location: at, length: (end.location == NSNotFound ? str.length : end.location) - at)
            var line = NoteLine()
            if r.length > 0 {
                line.head = s.attribute(.noteHead, at: r.location, effectiveRange: nil) as? Int ?? 0
                s.enumerateAttributes(in: r) { a, sub, _ in
                    if a[.attachment] != nil { if let d = (a[.attachment] as? NotePicture)?.raw { line.pieces.append(NotePiece(image: d)) }; return }
                    let traits = (a[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
                    let p = NotePiece(text: str.substring(with: sub), bold: line.head == 0 && traits.contains(.bold), italic: traits.contains(.italic) || (a[.obliqueness] as? Double ?? 0) > 0, underline: (a[.underlineStyle] as? Int ?? 0) != 0)
                    if let l = line.pieces.last, l.image == nil, l.bold == p.bold, l.italic == p.italic, l.underline == p.underline { line.pieces[line.pieces.count - 1].text += p.text } else { line.pieces.append(p) }
                }
            }
            out.append(line)
            guard end.location != NSNotFound else { break }
            at = end.location + end.length
        }
        while out.count > 1, out.last?.pieces.isEmpty == true { out.removeLast() }
        return out
    }

    var lines: [NoteLine] { Self.lines(textStorage ?? NSTextStorage()) }

    func load(_ lines: [NoteLine], viewOnly: Bool) {
        titled = NoteHTML.blank(lines) || lines.first?.head == 1
        textStorage?.setAttributedString(Self.attributed(lines))
        undoManager?.removeAllActions()
        isEditable = !viewOnly; isSelectable = true
        setSelectedRange(NSRange(location: string.utf16.count, length: 0))
        typingAttributes = Self.style(string.isEmpty ? 1 : 0)
        scrollRangeToVisible(selectedRange())
        needsDisplay = true
    }

    // MARK: editing

    override func insertNewline(_ sender: Any?) {
        super.insertNewline(sender)
        restyle(at: selectedRange().location, head: 0)
        typingAttributes = Self.style(0)
    }

    private func restyle(at i: Int, head: Int) {
        guard let s = textStorage else { return }
        let r = (s.string as NSString).paragraphRange(for: NSRange(location: min(i, s.length), length: 0))
        guard r.length > 0 else { return }
        s.beginEditing()
        s.enumerateAttributes(in: r) { a, sub, _ in
            guard a[.attachment] == nil, (a[.noteHead] as? Int ?? 0) != head else { return }
            let t = (a[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
            s.setAttributes(Self.style(head, italic: t.contains(.italic), underline: a[.underlineStyle] != nil), range: sub)
        }
        s.endEditing()
    }

    override func didChangeText() {
        super.didChangeText()
        if titled {
            restyle(at: 0, head: 1)
            let caret = selectedRange().location
            if !(string as NSString).substring(to: min(caret, string.utf16.count)).contains(where: \.isNewline) { typingAttributes = Self.style(1) }
        }
        needsDisplay = true
        NotesModel.shared.typed()
    }

    func toggle(_ trait: NSFontDescriptor.SymbolicTraits) {
        guard isEditable, let s = textStorage else { return }
        let r = selectedRange()
        func has(_ a: [NSAttributedString.Key: Any]) -> (Bool, Bool) {
            let t = (a[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
            return (t.contains(.bold), t.contains(.italic) || (a[.obliqueness] as? Double ?? 0) > 0)
        }
        func flip(_ a: [NSAttributedString.Key: Any], on: Bool) -> [NSAttributedString.Key: Any] {
            let h = has(a)
            return Self.style(a[.noteHead] as? Int ?? 0, bold: trait == .bold ? on : h.0, italic: trait == .italic ? on : h.1, underline: (a[.underlineStyle] as? Int ?? 0) != 0)
        }
        let first = r.length > 0 ? s.attributes(at: r.location, effectiveRange: nil) : typingAttributes
        let on = !(trait == .bold ? has(first).0 : has(first).1)
        if r.length == 0 { typingAttributes = flip(typingAttributes, on: on); return }
        guard shouldChangeText(in: r, replacementString: nil) else { return }
        s.enumerateAttributes(in: r) { a, sub, _ in if a[.attachment] == nil { s.setAttributes(flip(a, on: on), range: sub) } }
        didChangeText()
    }

    // MARK: pasting and dropping

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.fileURL, .png, .tiff, .string] }
    /// A picture copied on its own goes out as a picture, so it can be pasted anywhere, here included.
    override func copy(_ sender: Any?) {
        let r = selectedRange()
        guard r.length == 1, let p = textStorage?.attribute(.attachment, at: r.location, effectiveRange: nil) as? NotePicture, let img = NSImage(data: p.raw) else { super.copy(sender); return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([img])
    }
    override func paste(_ sender: Any?) { _ = take(.general) }
    override func readSelection(from pb: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool { take(pb) }

    private func take(_ pb: NSPasteboard) -> Bool {
        guard isEditable else { return false }
        let files = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        if !files.isEmpty {
            let pics = files.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }.compactMap { try? Data(contentsOf: $0) }
            if !pics.isEmpty { insert(images: pics); return true }
            insert(plain: files.map(\.path).joined(separator: "\n")); return true
        }
        if let s = pb.string(forType: .string), !s.isEmpty { insert(plain: s); return true }
        if let d = pb.data(forType: .png) ?? pb.data(forType: .tiff) { insert(images: [d]); return true }
        return false
    }

    private func put(_ s: NSAttributedString) {
        let r = selectedRange()
        guard let store = textStorage, shouldChangeText(in: r, replacementString: s.string) else { return }
        store.replaceCharacters(in: r, with: s)
        setSelectedRange(NSRange(location: r.location + s.length, length: 0))
        didChangeText()
        scrollRangeToVisible(selectedRange())
    }

    func insert(plain: String) {
        let parts = plain.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let s = NSMutableAttributedString(string: String(parts[0]), attributes: typingAttributes)
        if parts.count > 1 { s.append(NSAttributedString(string: "\n" + parts[1], attributes: Self.style(0))) }
        put(s)
        if parts.count > 1 { typingAttributes = Self.style(0) }
    }

    func insert(images: [Data]) {
        guard isEditable else { return }
        let s = NSMutableAttributedString()
        let here = (string as NSString).paragraphRange(for: NSRange(location: selectedRange().location, length: 0))
        if selectedRange().location > here.location { s.append(NSAttributedString(string: "\n", attributes: Self.style(0))) }
        for d in images { if let d = Self.compact(d), let p = Self.picture(d) { s.append(p); s.append(NSAttributedString(string: "\n", attributes: Self.style(0))) } }
        guard s.length > 1 else { NSSound.beep(); return }
        put(s)
        typingAttributes = Self.style(0)
    }

    /// Keeps notes light: 2,000 points on the long side, PNG for screenshots, JPEG for photos.
    static func compact(_ data: Data) -> Data? {
        let o = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2000] as CFDictionary
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, o) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        let png = rep.representation(using: .png, properties: [:])
        if let png, png.count < 1_500_000 || cg.alphaInfo == .premultipliedLast { return png }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) ?? png
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty else { return }
        ("Title" as NSString).draw(at: NSPoint(x: textContainerInset.width + 5, y: textContainerInset.height), withAttributes: [.font: NSFont.systemFont(ofSize: 21, weight: .bold), .foregroundColor: NSColor.white.withAlphaComponent(0.4)])
    }
}

struct NoteEditor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSScrollView {
        let s = NSScrollView(); s.drawsBackground = false; s.hasVerticalScroller = true; s.autohidesScrollers = true; s.scrollerStyle = .overlay
        let t = NoteWindow.shared.text
        t.frame = NSRect(origin: .zero, size: s.contentSize); s.documentView = t
        return s
    }
    func updateNSView(_ v: NSScrollView, context: Context) {}
}

/// An empty stretch you can hold to move the window.
struct WindowDragArea: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with e: NSEvent) { window?.performDrag(with: e) }
        override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    }
    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ v: Handle, context: Context) {}
}

