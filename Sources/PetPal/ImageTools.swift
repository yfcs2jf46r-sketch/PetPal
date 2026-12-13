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

    /// 按归一化矩形（左上角为原点，0...1）裁剪 CGImage
    static func crop(_ image: CGImage, normalizedRect: CGRect) -> CGImage {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let clamped = normalizedRect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard clamped.width > 0.02, clamped.height > 0.02 else { return image }
        let pxRect = CGRect(
            x: floor(clamped.minX * w),
            y: floor(clamped.minY * h),
            width: max(4, ceil(clamped.width * w)),
            height: max(4, ceil(clamped.height * h))
        ).intersection(CGRect(x: 0, y: 0, width: w, height: h))
        return image.cropping(to: pxRect) ?? image
    }

    /// 使用 Apple Vision 的「主体抠图」去除背景（保持与输入图片相同尺寸，以便恢复画笔和原图底图 1:1 对齐；支持点选指定主体）
    static func removeBackground(_ image: CGImage, targetPointNormalized: CGPoint? = nil) throws -> CGImage {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        guard let obs = request.results?.first, !obs.allInstances.isEmpty else { throw Failure.noSubject }

        var chosenInstances = obs.allInstances
        if let pt = targetPointNormalized {
            if let hitIndex = instanceIndex(in: obs.instanceMask, atNormalizedTopLeft: pt),
               obs.allInstances.contains(hitIndex) {
                chosenInstances = IndexSet(integer: hitIndex)
            }
        }

        let buffer = try obs.generateMaskedImage(
            ofInstances: chosenInstances,
            from: handler,
            croppedToInstancesExtent: false
        )
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let out = CIContext().createCGImage(ci, from: ci.extent) else { throw Failure.render }
        return out
    }

    /// 根据原图上的点击位置（左上原点 0...1）查找 Vision instanceMask 对应的主体编号
    private static func instanceIndex(in maskBuffer: CVPixelBuffer, atNormalizedTopLeft pt: CGPoint) -> Int? {
        CVPixelBufferLockBaseAddress(maskBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(maskBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(maskBuffer) else { return nil }

        let mw = CVPixelBufferGetWidth(maskBuffer)
        let mh = CVPixelBufferGetHeight(maskBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(maskBuffer)
        let cx = min(max(0, Int(pt.x * CGFloat(mw))), mw - 1)
        let cy = min(max(0, Int(pt.y * CGFloat(mh))), mh - 1)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        let direct = Int(ptr[cy * bytesPerRow + cx])
        if direct > 0 { return direct }

        // 若点在主体边缘几像素内，在周围小半径内搜最近的主体实例
        let maxR = max(4, min(mw, mh) / 25)
        for r in 1...maxR {
            for dy in -r...r {
                for dx in -r...r where abs(dx) == r || abs(dy) == r {
                    let nx = cx + dx, ny = cy + dy
                    guard nx >= 0, nx < mw, ny >= 0, ny < mh else { continue }
                    let val = Int(ptr[ny * bytesPerRow + nx])
                    if val > 0 { return val }
                }
            }
        }
        return nil
    }

    /// 裁掉四周全透明的区域（最终保存宠物形象时使用）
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

    /// 图片四角是否已经是透明的（AI 直接输出透明背景或 PNG 贴纸时无需再跑自动抠图）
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

// MARK: - 精细化抠图工作台编辑器（橡皮擦 / 恢复画笔 / 魔棒容差去色 / 套索保留或擦除 / 边缘去白边 / 撤销重做）

enum CutoutTool: String, CaseIterable, Identifiable {
    case erase          // 精细橡皮擦（支持柔边羽化）
    case restore        // 恢复画笔（从原图把抠漏的细节涂回来）
    case magicWand      // 魔棒按颜色抠除背景（支持连续区域 / 全局同色 + 容差调节）
    case lassoKeep      // 自由套索 · 仅保留圈选区域
    case lassoErase     // 自由套索 · 擦除圈选区域
    case pan            // 放大后拖动平移视图

    var id: String { rawValue }
    var title: String { L("cutout.tool.\(rawValue)") }
    var icon: String {
        switch self {
        case .erase: return "eraser.fill"
        case .restore: return "paintbrush.pointed.fill"
        case .magicWand: return "wand.and.rays"
        case .lassoKeep: return "lasso.badge.sparkles"
        case .lassoErase: return "lasso"
        case .pan: return "hand.draw"
        }
    }
}

final class CutoutEditor: ObservableObject {
    @Published private(set) var image: CGImage?
    @Published private(set) var sourceImage: CGImage?
    private var ctx: CGContext?
    private var sourcePixels: [UInt8] = []
    private var sourceW: Int = 0
    private var sourceH: Int = 0
    private var undoStack: [CGImage] = []
    private var redoStack: [CGImage] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// 载入抠图结果及与之 1:1 对齐的原图（供恢复画笔和原图半透明对照使用）
    func load(_ img: CGImage?, source: CGImage? = nil) {
        undoStack = []
        redoStack = []
        guard let img else {
            image = nil
            sourceImage = nil
            ctx = nil
            sourcePixels = []
            return
        }
        let w = img.width, h = img.height
        let alignedSource = source ?? img
        sourceImage = alignedSource
        cacheSourcePixels(alignedSource, targetW: w, targetH: h)
        rebuildContext(with: img)
    }

    private func rebuildContext(with img: CGImage) {
        let w = img.width, h = img.height
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                          bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx = c
        image = c?.makeImage() ?? img
    }

    private func cacheSourcePixels(_ src: CGImage, targetW: Int, targetH: Int) {
        sourceW = targetW
        sourceH = targetH
        var buf = [UInt8](repeating: 0, count: targetW * targetH * 4)
        buf.withUnsafeMutableBytes { raw in
            if let c = CGContext(data: raw.baseAddress, width: targetW, height: targetH,
                                 bitsPerComponent: 8, bytesPerRow: targetW * 4,
                                 space: CGColorSpaceCreateDeviceRGB(),
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                c.draw(src, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
            }
        }
        sourcePixels = buf
    }

    func pushUndoSnapshot() {
        guard let img = image else { return }
        undoStack.append(img)
        if undoStack.count > 35 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    func undo() {
        guard let prev = undoStack.popLast() else { return }
        if let cur = image { redoStack.append(cur) }
        rebuildContext(with: prev)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        if let cur = image { undoStack.append(cur) }
        rebuildContext(with: next)
    }

    // MARK: 1. 橡皮擦 & 恢复画笔（带路径插值与可选羽化柔边，坐标以左上为原点）

    func paintStrokeSegment(from p0: CGPoint, to p1: CGPoint, radius: CGFloat, restore: Bool, softEdge: Bool) {
        guard let ctx, let data = ctx.data else { return }
        let w = ctx.width, h = ctx.height
        let r = max(1.0, radius)
        let dist = hypot(p1.x - p0.x, p1.y - p0.y)
        let step = max(1.0, r * 0.28)
        let steps = max(1, Int(ceil(dist / step)))
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        let hasSrc = sourcePixels.count == w * h * 4

        for s in 0...steps {
            let t = steps == 0 ? 1.0 : CGFloat(s) / CGFloat(steps)
            let cx = p0.x + (p1.x - p0.x) * t
            let cy = p0.y + (p1.y - p0.y) * t
            let minX = max(0, Int(floor(cx - r)))
            let maxX = min(w - 1, Int(ceil(cx + r)))
            let minY = max(0, Int(floor(cy - r)))
            let maxY = min(h - 1, Int(ceil(cy + r)))
            guard minX <= maxX, minY <= maxY else { continue }

            let rSq = r * r
            let innerR = softEdge ? r * 0.45 : r * 0.92

            for y in minY...maxY {
                let dy = CGFloat(y) + 0.5 - cy
                for x in minX...maxX {
                    let dx = CGFloat(x) + 0.5 - cx
                    let dSq = dx * dx + dy * dy
                    guard dSq <= rSq else { continue }
                    let d = sqrt(dSq)
                    let strength: CGFloat
                    if d <= innerR {
                        strength = 1.0
                    } else {
                        strength = max(0, min(1, 1.0 - (d - innerR) / max(0.5, r - innerR)))
                    }

                    let idx = (y * w + x) * 4
                    if !restore {
                        // 擦除：按 strength 降低 alpha（premultiplied RGBA 同步缩放）
                        let keep = 1.0 - strength
                        px[idx]     = UInt8(CGFloat(px[idx]) * keep)
                        px[idx + 1] = UInt8(CGFloat(px[idx + 1]) * keep)
                        px[idx + 2] = UInt8(CGFloat(px[idx + 2]) * keep)
                        px[idx + 3] = UInt8(CGFloat(px[idx + 3]) * keep)
                    } else if hasSrc {
                        // 恢复：从原图 sourcePixels 按 strength 混合回填
                        let curA = CGFloat(px[idx + 3])
                        let srcA = CGFloat(sourcePixels[idx + 3])
                        let targetA = curA + (srcA - curA) * strength
                        if targetA >= curA {
                            px[idx]     = UInt8(min(255, CGFloat(px[idx]) + (CGFloat(sourcePixels[idx]) - CGFloat(px[idx])) * strength))
                            px[idx + 1] = UInt8(min(255, CGFloat(px[idx + 1]) + (CGFloat(sourcePixels[idx + 1]) - CGFloat(px[idx + 1])) * strength))
                            px[idx + 2] = UInt8(min(255, CGFloat(px[idx + 2]) + (CGFloat(sourcePixels[idx + 2]) - CGFloat(px[idx + 2])) * strength))
                            px[idx + 3] = UInt8(min(255, targetA))
                        }
                    }
                }
            }
        }
        image = ctx.makeImage()
    }

    // MARK: 2. 自由套索选取抠图区域（keepInside=true 仅保留选区内部；keepInside=false 擦除选区内部）

    func applyLasso(points: [CGPoint], keepInside: Bool) {
        guard points.count >= 3, let ctx, let data = ctx.data else { return }
        pushUndoSnapshot()
        let w = ctx.width, h = ctx.height

        guard let maskCtx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let maskData = maskCtx.data else { return }

        maskCtx.setFillColor(gray: 0, alpha: 1)
        maskCtx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        maskCtx.setFillColor(gray: 1, alpha: 1)
        maskCtx.beginPath()
        // CGContext 坐标系原点在左下，而传入的像素点以左上为原点
        let first = CGPoint(x: points[0].x, y: CGFloat(h) - points[0].y)
        maskCtx.move(to: first)
        for p in points.dropFirst() {
            maskCtx.addLine(to: CGPoint(x: p.x, y: CGFloat(h) - p.y))
        }
        maskCtx.closePath()
        maskCtx.fillPath()

        let maskPx = maskData.bindMemory(to: UInt8.self, capacity: w * h)
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)

        for i in 0..<(w * h) {
            let m = CGFloat(maskPx[i]) / 255.0   // 1.0 = 选区内, 0.0 = 选区外
            let factor = keepInside ? m : (1.0 - m)
            if factor < 0.999 {
                let idx = i * 4
                px[idx]     = UInt8(CGFloat(px[idx]) * factor)
                px[idx + 1] = UInt8(CGFloat(px[idx + 1]) * factor)
                px[idx + 2] = UInt8(CGFloat(px[idx + 2]) * factor)
                px[idx + 3] = UInt8(CGFloat(px[idx + 3]) * factor)
            }
        }
        image = ctx.makeImage()
    }

    // MARK: 3. 魔棒按颜色抠除背景（支持连续区域泛洪 Flood-Fill 或全局同色抠除，带边缘抗锯齿过渡）

    func magicWandErase(at point: CGPoint, tolerance: Double, contiguous: Bool) {
        guard let ctx, let data = ctx.data else { return }
        let w = ctx.width, h = ctx.height
        let sx = min(max(0, Int(point.x)), w - 1)
        let sy = min(max(0, Int(point.y)), h - 1)
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)

        let seedIdx = (sy * w + sx) * 4
        let seedA = px[seedIdx + 3]
        guard seedA > 5 else { return }   // 已经是透明处无需处理

        pushUndoSnapshot()

        // 还原非预乘 RGB 用于色差计算
        let invSeedA = 255.0 / Double(seedA)
        let sr = Double(px[seedIdx]) * invSeedA
        let sg = Double(px[seedIdx + 1]) * invSeedA
        let sb = Double(px[seedIdx + 2]) * invSeedA

        let maxDist = max(4.0, tolerance * 2.6)
        let softStart = maxDist * 0.78

        func colorDistance(at pixelIndex: Int) -> Double? {
            let i = pixelIndex * 4
            let a = px[i + 3]
            guard a > 0 else { return nil }
            let invA = 255.0 / Double(a)
            let r = Double(px[i]) * invA
            let g = Double(px[i + 1]) * invA
            let b = Double(px[i + 2]) * invA
            let dr = r - sr, dg = g - sg, db = b - sb
            return sqrt(dr * dr + dg * dg + db * db)
        }

        if contiguous {
            var visited = [Bool](repeating: false, count: w * h)
            var queue = [Int]()
            queue.reserveCapacity(4096)
            let start = sy * w + sx
            visited[start] = true
            queue.append(start)
            var head = 0

            while head < queue.count {
                let cur = queue[head]
                head += 1
                guard let dist = colorDistance(at: cur), dist <= maxDist else { continue }

                let idx = cur * 4
                if dist <= softStart {
                    px[idx] = 0; px[idx + 1] = 0; px[idx + 2] = 0; px[idx + 3] = 0
                } else {
                    let keep = CGFloat((dist - softStart) / max(1.0, maxDist - softStart))
                    px[idx]     = UInt8(CGFloat(px[idx]) * keep)
                    px[idx + 1] = UInt8(CGFloat(px[idx + 1]) * keep)
                    px[idx + 2] = UInt8(CGFloat(px[idx + 2]) * keep)
                    px[idx + 3] = UInt8(CGFloat(px[idx + 3]) * keep)
                }

                // 仅从完全匹配或高相似像素继续向四邻域扩散
                if dist <= maxDist * 0.92 {
                    let cx = cur % w, cy = cur / w
                    if cx > 0 && !visited[cur - 1] { visited[cur - 1] = true; queue.append(cur - 1) }
                    if cx + 1 < w && !visited[cur + 1] { visited[cur + 1] = true; queue.append(cur + 1) }
                    if cy > 0 && !visited[cur - w] { visited[cur - w] = true; queue.append(cur - w) }
                    if cy + 1 < h && !visited[cur + w] { visited[cur + w] = true; queue.append(cur + w) }
                }
            }
        } else {
            for p in 0..<(w * h) {
                guard let dist = colorDistance(at: p), dist <= maxDist else { continue }
                let idx = p * 4
                if dist <= softStart {
                    px[idx] = 0; px[idx + 1] = 0; px[idx + 2] = 0; px[idx + 3] = 0
                } else {
                    let keep = CGFloat((dist - softStart) / max(1.0, maxDist - softStart))
                    px[idx]     = UInt8(CGFloat(px[idx]) * keep)
                    px[idx + 1] = UInt8(CGFloat(px[idx + 1]) * keep)
                    px[idx + 2] = UInt8(CGFloat(px[idx + 2]) * keep)
                    px[idx + 3] = UInt8(CGFloat(px[idx + 3]) * keep)
                }
            }
        }

        image = ctx.makeImage()
    }

    // MARK: 4. 一键去白边 / 边缘微缩净化（消除抠图残留的 1~2px 杂色光晕）

    func defringeEdges() {
        guard let ctx, let data = ctx.data else { return }
        let w = ctx.width, h = ctx.height
        guard w >= 4, h >= 4 else { return }
        pushUndoSnapshot()

        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var oldAlpha = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) { oldAlpha[i] = px[i * 4 + 3] }

        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let p = y * w + x
                let curA = oldAlpha[p]
                guard curA > 0 else { continue }
                let minNeighbor = min(
                    min(oldAlpha[p - 1], oldAlpha[p + 1]),
                    min(oldAlpha[p - w], oldAlpha[p + w])
                )
                if minNeighbor < curA {
                    // 边界处向内轻微收缩并柔化 alpha
                    let newA = UInt8((Int(minNeighbor) * 2 + Int(curA)) / 3)
                    let idx = p * 4
                    let scale = CGFloat(newA) / CGFloat(curA)
                    px[idx]     = UInt8(CGFloat(px[idx]) * scale)
                    px[idx + 1] = UInt8(CGFloat(px[idx + 1]) * scale)
                    px[idx + 2] = UInt8(CGFloat(px[idx + 2]) * scale)
                    px[idx + 3] = newA
                }
            }
        }
        image = ctx.makeImage()
    }
}
