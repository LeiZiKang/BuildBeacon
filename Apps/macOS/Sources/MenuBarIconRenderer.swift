import AppKit
import BuildBeaconCore
import MacPresentationKit
import SwiftUI

/// Tunable layout & animation constants for the menu bar cloud + budding count circle.
/// Edit these values and watch the Xcode `#Preview` canvas at the bottom of this file update live.
enum MenuBarIconMetrics {
    static let barHeight: CGFloat = 18
    static let cloudOnlyWidth: CGFloat = 20
    static let expandedWidth: CGFloat = 36
    static let cloudPointSize: CGFloat = 13.0
    static let badgeDiameter: CGFloat = 15.5
    static let badgeRingWidth: CGFloat = 1.85
    static let cloudToBadgeGap: CGFloat = 2.2
    static let budDuration: TimeInterval = 0.42
}

/// Visual state of BuildBeacon's menu bar icon:
/// - No running tasks (`activeCount == 0`): a single colored cloud (`idle` blue / `succeeded` green / `failed` & `stale` yellow).
/// - Active tasks (`activeCount > 0`): blue cloud on the left + count circle budding out on the right.
enum MenuBarIconState: Equatable, Sendable {
    case idle
    case active(count: Int)
    case succeeded
    case failed(count: Int)
    case stale

    var hasRunningTasks: Bool {
        if case .active = self { return true }
        return false
    }

    var activeCount: Int {
        if case .active(let count) = self { return count }
        return 0
    }

    static func from(summary: DashboardSummary) -> MenuBarIconState {
        if summary.isAllStale { return .stale }
        if summary.activeCount > 0 { return .active(count: summary.activeCount) }
        if summary.failedLatestProjects > 0 { return .failed(count: summary.failedLatestProjects) }
        if summary.totalProjects > 0 { return .succeeded }
        return .idle
    }
}

/// Renders BuildBeacon's menu bar icon:
/// - Cloud (`☁️`) on the left, tinted by health (blue idle/running, green all-passed, yellow failed/stale).
/// - Count circle on the right ONLY when tasks are running, organically budding out from the cloud's right lobe (`budProgress: 0...1`).
enum MenuBarIconRenderer {
    static func canvasSize(budProgress: CGFloat) -> NSSize {
        let t = max(0, min(1, budProgress))
        // Open horizontal room slightly ahead of the circle's spring curve so it never clips mid-birth.
        let widthProgress = easeOutCubic(min(1.0, t * 1.35))
        let width = MenuBarIconMetrics.cloudOnlyWidth
            + (MenuBarIconMetrics.expandedWidth - MenuBarIconMetrics.cloudOnlyWidth) * widthProgress
        return NSSize(width: width.rounded(.toNearestOrAwayFromZero), height: MenuBarIconMetrics.barHeight)
    }

    static func appearance(
        state: MenuBarIconState,
        glyph: MenuBarSourceGlyph = .cloud,
        displayCount: Int,
        budProgress: CGFloat,
        ringPhase: Double,
        tooltip: String
    ) -> StatusItemAppearance {
        let image = makeDynamicMenuBarImage(
            state: state,
            glyph: glyph,
            displayCount: displayCount,
            budProgress: budProgress,
            ringPhase: ringPhase
        )
        return StatusItemAppearance.image(image, isTemplate: false, title: nil, tooltip: tooltip)
    }

    static func makeDynamicMenuBarImage(
        state: MenuBarIconState,
        glyph: MenuBarSourceGlyph = .cloud,
        displayCount: Int,
        budProgress: CGFloat,
        ringPhase: Double
    ) -> NSImage {
        let size = canvasSize(budProgress: budProgress)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let isDark = NSAppearance.currentDrawing().bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            drawIcon(
                in: ctx,
                size: size,
                state: state,
                glyph: glyph,
                displayCount: displayCount,
                budProgress: budProgress,
                ringPhase: ringPhase,
                isDarkMenuBar: isDark
            )
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Deterministic `@2x` snapshot renderer used by Xcode Previews.
    static func renderPreviewImage(
        state: MenuBarIconState,
        glyph: MenuBarSourceGlyph = .cloud,
        displayCount: Int? = nil,
        budProgress: CGFloat? = nil,
        ringPhase: Double = 0.0,
        isDarkMenuBar: Bool = true,
        scale: CGFloat = 2
    ) -> NSImage {
        let resolvedBud = budProgress ?? (state.hasRunningTasks ? 1.0 : 0.0)
        let resolvedCount = displayCount ?? max(1, state.activeCount)
        let size = canvasSize(budProgress: resolvedBud)
        let pixelW = Int((size.width * scale).rounded())
        let pixelH = Int((size.height * scale).rounded())
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelW,
            height: pixelH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: size)
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.scaleBy(x: scale, y: scale)
        drawIcon(
            in: ctx,
            size: size,
            state: state,
            glyph: glyph,
            displayCount: resolvedCount,
            budProgress: resolvedBud,
            ringPhase: ringPhase,
            isDarkMenuBar: isDarkMenuBar
        )

        guard let cgImage = ctx.makeImage() else { return NSImage(size: size) }
        let image = NSImage(cgImage: cgImage, size: size)
        image.isTemplate = false
        return image
    }

