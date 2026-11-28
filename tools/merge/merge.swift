// merge: two SwiftUI glass circles close together in a GlassEffectContainer (they melt into one shape on macOS 26), over stripes.
// Prints the CASDFLayer properties of the window's layer tree after 3 s (smoothness, mergeElements, the elements) and writes nothing else.
// Build on a Mac: swiftc -parse-as-library merge.swift -o merge
import SwiftUI
import AppKit
import QuartzCore

struct Stripes: View {
	var body: some View {
		HStack(spacing: 0) { ForEach(0..<16) { i in (i % 2 == 0 ? Color.orange : Color.blue) } }
	}
}
struct Content: View {
	let gap: CGFloat
	var body: some View {
		ZStack {
			Stripes()
			GlassEffectContainer(spacing: 40) {
				HStack(spacing: gap) {
					Circle().frame(width: 100, height: 100).glassEffect()
					Circle().frame(width: 100, height: 100).glassEffect()
				}
			}
		}.frame(width: 400, height: 220)
	}
}
func dump(_ l: CALayer, _ d: Int) {
	let name = String(describing: type(of: l))
	if name.contains("SDF") {
		var s = String(repeating: "  ", count: d) + name + " \(l.frame)"
		for k in ["smoothness", "mergeElements", "gaussianRadius", "effectOffset", "operation", "mode", "cornerRadius"] {
			if l.responds(to: NSSelectorFromString(k)) || name.contains("Element") { if let v = l.value(forKey: k) { s += " \(k)=\(v)" } }
		}
		print(s)
	}
	else if ProcessInfo.processInfo.environment["DUMPALL"] != nil {
		var s = String(repeating: "  ", count: d) + name + " \(l.frame)"
		if let bg = l.backgroundColor { s += " bg=\(bg.components ?? [])" }
		if let c = l.contents { s += " contents=\(type(of: c as AnyObject))" }
		if l.mask != nil { s += " mask" }
		if let f = l.filters, !f.isEmpty { s += " filters=\(f)" }
		if l.opacity != 1 { s += " opacity=\(l.opacity)" }
		print(s)
	}
	for c in l.sublayers ?? [] { dump(c, d + 1) }
}
@main
struct App {
	static func main() {
		let app = NSApplication.shared
		app.setActivationPolicy(.regular)
		let gap = CGFloat(Double(ProcessInfo.processInfo.environment["GAP"] ?? "8") ?? 8)
		let w = NSWindow(contentRect: NSRect(x: 200, y: 300, width: 400, height: 220), styleMask: [.titled], backing: .buffered, defer: false)
		w.contentView = NSHostingView(rootView: Content(gap: gap))
		w.makeKeyAndOrderFront(nil)
		app.activate(ignoringOtherApps: true)
		DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if let l = w.contentView?.layer { dump(l, 0) }; fflush(stdout) }
		app.run()
	}
}
