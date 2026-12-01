// Prints the window number of the biggest normal window of one process.   winid <pid>
// Layer 0 = normal windows, up to 20 = floating ones (measured: 19) (Add word, Fix last dictation); the menu bar item is layer 25 and is skipped.
import CoreGraphics
import Foundation
let pid = Int32(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]]
var best = (id: 0, area: CGFloat(0))
for w in list where (w[kCGWindowOwnerPID as String] as? Int32) == pid && (0...20).contains(w[kCGWindowLayer as String] as? Int ?? -1) {
    let b = w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
    // SwiftUI keeps a hidden 500 × 500 helper window; it is never the picture.
    if b["Width"] == 500 && b["Height"] == 500 { continue }
    let area = (b["Width"] ?? 0) * (b["Height"] ?? 0)
    if area > best.area { best = (w[kCGWindowNumber as String] as! Int, area) }
}
if best.id != 0 { print(best.id) }