    // MARK: - CoreGraphics Drawing

    private static func drawIcon(
        in ctx: CGContext,
        size: NSSize,
        state: MenuBarIconState,
        glyph: MenuBarSourceGlyph,
        displayCount: Int,
        budProgress: CGFloat,
        ringPhase: Double,
        isDarkMenuBar: Bool
    ) {
        let t = max(0, min(1, budProgress))
        let cloudColor = cloudTint(for: state, isDarkMenuBar: isDarkMenuBar)
        let cloudLayout: (image: NSImage, size: CGSize)
        switch glyph {
        case .cloud:
            cloudLayout = measureCloudSymbol(color: cloudColor)
        case .github:
            let img = GitHubGlyphRenderer.makeImage(color: cloudColor)
            cloudLayout = (img, GitHubGlyphRenderer.targetSize)
        }

        // Cloud sits centered when alone, and glides smoothly to the left edge as the circle buds out.
        let soloX = (MenuBarIconMetrics.cloudOnlyWidth - cloudLayout.size.width) * 0.5
        let dockedLeftX: CGFloat = 0.8
        let cloudX = soloX + (dockedLeftX - soloX) * easeOutCubic(t)
        let cloudRect = CGRect(
            x: cloudX,
            y: (size.height - cloudLayout.size.height) * 0.5,
            width: cloudLayout.size.width,
            height: cloudLayout.size.height
        )

        // Organic liquid neck while the circle is detaching from the cloud's right lobe (t in 0.08...0.68).
        if t > 0.02 {
            let scale = max(0.18, easeOutBack(t))
            let currentDiameter = MenuBarIconMetrics.badgeDiameter * scale
            let finalBadgeX = cloudRect.maxX + MenuBarIconMetrics.cloudToBadgeGap
            let startCenterX = cloudRect.maxX - 3.0
            let finalCenterX = min(
                size.width - currentDiameter * 0.5 - 0.6,
                finalBadgeX + MenuBarIconMetrics.badgeDiameter * 0.5
            )
            let currentCenterX = min(
                size.width - currentDiameter * 0.5 - 0.6,
                startCenterX + (finalCenterX - startCenterX) * easeOutCubic(t)
            )
            let centerY = size.height * 0.5

            if t > 0.08 && t < 0.70 {
                let bridgeAlpha = sin(((t - 0.08) / 0.62) * .pi) * 0.78
                drawBudBridge(
                    in: ctx,
                    fromX: cloudRect.maxX - 3.0,
                    toX: currentCenterX,
                    centerY: centerY,
                    pinch: 1.0 - ((t - 0.08) / 0.62),
                    color: cloudColor.withAlphaComponent(bridgeAlpha)
                )
            }

            // Draw the cloud first, then the emerging badge so the circle clearly buds from the cloud.
            drawCloud(cloudLayout.image, in: ctx, rect: cloudRect)

            let alpha = min(1.0, t / 0.32)
            drawActiveCountBadge(
                in: ctx,
                center: CGPoint(x: currentCenterX, y: centerY),
                diameter: currentDiameter,
                alpha: alpha,
                count: max(1, displayCount),
                ringPhase: ringPhase
            )
        } else {
            drawCloud(cloudLayout.image, in: ctx, rect: cloudRect)
        }
    }

