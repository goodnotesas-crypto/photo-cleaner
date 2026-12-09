import UIKit
import CoreGraphics

enum ImageAnalysis {

    static func dHash(_ cg: CGImage) -> String {
        let w = 9
        let h = 8
        var data = [UInt8](repeating: 0, count: w * h)
        data.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let ctx = CGContext(data: base,
                                      width: w,
                                      height: h,
                                      bitsPerComponent: 8,
                                      bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.interpolationQuality = .low
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
        }
        var bits = ""
        bits.reserveCapacity(64)
        for y in 0..<h {
            for x in 0..<(w - 1) {
                bits.append(data[y * w + x] < data[y * w + x + 1] ? "1" : "0")
            }
        }
        return bits
    }

    static func stats(_ cg: CGImage) -> (sharpness: Double, purity: Double) {
        let w = 64
        let h = 64
        var data = [UInt8](repeating: 0, count: w * h)
        data.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let ctx = CGContext(data: base,
                                      width: w,
                                      height: h,
                                      bitsPerComponent: 8,
                                      bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.interpolationQuality = .low
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
        }

        var mean = 0.0
        for v in data { mean += Double(v) }
        mean /= Double(data.count)

        var variance = 0.0
        for v in data {
            let d = Double(v) - mean
            variance += d * d
        }
        variance /= Double(data.count)

        var grad = 0.0
        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let i = y * w + x
                let gx = Double(data[i + 1]) - Double(data[i - 1])
                let gy = Double(data[i + w]) - Double(data[i - w])
                grad += abs(gx) + abs(gy)
            }
        }
        grad /= Double((w - 2) * (h - 2))

        let sharpness = min(grad / 40.0, 1.0)
        let purity = variance < 8 ? 1.0 : 0.0
        return (sharpness, purity)
    }

    static func hamming(_ a: String, _ b: String) -> Int {
        guard a.count == b.count, !a.isEmpty else { return 64 }
        var diff = 0
        for (ca, cb) in zip(a, b) where ca != cb { diff += 1 }
        return diff
    }
}
