import AppKit
import BuildBeaconCore

/// Selects the left-hand glyph rendered in BuildBeacon's menu bar icon.
enum MenuBarSourceGlyph: Equatable, Sendable {
    case cloud
    case github

    static func from(summary: DashboardSummary) -> MenuBarSourceGlyph {
        summary.prefersGitHubGlyph ? .github : .cloud
    }
}

/// Renders a crisp, Retina-sharp vector GitHub Octocat mark sized to match the menu bar cloud glyph.
enum GitHubGlyphRenderer {
    static let targetSize = CGSize(width: 14.5, height: 14.5)

    static func makeImage(color: NSColor, size: CGSize = targetSize) -> NSImage {
        let image = NSImage(size: size, flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.setFillColor(color.cgColor)
            let path = octocatPath(in: rect)
            ctx.addPath(path)
            ctx.fillPath()
            ctx.restoreGState()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Standard 24x24 GitHub Octocat mark path scaled cleanly into `rect` (top-left origin).
    private static func octocatPath(in rect: CGRect) -> CGPath {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }

        let path = CGMutablePath()
        // Outer circle with classic Octocat bottom silhouette notch & cat ears.
        path.move(to: p(12.0, 0.5))
        path.addCurve(to: p(0.5, 12.2), control1: p(5.65, 0.5), control2: p(0.5, 5.75))
        path.addCurve(to: p(8.36, 23.33), control1: p(0.5, 17.36), control2: p(3.8, 21.74))
        path.addCurve(to: p(9.12, 22.84), control1: p(8.94, 23.44), control2: p(9.12, 23.09))
        path.addLine(to: p(9.12, 21.1))
        path.addCurve(to: p(5.38, 19.83), control1: p(5.92, 21.81), control2: p(5.25, 19.72))
        path.addCurve(to: p(4.1, 18.12), control1: p(4.86, 18.49), control2: p(4.1, 18.12))
        path.addCurve(to: p(4.18, 17.71), control1: p(3.05, 17.4), control2: p(4.18, 17.71))
        path.addCurve(to: p(5.94, 18.92), control1: p(5.34, 17.8), control2: p(5.94, 18.92))
        path.addCurve(to: p(9.2, 19.73), control1: p(6.97, 20.72), control2: p(8.63, 20.2))
        path.addCurve(to: p(9.92, 18.19), control1: p(9.3, 18.98), control2: p(9.6, 18.47))
        path.addCurve(to: p(4.67, 12.42), control1: p(7.37, 17.9), control2: p(4.67, 16.89))
        path.addCurve(to: p(5.86, 9.21), control1: p(4.67, 11.14), control2: p(5.12, 10.08))
        path.addCurve(to: p(5.97, 6.06), control1: p(5.74, 8.91), control2: p(5.34, 7.69))
        path.addCurve(to: p(9.14, 7.29), control1: p(5.97, 6.06), control2: p(6.94, 5.74))
        path.addCurve(to: p(12.0, 6.9), control1: p(10.07, 7.03), control2: p(11.05, 6.9))
        path.addCurve(to: p(14.86, 7.29), control1: p(12.95, 6.9), control2: p(13.93, 7.03))
        path.addCurve(to: p(18.03, 6.06), control1: p(17.06, 5.74), control2: p(18.03, 6.06))
        path.addCurve(to: p(18.14, 9.21), control1: p(18.66, 7.69), control2: p(18.26, 8.91))
        path.addCurve(to: p(19.33, 12.42), control1: p(18.88, 10.08), control2: p(19.33, 11.14))
        path.addCurve(to: p(14.06, 18.18), control1: p(19.33, 16.9), control2: p(16.62, 17.89))
        path.addCurve(to: p(14.92, 20.36), control1: p(14.48, 18.54), control2: p(14.92, 19.25))
        path.addLine(to: p(14.92, 22.84))
        path.addCurve(to: p(15.69, 23.33), control1: p(14.92, 23.1), control2: p(15.1, 23.44))
        path.addCurve(to: p(23.5, 12.2), control1: p(20.22, 21.74), control2: p(23.5, 17.36))
        path.addCurve(to: p(12.0, 0.5), control1: p(23.5, 5.75), control2: p(18.35, 0.5))
        path.closeSubpath()
        return path
    }
}
