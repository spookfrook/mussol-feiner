import AppKit

/// A separate 18-point silhouette. Cutouts keep the near eye, beak and clock readable in a menu.
enum OwlMark {
    static let menu: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            draw(ink: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Mussol Feiner"
        return image
    }()

    static func draw(ink: NSColor) {
        let owl = NSBezierPath()
        owl.move(to: NSPoint(x: 3.7, y: 0.5))
        owl.curve(to: NSPoint(x: 7.0, y: 2.1), controlPoint1: NSPoint(x: 4.8, y: 0.7), controlPoint2: NSPoint(x: 6.3, y: 1.5))
        owl.curve(to: NSPoint(x: 12.6, y: 2.4), controlPoint1: NSPoint(x: 9.1, y: 1.5), controlPoint2: NSPoint(x: 11.1, y: 1.8))
        owl.line(to: NSPoint(x: 16.5, y: 0.9))
        owl.curve(to: NSPoint(x: 15.2, y: 5.1), controlPoint1: NSPoint(x: 16.8, y: 2.3), controlPoint2: NSPoint(x: 16.0, y: 3.9))
        owl.curve(to: NSPoint(x: 13.3, y: 10.0), controlPoint1: NSPoint(x: 15.5, y: 7.2), controlPoint2: NSPoint(x: 14.4, y: 9.1))
        owl.curve(to: NSPoint(x: 9.1, y: 12.5), controlPoint1: NSPoint(x: 11.5, y: 10.1), controlPoint2: NSPoint(x: 10.0, y: 11.1))
        owl.line(to: NSPoint(x: 8.3, y: 17.1))
        owl.curve(to: NSPoint(x: 1.4, y: 13.4), controlPoint1: NSPoint(x: 5.6, y: 17.5), controlPoint2: NSPoint(x: 3.0, y: 16.2))
        owl.curve(to: NSPoint(x: 3.5, y: 7.8), controlPoint1: NSPoint(x: 1.3, y: 11.5), controlPoint2: NSPoint(x: 2.1, y: 9.2))
        owl.curve(to: NSPoint(x: 4.6, y: 4.4), controlPoint1: NSPoint(x: 3.5, y: 6.5), controlPoint2: NSPoint(x: 3.9, y: 5.1))
        owl.curve(to: NSPoint(x: 3.7, y: 0.5), controlPoint1: NSPoint(x: 3.9, y: 3.2), controlPoint2: NSPoint(x: 3.4, y: 1.5))
        owl.close()
        // The asymmetric eye sockets and pointed brow are drawn specifically for this scale.
        let eye = NSBezierPath()
        eye.move(to: NSPoint(x: 5.7, y: 4.2))
        eye.line(to: NSPoint(x: 10.8, y: 6.5))
        eye.curve(to: NSPoint(x: 5.7, y: 4.2), controlPoint1: NSPoint(x: 8.7, y: 10.4), controlPoint2: NSPoint(x: 4.0, y: 8.6))
        eye.close()
        owl.append(eye)
        let farEye = NSBezierPath()
        farEye.move(to: NSPoint(x: 12.7, y: 6.4))
        farEye.line(to: NSPoint(x: 14.6, y: 4.8))
        farEye.curve(to: NSPoint(x: 12.7, y: 6.4), controlPoint1: NSPoint(x: 14.8, y: 7.0), controlPoint2: NSPoint(x: 13.4, y: 8.1))
        farEye.close()
        owl.append(farEye)
        owl.windingRule = .evenOdd
        ink.setFill(); owl.fill()
        NSBezierPath(ovalIn: NSRect(x: 7.9, y: 5.6, width: 1.6, height: 1.6)).fill()

        let clock = NSBezierPath(ovalIn: NSRect(x: 9.8, y: 10.6, width: 7.1, height: 7.1))
        clock.append(NSBezierPath(ovalIn: NSRect(x: 11.0, y: 11.8, width: 4.7, height: 4.7)))
        clock.windingRule = .evenOdd
        clock.fill()
        let hand = NSBezierPath()
        hand.lineWidth = 1.1
        hand.lineCapStyle = .round
        hand.move(to: NSPoint(x: 13.2, y: 12.4))
        hand.line(to: NSPoint(x: 13.2, y: 14.1))
        hand.line(to: NSPoint(x: 14.6, y: 14.9))
        ink.setStroke(); hand.stroke()
    }
}
