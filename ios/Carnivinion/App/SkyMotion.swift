import SwiftUI
import UIKit

/// The clouds, the windmill's sails and the header birds, moved by Core Animation: the system's render server moves
/// them, so the app's main thread does nothing while the fairground drifts. Drawn with SwiftUI on a 15-per-second
/// clock they redrew the whole scene with them, about 15 % of an iPhone 13's main thread at rest (#79).
struct SkyMotion: UIViewRepresentable {
    enum Part { case clouds, sails, birds }
    let part: Part
    /// False in reduced motion and Low Power Mode: everything stands where the web's still scene has it.
    var moving: Bool

    func makeUIView(context: Context) -> SkyMotionView {
        let view = SkyMotionView(part: part)
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: SkyMotionView, context: Context) { view.moving = moving }
}

final class SkyMotionView: UIView {
    private let part: SkyMotion.Part
    private var built: CGSize = .zero
    var moving = true {
        didSet { if moving != oldValue { built = .zero; setNeedsLayout() } }
    }

    init(part: SkyMotion.Part) {
        self.part = part
        super.init(frame: .zero)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a storyboard") }

    /// The time the still scene shows, as in the web's reduced motion.
    private static let stillTime = 40.0

    /// How far through its loop a part is at `time` (the clock, or the still time), 0 up to 1 (web: CSS time and delay).
    static func phase(duration: Double, delay: Double, at time: Double = Date().timeIntervalSinceReferenceDate) -> Double {
        let phase = (time - delay).truncatingRemainder(dividingBy: duration) / duration
        return phase < 0 ? phase + 1 : phase
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != built, bounds.width > 0 else { return }   // built again only when the size changes
        built = bounds.size
        layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        switch part {
        case .clouds: buildClouds()
        case .sails: buildSails()
        case .birds: buildBirds()
        }
    }

    /// Moves `layer` along x from `from` to `to` once every `duration` seconds, starting `delay` seconds early
    /// (negative, like the web's CSS delays); still, it stands where it is at `stillTime`.
    private func drift(_ layer: CALayer, from: CGFloat, to: CGFloat, duration: Double, delay: Double) {
        layer.position.x = from + (to - from) * Self.phase(duration: duration, delay: delay, at: Self.stillTime)
        guard moving else { return }
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = from
        move.toValue = to
        move.duration = duration
        move.timeOffset = Self.phase(duration: duration, delay: delay) * duration   // where the clock has it: no jump on a rebuild
        loop(move, on: layer, key: "drift")
    }

    private func loop(_ animation: CAAnimation, on layer: CALayer, key: String) {
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false   // kept when the app comes back from the background
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 20)
        layer.add(animation, forKey: key)
    }

    // MARK: the parts, in the web's 1440 × 1000 scene (clouds, sails) or the header's sky strip (birds)

    /// Web clouds: y, size, seconds per crossing, start offset; they drift from x −260 to 1700.
    private func buildClouds() {
        let clouds: [[Double]] = [[200, 1, 70, -10], [330, 1.3, 95, -50], [470, 0.9, 80, -30], [260, 0.7, 120, -95], [560, 1.1, 105, -70]]
        let scale = bounds.width / 1440
        for cloud in clouds {
            let (y, big, duration, delay) = (cloud[0], cloud[1], cloud[2], cloud[3])
            let k = big * scale
            let size = CGSize(width: 130 * k, height: 44 * k), centre = CGPoint(x: 63 * k, y: 27 * k)
            let image = UIGraphicsImageRenderer(size: size).image { context in
                UIColor.white.withAlphaComponent(0.55).setFill()
                for part in [[120.0, 32, 0, 0], [68, 32, 30, -10], [52, 24, -28, -6]] {   // width, height, x, y
                    let (w, h, x, y) = (part[0], part[1], part[2], part[3])
                    context.cgContext.fillEllipse(in: CGRect(x: centre.x + (x - w / 2) * k, y: centre.y + (y - h / 2) * k,
                                                             width: w * k, height: h * k))
                }
            }
            let piece = CALayer()
            piece.contents = image.cgImage
            piece.contentsScale = image.scale
            piece.bounds = CGRect(origin: .zero, size: size)
            piece.anchorPoint = CGPoint(x: centre.x / size.width, y: centre.y / size.height)
            piece.position.y = y * scale
            layer.addSublayer(piece)
            drift(piece, from: -260 * scale, to: 1700 * scale, duration: duration, delay: delay)
        }
    }

    /// The windmill's sails, one turn in 16 seconds.
    private func buildSails() {
        let scale = bounds.width / 1440, side = 80 * scale
        guard let art = UIImage(named: "sails") else { return }
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            art.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        let sails = CALayer()
        sails.contents = image.cgImage
        sails.contentsScale = image.scale
        sails.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        sails.position = CGPoint(x: 577 * scale, y: 758 * scale)
        sails.setAffineTransform(CGAffineTransform(rotationAngle: Self.stillTime.truncatingRemainder(dividingBy: 16) / 16 * 2 * .pi))
        layer.addSublayer(sails)
        guard moving else { return }
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0
        turn.toValue = 2 * Double.pi
        turn.duration = 16
        turn.timeOffset = Self.phase(duration: 16, delay: 0) * 16
        loop(turn, on: sails, key: "turn")
    }

    /// Web birds: three flying across with flapping wings in the header's sky strip.
    private func buildBirds() {
        func wings(_ flap: CGFloat) -> CGPath {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: 6))
            path.addQuadCurve(to: CGPoint(x: 12, y: 6), controlPoint: CGPoint(x: 6, y: 6 - 6 * flap))
            path.addQuadCurve(to: CGPoint(x: 24, y: 6), controlPoint: CGPoint(x: 18, y: 6 - 6 * flap))
            return path.cgPath
        }
        for (y, duration, delay) in [(4.0, 34.0, -4.0), (12.0, 44.0, -26.0), (8.0, 52.0, -40.0)] {
            let bird = CAShapeLayer()
            bird.path = wings(1)
            bird.strokeColor = UIColor(Theme.woodDark).cgColor
            bird.fillColor = nil
            bird.lineWidth = 2
            bird.lineCap = .round
            bird.bounds = CGRect(x: 0, y: 0, width: 24, height: 12)
            bird.anchorPoint = CGPoint(x: 0, y: 0.5)
            bird.position.y = y
            layer.addSublayer(bird)
            drift(bird, from: -40, to: bounds.width + 40, duration: duration, delay: delay)
            guard moving else { continue }
            let flap = CAKeyframeAnimation(keyPath: "path")   // up and down in 0.7 s, like the web's flap
            flap.values = [wings(1), wings(-0.6), wings(1)]
            flap.duration = 0.7
            loop(flap, on: bird, key: "flap")
        }
    }
}
