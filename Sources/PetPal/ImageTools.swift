import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Vision

enum ImageTools {
    enum Failure: LocalizedError {
        case load, noSubject, render, save
        var errorDescription: String? {
            switch self {
            case .load: return L("err.load")
            case .noSubject: return L("err.noSubject")
            case .render: return L("err.render")
            case .save: return L("err.save")
            }
        }
    }

    /// 读取图片（自动纠正方向，并缩放到最长边 maxPixel）
    static func load(url: URL, maxPixel: Int = 1024) throws -> CGImage {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        if let data = try? Data(contentsOf: url), let img = try? load(data: data, maxPixel: maxPixel) {
            return img
        }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw Failure.load }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { throw Failure.load }
        return img
    }

    /// 从内存 Data（剪贴板 / 拖拽图片）读取 CGImage
    static func load(data: Data, maxPixel: Int = 1024) throws -> CGImage {
        if let src = CGImageSourceCreateWithData(data as CFData, nil) {
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            ]
            if let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                return img
            }
            if let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                return img
            }
        }
        if let nsImg = NSImage(data: data),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
        throw Failure.load
    }

    /// 使用 Apple Vision 的「主体抠图」去除背景
    static func removeBackground(_ image: CGImage) throws -> CGImage {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        guard let obs = request.results?.first, !obs.allInstances.isEmpty else { throw Failure.noSubject }
        let buffer = try obs.generateMaskedImage(ofInstances: obs.allInstances, from: handler,
                                                 croppedToInstancesExtent: true)
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let out = CIContext().createCGImage(ci, from: ci.extent) else { throw Failure.render }
        return out
    }

    /// 裁掉四周全透明的区域
    static func trimTransparent(_ image: CGImage) -> CGImage {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where px[(y * w + x) * 4 + 3] > 8 {
                if x < minX { minX = x }; if x > maxX { maxX = x }
                if y < minY { minY = y }; if y > maxY { maxY = y }
            }
        }
        guard maxX >= minX, maxY >= minY else { return image }
        return image.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)) ?? image
    }

    /// 图片四角是否已经是透明的（AI 直接输出透明背景时无需再抠图）
    static func hasTransparentBackground(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: break
        }
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data else { return false }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        let corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
        return corners.allSatisfy { px[($0.1 * w + $0.0) * 4 + 3] < 10 }
    }

    static func savePNG(_ image: CGImage, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure.save }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw Failure.save }
    }
}

/// 简单的橡皮擦编辑器：在抠图结果上手动擦除多余部分
final class EraserEditor: ObservableObject {
    @Published private(set) var image: CGImage?
    private var ctx: CGContext?
    private var history: [CGImage] = []

    var canUndo: Bool { !history.isEmpty }

    func load(_ img: CGImage?) {
        history = []
        guard let img else { image = nil; ctx = nil; return }
        let c = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8,
                          bytesPerRow: img.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        ctx = c
        image = c?.makeImage() ?? img
    }

    func beginStroke() {
        if let img = image { history.append(img); if history.count > 30 { history.removeFirst() } }
    }

    /// point 为图片像素坐标（左上为原点）
    func erase(at point: CGPoint, radius: CGFloat) {
        guard let ctx, let img = image else { return }
        let p = CGPoint(x: point.x, y: CGFloat(img.height) - point.y)
        ctx.setBlendMode(.clear)
        ctx.fillEllipse(in: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
        image = ctx.makeImage()
    }

    func undo() {
        guard let last = history.popLast() else { return }
        let saved = history
        load(last)
        history = saved
    }
}
