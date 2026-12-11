import AppKit
import BuildBeaconCore
import MacPresentationKit
import SwiftUI

/// Traffic-light state rendered inside BuildBeacon's colored macOS menu bar icon.
/// Mirrors `DockIconState` priority with traffic-light semantics:
/// - Blue: idle (no builds) or active builds running (with active count centered)
/// - Green: all tracked Xcode Cloud builds healthy
/// - Yellow/Amber: failed build(s) (with failed count centered) or stale/expired auth (`!`)
enum MenuBarIconState: Equatable, Sendable {
    case active(count: Int)
    case failed(count: Int)
    case stale
    case succeeded
    case idle

    static func from(summary: DashboardSummary) -> MenuBarIconState {
        if summary.isAllStale {
            return .stale
        }
        if summary.activeCount > 0 {
            return .active(count: summary.activeCount)
        }
        if summary.failedLatestProjects > 0 {
            return .failed(count: summary.failedLatestProjects)
        }
        if summary.totalProjects > 0 {
            return .succeeded
        }
        return .idle
    }
}

/// Renders a crisp Retina (`@2x`, 18×18pt) non-template colored traffic-light `NSImage`
/// for the macOS menu bar, designed to stay legible on both Light and Dark menu bars.
enum MenuBarIconRenderer {
    static func appearance(for summary: DashboardSummary) -> StatusItemAppearance {
        let state = MenuBarIconState.from(summary: summary)
        let image = render(state: state)
        return StatusItemAppearance.image(
            image,
            isTemplate: false,
            title: nil,
            tooltip: "BuildBeacon · \(summary.headline)"
        )
    }

    static func render(state: MenuBarIconState, pointSize: CGFloat = 18, scale: CGFloat = 2) -> NSImage {
        let pixelDim = Int((pointSize * scale).rounded())
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelDim,
            height: pixelDim,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: NSSize(width: pointSize, height: pointSize))
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.scaleBy(x: scale, y: scale)

        let rect = CGRect(x: 0.75, y: 0.75, width: pointSize - 1.5, height: pointSize - 1.5)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerRadius = rect.width * 0.5
        let (backdropColor, ringColor, glyphColor) = palette(for: state)

        // Subtle dark obsidian circular pill guarantees crisp contrast on Light and Dark menu bars.
        ctx.saveGState()
        ctx.setFillColor(backdropColor.cgColor)
        ctx.fillEllipse(in: rect)
        ctx.restoreGState()

        // Outer colored traffic-light ring.
        let ringWidth: CGFloat = 2.0
        let ringRadius = outerRadius - ringWidth * 0.5 - 0.35
        ctx.saveGState()
        ctx.setLineWidth(ringWidth)
        ctx.setStrokeColor(ringColor.withAlphaComponent(state == .active(count: 0) ? 0.3 : 0.95).cgColor)
        if case .active = state {
            ctx.setStrokeColor(ringColor.withAlphaComponent(0.32).cgColor)
            ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            ctx.setLineCap(.round)
            ctx.setStrokeColor(ringColor.cgColor)
            ctx.addArc(center: center, radius: ringRadius, startAngle: .pi * 0.5, endAngle: -.pi * 0.85, clockwise: true)
            ctx.strokePath()

            ctx.setStrokeColor(NSColor(calibratedRed: 0.45, green: 0.92, blue: 1.0, alpha: 1.0).cgColor)
            ctx.addArc(center: center, radius: ringRadius, startAngle: .pi * 0.5, endAngle: .pi * 0.15, clockwise: true)
            ctx.strokePath()
        } else {
            ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()
        }
        ctx.restoreGState()

        drawCenterGlyph(in: ctx, center: center, radius: ringRadius, state: state, color: glyphColor)

        guard let cgImage = ctx.makeImage() else {
            return NSImage(size: NSSize(width: pointSize, height: pointSize))
        }
        let image = NSImage(cgImage: cgImage, size: NSSize(width: pointSize, height: pointSize))
        image.isTemplate = false
        return image
    }

    private static func drawCenterGlyph(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        state: MenuBarIconState,
        color: NSColor
    ) {
        switch state {
        case .active(let count), .failed(let count):
            let label = count > 9 ? "9+" : "\(count)"
            drawCenteredText(label, in: ctx, center: center, fontSize: label.count > 1 ? 8.0 : 9.5, color: color)

        case .succeeded:
            ctx.saveGState()
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(1.8)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.02))
            ctx.addLine(to: CGPoint(x: center.x - radius * 0.10, y: center.y - radius * 0.30))
            ctx.addLine(to: CGPoint(x: center.x + radius * 0.44, y: center.y + radius * 0.30))
            ctx.strokePath()
            ctx.restoreGState()

        case .stale:
            ctx.saveGState()
            ctx.setStrokeColor(color.cgColor)
            ctx.setFillColor(color.cgColor)
            ctx.setLineWidth(1.85)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: center.x, y: center.y + radius * 0.42))
            ctx.addLine(to: CGPoint(x: center.x, y: center.y - radius * 0.06))
            ctx.strokePath()
            let dotR: CGFloat = 1.05
            ctx.fillEllipse(in: CGRect(x: center.x - dotR, y: center.y - radius * 0.38 - dotR, width: dotR * 2, height: dotR * 2))
            ctx.restoreGState()

        case .idle:
            // Calm blue center indicator when zero builds are tracked.
            let dotR: CGFloat = 2.2
            ctx.saveGState()
            ctx.setFillColor(color.withAlphaComponent(0.92).cgColor)
            ctx.fillEllipse(in: CGRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2))
            ctx.restoreGState()
        }
    }

    private static func drawCenteredText(
        _ text: String,
        in ctx: CGContext,
        center: CGPoint,
        fontSize: CGFloat,
        color: NSColor
    ) {
        let baseFont = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let rounded = baseFont.fontDescriptor.withDesign(.rounded) ?? baseFont.fontDescriptor
        let font = NSFont(descriptor: rounded, size: fontSize) ?? baseFont
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        )
        let line = CTLineCreateWithAttributedString(attributed)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: center.x - bounds.midX,
            y: center.y - bounds.midY
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func palette(for state: MenuBarIconState) -> (NSColor, NSColor, NSColor) {
        switch state {
        case .active:
            return (
                NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.19, alpha: 0.96),
                NSColor(calibratedRed: 0.22, green: 0.62, blue: 1.0, alpha: 1.0),
                NSColor.white
            )
        case .idle:
            return (
                NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.19, alpha: 0.94),
                NSColor(calibratedRed: 0.25, green: 0.62, blue: 1.0, alpha: 0.95),
                NSColor(calibratedRed: 0.48, green: 0.80, blue: 1.0, alpha: 1.0)
            )
        case .succeeded:
            return (
                NSColor(calibratedRed: 0.07, green: 0.15, blue: 0.11, alpha: 0.96),
                NSColor(calibratedRed: 0.19, green: 0.82, blue: 0.49, alpha: 1.0),
                NSColor(calibratedRed: 0.30, green: 0.90, blue: 0.58, alpha: 1.0)
            )
        case .failed:
            return (
                NSColor(calibratedRed: 0.18, green: 0.14, blue: 0.07, alpha: 0.96),
                NSColor(calibratedRed: 0.98, green: 0.74, blue: 0.18, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.36, alpha: 1.0)
            )
        case .stale:
            return (
                NSColor(calibratedRed: 0.18, green: 0.14, blue: 0.07, alpha: 0.96),
                NSColor(calibratedRed: 0.96, green: 0.68, blue: 0.20, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.30, alpha: 1.0)
            )
        }
    }
}
