import AppKit
import SwiftUI

@main
@MainActor
struct RenderPreview {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let store = CompanionStore(inMemory: true, demo: true)
        let health = HealthService()
        let connection = ConnectivityService()
        let workout = WorkoutManager()
        let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "docs/previews")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        func save<V: View>(_ view: V, width: CGFloat, height: CGFloat, name: String, scale: CGFloat = 2) throws {
            let content = view.frame(width: width, height: height).background(OD.background)
                .environmentObject(store).environmentObject(health).environmentObject(connection).environmentObject(workout)
                .environment(\.locale, Locale(identifier: "zh_Hans_CN")).preferredColorScheme(.dark)
            // ScrollView is AppKit-backed on macOS and is omitted by ImageRenderer.
            // Render our own offscreen hosting window, including its actual scroll content.
            let bounds = NSRect(x: 0, y: 0, width: width, height: height)
            let host = NSHostingView(rootView: content)
            host.frame = bounds
            let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
            window.orderFront(nil)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            func hideDesktopScrollbars(_ view: NSView) {
                if let scroll = view as? NSScrollView {
                    scroll.hasVerticalScroller = false
                    scroll.hasHorizontalScroller = false
                }
                view.subviews.forEach(hideDesktopScrollbars)
            }
            hideDesktopScrollbars(host)
            host.layoutSubtreeIfNeeded()
            guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
            bitmap.size = bounds.size
            host.cacheDisplay(in: bounds, to: bitmap)
            let finalBitmap: NSBitmapImageRep
            if name == "app-icon.png", let source = bitmap.cgImage,
               let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
                context.draw(source, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
                finalBitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
            } else { finalBitmap = bitmap }
            guard let data = finalBitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: output.appendingPathComponent(name))
            window.close()
            print("Rendered \(name)")
        }
        try save(PreviewBoard(), width: 1880, height: 1020, name: "offduty-overview.png", scale: 1.5)
        try save(DevicePhone { PhoneRootView() }, width: 373, height: 806, name: "iphone-today.png")
        try save(DevicePhone { PhoneRootView(initialTab: .collection) }, width: 373, height: 806, name: "iphone-collection.png")
        try save(DevicePhone { PhoneRootView(initialTab: .companion) }, width: 373, height: 806, name: "iphone-companion.png")
        try save(DevicePhone { PhoneRootView(initialTab: .eggs) }, width: 373, height: 806, name: "iphone-eggs.png")
        try save(DevicePhone { PhoneRootView(initialTab: .fusion) }, width: 373, height: 806, name: "iphone-fusion.png")
        try save(DeviceWatch { WatchCompanionPage() }, width: 244, height: 352, name: "watch-companion.png")
        try save(DeviceWatch { WatchCompanionPage(previewMood: .sleepy) }, width: 244, height: 352, name: "watch-sleepy.png")
        try save(DevicePhone { CollectibleDetailView(item: Collectible.catalog[0]) }, width: 373, height: 806, name: "iphone-certificate.png")
        try save(DeviceWatch { WatchWorkoutPreview() }, width: 244, height: 352, name: "watch-workout.png")
        let master = URL(fileURLWithPath: "Shared/Resources/Brand/vitamon-icon-master.png")
        try Data(contentsOf: master).write(to: output.appendingPathComponent("app-icon.png"))
        try save(DeviceWatch { WatchHealthPage() }, width: 244, height: 352, name: "watch-health.png")
        try save(DevicePhone { PetSeriesView() }, width: 373, height: 806, name: "iphone-pets.png")
    }
}
