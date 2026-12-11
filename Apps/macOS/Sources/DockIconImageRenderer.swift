import AppKit

/// Pure CoreGraphics renderer producing a crisp 256×256 macOS squircle Dock icon.
enum DockIconImageRenderer {
    static func render(state: DockIconState, phase: Double, dimension: CGFloat = 256) -> NSImage {
        let size = NSSize(width: dimension, height: dimension)
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        guard let ctx = NSGraphicsContext.current?.cgContext else { return image }
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        // Match standard macOS Big Sur+ Dock icon canvas inset (~9.8%).
        let inset = dimension * 0.098
        let tileRect = CGRect(x: inset, y: inset, width: dimension - inset * 2, height: dimension - inset * 2)
        let cornerRadius = tileRect.width * 0.225
        let tilePath = CGPath(roundedRect: tileRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

        // Soft drop shadow beneath the squircle tile.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: NSColor.black.withAlphaComponent(0.38).cgColor)
        ctx.addPath(tilePath)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        // Clip to squircle for gradient background and radial glow.
        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()

        let (topColor, bottomColor, accentColor) = palette(for: state)
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [bottomColor.cgColor, topColor.cgColor] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: tileRect.midX, y: tileRect.minY),
                end: CGPoint(x: tileRect.midX, y: tileRect.maxY),
                options: []
            )
        }

        if let glow = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [accentColor.withAlphaComponent(0.28).cgColor, NSColor.clear.cgColor] as CFArray,
            locations: [0, 1]
        ) {
            let center = CGPoint(x: tileRect.midX, y: tileRect.midY)
            ctx.drawRadialGradient(glow, startCenter: center, startRadius: 4, endCenter: center, endRadius: tileRect.width * 0.56, options: [])
        }
        ctx.restoreGState()

        // Subtle inner glass rim.
        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
        ctx.setLineWidth(2.5)
        ctx.strokePath()
        ctx.restoreGState()

        drawRingAndGlyph(in: ctx, tileRect: tileRect, state: state, accentColor: accentColor, phase: phase)
        return image
    }

    private static func drawRingAndGlyph(
        in ctx: CGContext,
        tileRect: CGRect,
        state: DockIconState,
        accentColor: NSColor,
        phase: Double
    ) {
        let center = CGPoint(x: tileRect.midX, y: tileRect.midY)
        let radius = tileRect.width * 0.34
        let ringWidth = tileRect.width * 0.088

        ctx.saveGState()
        ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        let trackAlpha: CGFloat = (state == .idle) ? 0.16 : 0.24
        let trackColor = (state == .idle) ? NSColor.white.withAlphaComponent(trackAlpha) : accentColor.withAlphaComponent(trackAlpha)
        ctx.setStrokeColor(trackColor.cgColor)
        ctx.setLineWidth(ringWidth)
        ctx.strokePath()
        ctx.restoreGState()

        switch state {
        case .active(let count):
            let startAngle = CGFloat(.pi / 2.0 - phase * .pi * 2.0)
            let endAngle = startAngle - .pi * 1.32

            ctx.saveGState()
            ctx.setLineCap(.round)
            ctx.setLineWidth(ringWidth)
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
            ctx.strokePath()

            ctx.setStrokeColor(NSColor(calibratedRed: 0.45, green: 0.90, blue: 1.0, alpha: 1.0).cgColor)
            ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: startAngle - .pi * 0.30, clockwise: true)
            ctx.strokePath()
            ctx.restoreGState()

            let label = count > 99 ? "99+" : "\(count)"
            let fontSize = tileRect.width * (label.count >= 3 ? 0.28 : (label.count == 2 ? 0.36 : 0.45))
            let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
            let roundedDescriptor = font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor
            let finalFont = NSFont(descriptor: roundedDescriptor, size: fontSize) ?? font
            let attrString = NSAttributedString(string: label, attributes: [.font: finalFont, .foregroundColor: NSColor.white])
            let textSize = attrString.size()
            attrString.draw(at: CGPoint(x: center.x - textSize.width / 2.0, y: center.y - textSize.height / 2.0 - tileRect.width * 0.01))

        case .succeeded:
            ctx.saveGState()
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(tileRect.width * 0.095)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: center.x - radius * 0.44, y: center.y + radius * 0.02))
            ctx.addLine(to: CGPoint(x: center.x - radius * 0.10, y: center.y - radius * 0.32))
            ctx.addLine(to: CGPoint(x: center.x + radius * 0.48, y: center.y + radius * 0.32))
            ctx.strokePath()
            ctx.restoreGState()

        case .failed:
            let arm = radius * 0.38
            ctx.saveGState()
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(tileRect.width * 0.095)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: center.x - arm, y: center.y - arm))
            ctx.addLine(to: CGPoint(x: center.x + arm, y: center.y + arm))
            ctx.move(to: CGPoint(x: center.x - arm, y: center.y + arm))
            ctx.addLine(to: CGPoint(x: center.x + arm, y: center.y - arm))
            ctx.strokePath()
            ctx.restoreGState()

        case .stale:
            ctx.saveGState()
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setFillColor(accentColor.cgColor)
            ctx.setLineWidth(tileRect.width * 0.095)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: center.x, y: center.y + radius * 0.42))
            ctx.addLine(to: CGPoint(x: center.x, y: center.y - radius * 0.08))
            ctx.strokePath()
            let dotR = tileRect.width * 0.052
            ctx.fillEllipse(in: CGRect(x: center.x - dotR, y: center.y - radius * 0.38 - dotR, width: dotR * 2, height: dotR * 2))
            ctx.restoreGState()

        case .idle:
            let dotRadius = tileRect.width * 0.11
            ctx.saveGState()
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.45).cgColor)
            ctx.fillEllipse(in: CGRect(x: center.x - dotRadius, y: center.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2))
            ctx.restoreGState()
        }
    }

    private static func palette(for state: DockIconState) -> (NSColor, NSColor, NSColor) {
        switch state {
        case .active:
            return (
                NSColor(calibratedRed: 0.11, green: 0.15, blue: 0.24, alpha: 1.0),
                NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.13, alpha: 1.0),
                NSColor(calibratedRed: 0.22, green: 0.60, blue: 1.0, alpha: 1.0)
            )
        case .succeeded:
            return (
                NSColor(calibratedRed: 0.09, green: 0.17, blue: 0.14, alpha: 1.0),
                NSColor(calibratedRed: 0.05, green: 0.10, blue: 0.09, alpha: 1.0),
                NSColor(calibratedRed: 0.19, green: 0.78, blue: 0.49, alpha: 1.0)
            )
        case .failed:
            return (
                NSColor(calibratedRed: 0.20, green: 0.10, blue: 0.12, alpha: 1.0),
                NSColor(calibratedRed: 0.11, green: 0.06, blue: 0.07, alpha: 1.0),
                NSColor(calibratedRed: 0.95, green: 0.30, blue: 0.33, alpha: 1.0)
            )
        case .stale:
            return (
                NSColor(calibratedRed: 0.19, green: 0.15, blue: 0.10, alpha: 1.0),
                NSColor(calibratedRed: 0.10, green: 0.08, blue: 0.06, alpha: 1.0),
                NSColor(calibratedRed: 0.96, green: 0.68, blue: 0.22, alpha: 1.0)
            )
        case .idle:
            return (
                NSColor(calibratedRed: 0.13, green: 0.14, blue: 0.17, alpha: 1.0),
                NSColor(calibratedRed: 0.07, green: 0.08, blue: 0.10, alpha: 1.0),
                NSColor(calibratedRed: 0.65, green: 0.70, blue: 0.80, alpha: 1.0)
            )
        }
    }
}
