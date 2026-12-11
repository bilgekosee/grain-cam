import CoreImage
import UIKit

/// A portrait test image for the Simulator, which has no camera.
/// It has a sky, skin tones, saturated swatches and a grey ramp, which are
/// the things a film look changes most, plus a "TOP" label to catch flips.
enum TestPattern {
    static let image: CIImage = {
        let size = CGSize(width: 1080, height: 1440)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext

            // Sky gradient
            if let sky = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [UIColor(red: 0.35, green: 0.6, blue: 0.95, alpha: 1).cgColor,
                         UIColor(red: 0.98, green: 0.78, blue: 0.55, alpha: 1).cgColor] as CFArray,
                locations: [0, 1]) {
                cg.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: 760), options: [.drawsAfterEndLocation])
            }

            // Swatches: skin tones, red, green, blue, yellow
            let swatches: [UIColor] = [
                UIColor(red: 0.96, green: 0.80, blue: 0.69, alpha: 1),
                UIColor(red: 0.78, green: 0.57, blue: 0.44, alpha: 1),
                UIColor(red: 0.45, green: 0.30, blue: 0.22, alpha: 1),
                UIColor(red: 0.85, green: 0.15, blue: 0.15, alpha: 1),
                UIColor(red: 0.20, green: 0.60, blue: 0.25, alpha: 1),
                UIColor(red: 0.15, green: 0.30, blue: 0.80, alpha: 1),
            ]
            let w = size.width / CGFloat(swatches.count)
            for (i, color) in swatches.enumerated() {
                color.setFill()
                cg.fill(CGRect(x: CGFloat(i) * w, y: 760, width: w, height: 300))
            }

            // Grey ramp, black to white
            let steps = 11
            let sw = size.width / CGFloat(steps)
            for i in 0..<steps {
                UIColor(white: CGFloat(i) / CGFloat(steps - 1), alpha: 1).setFill()
                cg.fill(CGRect(x: CGFloat(i) * sw, y: 1060, width: sw, height: 380))
            }

            let label = "TOP ↑" as NSString
            label.draw(at: CGPoint(x: 60, y: 60), withAttributes: [
                .font: UIFont.systemFont(ofSize: 96, weight: .heavy),
                .foregroundColor: UIColor.white,
            ])
        }
        return CIImage(image: rendered) ?? CIImage(color: .gray).cropped(to: CGRect(origin: .zero, size: size))
    }()
}
