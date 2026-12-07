import AppKit

/// With a Hebrew (right-to-left) keyboard, macOS tags punctuation typed into a field with an explicit
/// right-to-left run (`NSWritingDirection`). In a left-to-right line that pulled the mark out of a
/// number: typing "20:00" drew "2000:" (the saved text was right, only the drawing was wrong).
/// The fields hold one short line, so plain automatic direction is what we want: drop the tag as it is typed.
@MainActor
enum EditorLayoutFix {
    private static var token: NSObjectProtocol?

    static func install() {
        guard token == nil else { return }
        token = NotificationCenter.default.addObserver(forName: NSText.didChangeNotification, object: nil, queue: .main) { note in
            MainActor.assumeIsolated {
                guard let tv = note.object as? NSTextView, tv.isFieldEditor else { return }
                clean(tv)
            }
        }
    }

    static func clean(_ tv: NSTextView) {
        if tv.typingAttributes[.writingDirection] != nil { tv.typingAttributes[.writingDirection] = nil }
        guard let ts = tv.textStorage, ts.length > 0 else { return }
        let all = NSRange(location: 0, length: ts.length)
        var tagged = false
        ts.enumerateAttribute(.writingDirection, in: all) { v, _, stop in if v != nil { tagged = true; stop.pointee = true } }
        guard tagged else { return }
        let selection = tv.selectedRanges
        ts.removeAttribute(.writingDirection, range: all)
        tv.selectedRanges = selection
    }
}