    private static func drawBudBridge(
        in ctx: CGContext,
        fromX: CGFloat,
        toX: CGFloat,
        centerY: CGFloat,
        pinch: CGFloat,
        color: NSColor
    ) {
        let halfH = max(1.2, 4.2 * pinch)
        let midX = (fromX + toX) * 0.5
        let waist = max(0.6, halfH * 0.55)
        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: fromX, y: centerY + halfH))
        ctx.addQuadCurve(to: CGPoint(x: toX, y: centerY + halfH * 0.85), control: CGPoint(x: midX, y: centerY + waist))
        ctx.addLine(to: CGPoint(x: toX, y: centerY - halfH * 0.85))
        ctx.addQuadCurve(to: CGPoint(x: fromX, y: centerY - halfH), control: CGPoint(x: midX, y: centerY - waist))
        ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawActiveCountBadge(
        in ctx: CGContext,
        center: CGPoint,
        diameter: CGFloat,
        alpha: CGFloat,
        count: Int,
        ringPhase: Double
    ) {
        let rect = CGRect(x: center.x - diameter * 0.5, y: center.y - diameter * 0.5, width: diameter, height: diameter)
        let ringWidth = MenuBarIconMetrics.badgeRingWidth * (diameter / MenuBarIconMetrics.badgeDiameter)
        let radius = max(1.0, diameter * 0.5 - ringWidth * 0.5 - 0.25)

        ctx.saveGState()
        ctx.setAlpha(alpha)

        // Obsidian disc ensures razor-sharp digit readability on both Light & Dark menu bars.
        ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.19, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: rect)

        // Base blue track + animated cyan-tipped running arc matching the live Dock icon.
        let blue = NSColor(calibratedRed: 0.22, green: 0.62, blue: 1.0, alpha: 1.0)
        let cyan = NSColor(calibratedRed: 0.45, green: 0.92, blue: 1.0, alpha: 1.0)
        ctx.setLineWidth(ringWidth)
        ctx.setStrokeColor(blue.withAlphaComponent(0.30).cgColor)
        ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()

        let startAngle = CGFloat(.pi * 0.5 - ringPhase * .pi * 2.0)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(blue.cgColor)
        ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: startAngle - .pi * 1.35, clockwise: true)
        ctx.strokePath()

        ctx.setStrokeColor(cyan.cgColor)
        ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: startAngle - .pi * 0.34, clockwise: true)
        ctx.strokePath()

        if diameter >= 8.0 {
            let label = count > 9 ? "9+" : "\(count)"
            let fontSize = (label.count > 1 ? 7.4 : 9.0) * (diameter / MenuBarIconMetrics.badgeDiameter)
            drawCenteredText(label, in: ctx, center: center, fontSize: fontSize, color: .white)
        }
        ctx.restoreGState()
    }

    private static func measureCloudSymbol(color: NSColor) -> (image: NSImage, size: NSSize) {
        let config = NSImage.SymbolConfiguration(pointSize: MenuBarIconMetrics.cloudPointSize, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        let symbol = NSImage(systemSymbolName: "cloud.fill", accessibilityDescription: "BuildBeacon")?
            .withSymbolConfiguration(config)
            ?? NSImage(size: NSSize(width: 16, height: 12))
        return (symbol, symbol.size)
    }

    private static func drawCloud(_ symbol: NSImage, in ctx: CGContext, rect: CGRect) {
        var proposed = rect
        if let cgSymbol = symbol.cgImage(forProposedRect: &proposed, context: nil, hints: nil) {
            ctx.saveGState()
            ctx.draw(cgSymbol, in: rect)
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
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let line = CTLineCreateWithAttributedString(attributed)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        ctx.textPosition = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func cloudTint(for state: MenuBarIconState, isDarkMenuBar: Bool) -> NSColor {
        switch state {
        case .idle, .active:
            return isDarkMenuBar
                ? NSColor(calibratedRed: 0.28, green: 0.68, blue: 1.0, alpha: 1.0)
                : NSColor(calibratedRed: 0.11, green: 0.49, blue: 0.94, alpha: 1.0)
        case .succeeded:
            return isDarkMenuBar
                ? NSColor(calibratedRed: 0.22, green: 0.84, blue: 0.52, alpha: 1.0)
                : NSColor(calibratedRed: 0.10, green: 0.65, blue: 0.36, alpha: 1.0)
        case .failed, .stale:
            return isDarkMenuBar
                ? NSColor(calibratedRed: 0.99, green: 0.76, blue: 0.22, alpha: 1.0)
                : NSColor(calibratedRed: 0.82, green: 0.56, blue: 0.04, alpha: 1.0)
        }
    }

    // MARK: - Easing Curves

    private static func easeOutCubic(_ t: CGFloat) -> CGFloat {
        let u = 1.0 - t
        return 1.0 - u * u * u
    }

    /// Gentle spring overshoot so the circle feels organically born from the cloud.
    private static func easeOutBack(_ t: CGFloat) -> CGFloat {
        let c1: CGFloat = 1.45
        let c3 = c1 + 1.0
        let u = t - 1.0
        return 1.0 + c3 * u * u * u + c1 * u * u
    }
}

// MARK: - Inline Xcode Previews (edit MenuBarIconMetrics above to fine-tune live!)

#Preview("Menu Bar Icon · Interactive Birth") {
    MenuBarIconInteractivePreview()
}

#Preview("Menu Bar Icon · Static States & Birth Frames") {
    MenuBarIconStatesPreview()
}
