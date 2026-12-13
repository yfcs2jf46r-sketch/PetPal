import AppKit
import CoreGraphics
import SwiftUI

// MARK: - 打字联动特效主题（7 款 + 关闭）

enum TypingVFXTheme: String, CaseIterable, Identifiable {
    case fire           // 🔥 烈焰燃魂：星星之火 -> 沿轮廓蔓延 -> 围绕图片熊熊燃烧
    case woodenFish     // 🪵 赛博木鱼：精雕檀木鱼 + 金色禅波 + 佛光光轮
    case lightning      // ⚡ 雷电过载：轮廓跃动电火花 -> 环绕霓虹闪电弧
    case hardWork       // 💦 疯狂搬砖：发光迷你笔电 + 极速流线残影 + 飞溅汗珠
    case music          // 🎹 律动音符：镜像霓虹频谱 + 律动流光音符
    case sakura         // 🌸 樱花星尘：3D 翻飞花瓣 + 环绕星尘银河光带
    case alchemy        // 🫧 魔法炼丹：双层旋转符文阵 + 虹彩高光气泡
    case none           // ⏸️ 关闭打字特效

    var id: String { rawValue }
    var title: String { L("vfx.theme.\(rawValue)") }
    var desc: String { L("vfx.desc.\(rawValue)") }

    var badge: String {
        switch self {
        case .fire: return "🔥"
        case .woodenFish: return "🪵"
        case .lightning: return "⚡"
        case .hardWork: return "💦"
        case .music: return "🎹"
        case .sakura: return "🌸"
        case .alchemy: return "🫧"
        case .none: return "⏸️"
        }
    }

    var accentColor: Color {
        switch self {
        case .fire: return .orange
        case .woodenFish: return .yellow
        case .lightning: return .cyan
        case .hardWork: return .blue
        case .music: return .purple
        case .sakura: return .pink
        case .alchemy: return .teal
        case .none: return .secondary
        }
    }
}

// MARK: - 瞬态飘字与礼花数据结构

enum VFXBurstStyle {
    case standard
    case gildedWeibei   // ④ 魏碑书法 (WeibeiSC-Bold) + B 古刹鎏金 (#FFEAB3 -> #E5AC44 -> #B97318)
}

struct VFXBurstItem: Identifiable {
    let id = UUID()
    let text: String
    let color: Color
    var style: VFXBurstStyle = .standard
    let startX: CGFloat
    let startY: CGFloat
    let driftX: CGFloat
    let riseY: CGFloat
    let scale: CGFloat
    let bornAt: TimeInterval
    let lifetime: TimeInterval
}

struct ConfettiPiece: Identifiable {
    let id = UUID()
    let color: Color
    let startX: CGFloat
    let vx: CGFloat
    let vy: CGFloat
    let spin: Double
    let width: CGFloat
    let height: CGFloat
}

// MARK: - 宠物图像真实轮廓采样器（提取透明抠图边缘，让火焰真正“围绕图片”燃烧）

struct ContourRimPoint {
    let x: CGFloat        // 归一化坐标 [-0.5, 0.5]
    let y: CGFloat        // 归一化坐标 [-0.5, 0.5]（上负下正）
    let nx: CGFloat       // 向外法线 X
    let ny: CGFloat       // 向外法线 Y
    let heightFrac: CGFloat // 0.0 = 图像底部，1.0 = 图像顶部
}

struct PetSilhouetteContour {
    let centroid: CGPoint          // 归一化视觉中心
    let polarRadii: [CGFloat]      // 72 个角度方向的精确外轮廓半径
    let rimPoints: [ContourRimPoint]
    let minY: CGFloat
    let maxY: CGFloat

    static let binCount = 72

    func point(atBin idx: Int, facingLeft: Bool, extraRadius: CGFloat = 0) -> CGPoint {
        let n = Self.binCount
        let k = ((idx % n) + n) % n
        let angle = Double(k) * (2.0 * .pi / Double(n))
        let r = polarRadii[k] + extraRadius
        let rawX = centroid.x + CGFloat(cos(angle)) * r
        let rawY = centroid.y + CGFloat(sin(angle)) * r
        return CGPoint(x: facingLeft ? -rawX : rawX, y: rawY)
    }

    func randomRimPoint(maxHeightFrac: CGFloat, facingLeft: Bool) -> ContourRimPoint {
        let candidates = rimPoints.filter { $0.heightFrac <= maxHeightFrac }
        let chosen = (candidates.isEmpty ? rimPoints : candidates).randomElement()
            ?? ContourRimPoint(x: 0, y: 0.3, nx: 0, ny: 1, heightFrac: 0)
        if facingLeft {
            return ContourRimPoint(x: -chosen.x, y: chosen.y, nx: -chosen.nx, ny: chosen.ny, heightFrac: chosen.heightFrac)
        }
        return chosen
    }
}

final class PetContourCache {
    static let shared = PetContourCache()

    private var cachedRevision: Int = -1
    private var cachedEmoji: String = ""
    private var cachedContour: PetSilhouetteContour?

    func currentContour() -> PetSilhouetteContour {
        let pet = PetModel.shared
        if let c = cachedContour, cachedRevision == pet.imageRevision, cachedEmoji == pet.presetEmoji {
            return c
        }
        let built = Self.extractContour(image: pet.image, emoji: pet.presetEmoji)
        cachedRevision = pet.imageRevision
        cachedEmoji = pet.presetEmoji
        cachedContour = built
        return built
    }

    private static func extractContour(image: NSImage?, emoji: String) -> PetSilhouetteContour {
        let grid = 56
        var pixels = [UInt8](repeating: 0, count: grid * grid * 4)
        let cs = CGColorSpaceCreateDeviceRGB()

        if let ctx = CGContext(
            data: &pixels,
            width: grid,
            height: grid,
            bitsPerComponent: 8,
            bytesPerRow: grid * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.clear(CGRect(x: 0, y: 0, width: grid, height: grid))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

            if let img = image, img.size.width > 0, img.size.height > 0 {
                let scale = min(CGFloat(grid) / img.size.width, CGFloat(grid) / img.size.height)
                let dw = img.size.width * scale
                let dh = img.size.height * scale
                let drawRect = NSRect(x: (CGFloat(grid) - dw) / 2, y: (CGFloat(grid) - dh) / 2, width: dw, height: dh)
                img.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            } else {
                let font = NSFont.systemFont(ofSize: CGFloat(grid) * 0.72)
                let attrs: [NSAttributedString.Key: Any] = [.font: font]
                let str = emoji as NSString
                let sz = str.size(withAttributes: attrs)
                let pt = NSPoint(x: (CGFloat(grid) - sz.width) / 2, y: (CGFloat(grid) - sz.height) / 2)
                str.draw(at: pt, withAttributes: attrs)
            }
            NSGraphicsContext.restoreGraphicsState()
        }

        func isSolid(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, x < grid, y >= 0, y < grid else { return false }
            return pixels[(y * grid + x) * 4 + 3] > 36
        }

        var sumX: CGFloat = 0
        var sumY: CGFloat = 0
        var solidCount: CGFloat = 0
        var rawEdges: [(nx: CGFloat, ny: CGFloat, px: CGFloat, py: CGFloat)] = []
        var minPy: CGFloat = 0.4
        var maxPy: CGFloat = -0.4

        for y in 0..<grid {
            for x in 0..<grid {
                guard isSolid(x, y) else { continue }
                let px = (CGFloat(x) + 0.5) / CGFloat(grid) - 0.5
                let py = (CGFloat(y) + 0.5) / CGFloat(grid) - 0.5
                sumX += px
                sumY += py
                solidCount += 1

                let openLeft = !isSolid(x - 1, y)
                let openRight = !isSolid(x + 1, y)
                let openUp = !isSolid(x, y - 1)
                let openDown = !isSolid(x, y + 1)

                if openLeft || openRight || openUp || openDown {
                    var gx: CGFloat = 0
                    var gy: CGFloat = 0
                    for dy in -1...1 {
                        for dx in -1...1 where !(dx == 0 && dy == 0) {
                            if !isSolid(x + dx, y + dy) {
                                gx += CGFloat(dx)
                                gy += CGFloat(dy)
                            }
                        }
                    }
                    let len = max(0.001, hypot(gx, gy))
                    rawEdges.append((nx: gx / len, ny: gy / len, px: px, py: py))
                    minPy = min(minPy, py)
                    maxPy = max(maxPy, py)
                }
            }
        }

        // 若图像异常为空，回退到优雅的圆润轮廓
        guard solidCount >= 16, rawEdges.count >= 12 else {
            return fallbackContour()
        }

        let cx = sumX / solidCount
        let cy = sumY / solidCount
        let spanY = max(0.15, maxPy - minPy)

        var rim: [ContourRimPoint] = []
        rim.reserveCapacity(rawEdges.count)

        let bins = PetSilhouetteContour.binCount
        var maxR = [CGFloat](repeating: 0, count: bins)

        for e in rawEdges {
            let hFrac = min(1.0, max(0.0, (maxPy - e.py) / spanY))
            rim.append(ContourRimPoint(x: e.px, y: e.py, nx: e.nx, ny: e.ny, heightFrac: hFrac))

            let dx = e.px - cx
            let dy = e.py - cy
            let dist = hypot(dx, dy)
            var ang = atan2(Double(dy), Double(dx))
            if ang < 0 { ang += 2.0 * .pi }
            let bin = Int((ang / (2.0 * .pi)) * Double(bins)) % bins
            if dist > maxR[bin] {
                maxR[bin] = dist
            }
        }

        // 填补凹陷空角度槽位并进行圆周平滑，既保留耳朵/尾巴轮廓又消除像素锯齿
        let avgR = max(0.24, maxR.reduce(0, +) / CGFloat(max(1, maxR.filter { $0 > 0.01 }.count)))
        for i in 0..<bins where maxR[i] < 0.03 {
            var found: CGFloat = avgR
            for step in 1...8 {
                let prev = maxR[(i - step + bins) % bins]
                let next = maxR[(i + step) % bins]
                if prev > 0.03 && next > 0.03 { found = (prev + next) * 0.5; break }
                if prev > 0.03 { found = prev; break }
                if next > 0.03 { found = next; break }
            }
            maxR[i] = found
        }

        var smoothed = maxR
        for _ in 0..<2 {
            var next = smoothed
            for i in 0..<bins {
                let a = smoothed[(i - 1 + bins) % bins]
                let b = smoothed[i]
                let c = smoothed[(i + 1) % bins]
                next[i] = a * 0.22 + b * 0.56 + c * 0.22
            }
            smoothed = next
        }

        return PetSilhouetteContour(
            centroid: CGPoint(x: cx, y: cy),
            polarRadii: smoothed,
            rimPoints: rim,
            minY: minPy,
            maxY: maxPy
        )
    }

    private static func fallbackContour() -> PetSilhouetteContour {
        let bins = PetSilhouetteContour.binCount
        let radii = (0..<bins).map { i -> CGFloat in
            let a = Double(i) * (2.0 * .pi / Double(bins))
            return 0.34 + 0.03 * CGFloat(cos(a * 2))
        }
        let rim = (0..<bins).map { i -> ContourRimPoint in
            let a = Double(i) * (2.0 * .pi / Double(bins))
            let r = radii[i]
            let px = CGFloat(cos(a)) * r
            let py = CGFloat(sin(a)) * r
            return ContourRimPoint(x: px, y: py, nx: CGFloat(cos(a)), ny: CGFloat(sin(a)), heightFrac: CGFloat(0.5 - sin(a) * 0.5))
        }
        return PetSilhouetteContour(centroid: .zero, polarRadii: radii, rimPoints: rim, minY: -0.36, maxY: 0.36)
    }
}

// MARK: - 60fps 物理粒子场（归一化坐标：1.0 == petSize，舞台与桌宠实时共享同一物理模拟）

struct FireSparkParticle {
    var x: CGFloat
    var y: CGFloat
    var prevX: CGFloat
    var prevY: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: Double
    var life: Double
    var size: CGFloat
    var seed: Double
    var isFront: Bool
    var warmth: Double // 0..1 决定偏金白还是偏橘红
}

struct FireFlameWisp {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: Double
    var life: Double
    var width: CGFloat
    var height: CGFloat
    var curlAmp: CGFloat
    var curlFreq: Double
    var seed: Double
    var isFront: Bool
}

struct SakuraPetalParticle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: Double
    var life: Double
    var size: CGFloat
    var spin: Double
    var spinSpeed: Double
    var tumble: Double
    var isFront: Bool
    var isStar: Bool
}

struct ArcaneBubbleParticle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: Double
    var life: Double
    var radius: CGFloat
    var hueIndex: Int
    var isFront: Bool
}

final class VFXParticleField {
    var sparks: [FireSparkParticle] = []
    var wisps: [FireFlameWisp] = []
    var petals: [SakuraPetalParticle] = []
    var bubbles: [ArcaneBubbleParticle] = []

    private var lastStepTime: TimeInterval = 0
    private var sparkCarry: Double = 0
    private var wispCarry: Double = 0
    private var petalCarry: Double = 0
    private var bubbleCarry: Double = 0

    func stepIfNeeded(now: TimeInterval, engine: PetVFXEngine, contour: PetSilhouetteContour, facingLeft: Bool) {
        if lastStepTime == 0 {
            lastStepTime = now
            return
        }
        let rawDt = now - lastStepTime
        // 防止背景层和前景层在同一渲染帧重复推进两次物理
        guard rawDt >= 0.006 else { return }
        lastStepTime = now
        let dt = min(0.05, rawDt)

        let p = engine.intensity
        let theme = engine.theme

        // 1. 推进并生成「烈焰燃魂」星星之火 & 围绕轮廓流火舌
        stepFireParticles(dt: dt, now: now, power: theme == .fire ? p : 0, contour: contour, facingLeft: facingLeft)

        // 2. 推进并生成「樱花星尘」3D 翻飞花瓣
        stepSakuraParticles(dt: dt, now: now, power: theme == .sakura ? p : 0, contour: contour, facingLeft: facingLeft)

        // 3. 推进并生成「魔法炼丹」虹彩气泡
        stepAlchemyBubbles(dt: dt, now: now, power: theme == .alchemy ? p : 0, contour: contour, facingLeft: facingLeft)
    }

    /// 每次敲击键盘的瞬间触发：从宠物真实轮廓边缘迸发灵动的星星之火 / 主题微粒子
    func emitKeystrokeImpulse(theme: TypingVFXTheme, power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        switch theme {
        case .fire:
            // 慢打时以精致的「星星之火」为主；打字越快，高度覆盖从底部一直延伸到整圈轮廓，并伴随跃动火舌
            let reachH = CGFloat(min(1.0, 0.35 + power * 0.8))
            let sparkBurst = power < 0.36 ? 4 : (power < 0.72 ? 6 : 9)
            for _ in 0..<sparkBurst {
                spawnFireSpark(power: max(0.16, power), maxHeightFrac: reachH, contour: contour, facingLeft: facingLeft, impulse: true)
            }
            let wispBurst = power < 0.26 ? 1 : (power < 0.68 ? 2 : 4)
            for _ in 0..<wispBurst {
                spawnFireWisp(power: max(0.15, power), maxHeightFrac: reachH, contour: contour, facingLeft: facingLeft)
            }

        case .sakura:
            let count = power > 0.65 ? 3 : 2
            for _ in 0..<count {
                spawnSakuraPetal(power: max(0.2, power), contour: contour, facingLeft: facingLeft)
            }

        case .alchemy:
            let count = power > 0.65 ? 3 : 1
            for _ in 0..<count {
                spawnArcaneBubble(power: max(0.2, power), contour: contour, facingLeft: facingLeft)
            }

        default:
            break
        }
    }

    private func stepFireParticles(dt: Double, now: TimeInterval, power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        // 连续发射率：低手速 -> 星星点点萤火火星；高手速 -> 环绕全图喷涌火星与流火舌
        if power > 0.015 {
            let reachH = CGFloat(min(1.0, 0.28 + power * 0.88))
            let sparkRate = 8.0 + 64.0 * pow(power, 1.35)
            sparkCarry += sparkRate * dt
            while sparkCarry >= 1.0 {
                sparkCarry -= 1.0
                spawnFireSpark(power: power, maxHeightFrac: reachH, contour: contour, facingLeft: facingLeft, impulse: false)
            }

            let wispRate = power < 0.28 ? (2.5 * power * 3.0) : (6.0 + 34.0 * pow(power, 1.4))
            wispCarry += wispRate * dt
            while wispCarry >= 1.0 {
                wispCarry -= 1.0
                spawnFireWisp(power: power, maxHeightFrac: reachH, contour: contour, facingLeft: facingLeft)
            }
        }

        // 更新火星物理：热浮力上升 + 旋涡湍流绕图盘旋
        let cdt = CGFloat(dt)
        var nextSparks: [FireSparkParticle] = []
        nextSparks.reserveCapacity(sparks.count)
        for var s in sparks {
            s.age += dt
            if s.age >= s.life { continue }
            s.prevX = s.x
            s.prevY = s.y

            // 旋度湍流风场 + 向上热浮力加速
            let swirl = CGFloat(sin(Double(s.y) * 9.0 - now * 6.5 + s.seed)) * (0.55 + 0.85 * CGFloat(power))
            let inwardPull = -s.x * 0.35 // 轻微向轮廓上方收拢，形成包裹火柱感
            s.vx += (swirl + inwardPull) * cdt
            s.vy -= (0.65 + 0.95 * CGFloat(power)) * cdt // 向上加速（y 负方向为上）
            s.vx *= (1.0 - 1.2 * cdt)

            s.x += s.vx * cdt
            s.y += s.vy * cdt
            nextSparks.append(s)
        }
        if nextSparks.count > 95 {
            nextSparks.removeFirst(nextSparks.count - 95)
        }
        sparks = nextSparks

        // 更新流火舌物理：沿轮廓边缘向上舔舐、收尖
        var nextWisps: [FireFlameWisp] = []
        nextWisps.reserveCapacity(wisps.count)
        for var w in wisps {
            w.age += dt
            if w.age >= w.life { continue }
            let curl = CGFloat(sin(w.age * w.curlFreq + w.seed)) * w.curlAmp
            // 轻微向中心上方聚拢，使火焰像真实篝火一样贴合包覆图片轮廓
            let hugX = -w.x * 0.55
            w.vx += (curl + hugX) * cdt
            w.vy -= (0.75 + 0.85 * CGFloat(power)) * cdt
            w.x += w.vx * cdt
            w.y += w.vy * cdt
            nextWisps.append(w)
        }
        if nextWisps.count > 44 {
            nextWisps.removeFirst(nextWisps.count - 44)
        }
        wisps = nextWisps
    }

    private func spawnFireSpark(power: Double, maxHeightFrac: CGFloat, contour: PetSilhouetteContour, facingLeft: Bool, impulse: Bool) {
        let pt = contour.randomRimPoint(maxHeightFrac: maxHeightFrac, facingLeft: facingLeft)
        let outDist = CGFloat.random(in: 0.005...0.04)
        let sx = pt.x + pt.nx * outDist
        let sy = pt.y + pt.ny * outDist
        let speedScale = CGFloat(0.28 + 0.75 * power) * (impulse ? 1.22 : 1.0)
        let vx = pt.nx * CGFloat.random(in: 0.08...0.32) * speedScale + CGFloat.random(in: -0.18...0.18)
        let vy = -CGFloat.random(in: 0.28...0.82) * speedScale + min(0, pt.ny * 0.18)

        sparks.append(
            FireSparkParticle(
                x: sx,
                y: sy,
                prevX: sx,
                prevY: sy,
                vx: vx,
                vy: vy,
                age: 0,
                life: Double.random(in: 0.55...1.25),
                size: CGFloat.random(in: 0.013...0.030) * CGFloat(0.85 + 0.45 * power),
                seed: Double.random(in: 0...20),
                isFront: Double.random(in: 0...1) < 0.62,
                warmth: Double.random(in: 0...1)
            )
        )
    }

    private func spawnFireWisp(power: Double, maxHeightFrac: CGFloat, contour: PetSilhouetteContour, facingLeft: Bool) {
        let pt = contour.randomRimPoint(maxHeightFrac: maxHeightFrac, facingLeft: facingLeft)
        let outOffset = CGFloat.random(in: 0.0...0.035)
        let sx = pt.x + pt.nx * outOffset
        let sy = pt.y + pt.ny * outOffset
        // 前景火苗只分布在底部与左右外侧边缘，轻盈通透，绝不遮挡宠物脸部中心
        let onOuterEdge = pt.heightFrac < 0.26 || abs(pt.x) > 0.22
        let front = onOuterEdge && Double.random(in: 0...1) < 0.30

        let p = CGFloat(power)
        wisps.append(
            FireFlameWisp(
                x: sx,
                y: sy,
                vx: pt.nx * CGFloat.random(in: 0.04...0.16) * (0.5 + p),
                vy: -CGFloat.random(in: 0.22...0.56) * (0.55 + 0.85 * p),
                age: 0,
                life: Double.random(in: 0.38...0.78),
                width: CGFloat.random(in: 0.055...0.125) * (0.55 + 0.78 * p) * (front ? 0.72 : 1.0),
                height: CGFloat.random(in: 0.14...0.34) * (0.50 + 0.95 * p) * (front ? 0.72 : 1.0),
                curlAmp: CGFloat.random(in: 0.45...1.15),
                curlFreq: Double.random(in: 7.5...13.5),
                seed: Double.random(in: 0...30),
                isFront: front
            )
        )
    }

    private func stepSakuraParticles(dt: Double, now: TimeInterval, power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        if power > 0.02 {
            petalCarry += (5.0 + 24.0 * power) * dt
            while petalCarry >= 1.0 {
                petalCarry -= 1.0
                spawnSakuraPetal(power: power, contour: contour, facingLeft: facingLeft)
            }
        }
        let cdt = CGFloat(dt)
        var next: [SakuraPetalParticle] = []
        next.reserveCapacity(petals.count)
        for var p in petals {
            p.age += dt
            if p.age >= p.life { continue }
            let breeze = CGFloat(sin(now * 2.8 + p.tumble)) * 0.28
            p.vx += breeze * cdt
            p.x += p.vx * cdt
            p.y += p.vy * cdt
            p.spin += p.spinSpeed * dt
            next.append(p)
        }
        if next.count > 48 { next.removeFirst(next.count - 48) }
        petals = next
    }

    private func spawnSakuraPetal(power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        let pt = contour.randomRimPoint(maxHeightFrac: 1.0, facingLeft: facingLeft)
        let upwardSwirl = power > 0.55
        petals.append(
            SakuraPetalParticle(
                x: pt.x + CGFloat.random(in: -0.14...0.14),
                y: upwardSwirl ? pt.y : (pt.y - 0.18),
                vx: CGFloat.random(in: -0.34...0.34) * CGFloat(0.6 + 0.7 * power),
                vy: upwardSwirl ? CGFloat.random(in: -0.55 ... -0.12) : CGFloat.random(in: 0.12...0.36),
                age: 0,
                life: Double.random(in: 0.9...1.6),
                size: CGFloat.random(in: 0.045...0.085),
                spin: Double.random(in: 0...6.28),
                spinSpeed: Double.random(in: -4.5...4.5),
                tumble: Double.random(in: 0...10),
                isFront: Bool.random(),
                isStar: Double.random(in: 0...1) < (0.22 + 0.25 * power)
            )
        )
    }

    private func stepAlchemyBubbles(dt: Double, now: TimeInterval, power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        if power > 0.02 {
            bubbleCarry += (4.0 + 20.0 * power) * dt
            while bubbleCarry >= 1.0 {
                bubbleCarry -= 1.0
                spawnArcaneBubble(power: power, contour: contour, facingLeft: facingLeft)
            }
        }
        let cdt = CGFloat(dt)
        var next: [ArcaneBubbleParticle] = []
        next.reserveCapacity(bubbles.count)
        for var b in bubbles {
            b.age += dt
            if b.age >= b.life { continue }
            b.x += (b.vx + CGFloat(sin(b.age * 5.0 + Double(b.hueIndex))) * 0.12) * cdt
            b.y += b.vy * cdt
            next.append(b)
        }
        if next.count > 40 { next.removeFirst(next.count - 40) }
        bubbles = next
    }

    private func spawnArcaneBubble(power: Double, contour: PetSilhouetteContour, facingLeft: Bool) {
        let pt = contour.randomRimPoint(maxHeightFrac: 0.55, facingLeft: facingLeft)
        bubbles.append(
            ArcaneBubbleParticle(
                x: pt.x + pt.nx * 0.04,
                y: pt.y + 0.03,
                vx: pt.nx * CGFloat.random(in: 0.03...0.16),
                vy: -CGFloat.random(in: 0.24...0.58) * CGFloat(0.7 + 0.6 * power),
                age: 0,
                life: Double.random(in: 0.85...1.5),
                radius: CGFloat.random(in: 0.026...0.068) * CGFloat(0.8 + 0.35 * power),
                hueIndex: Int.random(in: 0..<5),
                isFront: Double.random(in: 0...1) < 0.45
            )
        )
    }
}

// MARK: - 隐私安全手速感应与桌宠特效引擎（仅统计敲击时刻，绝不读取按键内容）

final class PetVFXEngine: ObservableObject {
    static let shared = PetVFXEngine()

    static let themeKey = "petVFXTheme"
    static let sensitivityKey = "petVFXSensitivity"
    static let woodenFishSoundKey = "petVFXWoodenFishSound"
    static let mushroomIdleKey = "petVFXMushroomIdle"
    static let nightLampKey = "petVFXNightLamp"
    static let confettiKey = "petVFXConfetti"
    static let meritCountKey = "petVFXMeritCount"
    static let meritDayKey = "petVFXMeritDay"
    static let todayKeysCountKey = "petVFXTodayKeys"

    @Published var theme: TypingVFXTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Self.themeKey) }
    }
    @Published var sensitivity: Double {
        didSet { UserDefaults.standard.set(sensitivity, forKey: Self.sensitivityKey) }
    }
    @Published var woodenFishSound: Bool {
        didSet { UserDefaults.standard.set(woodenFishSound, forKey: Self.woodenFishSoundKey) }
    }
    @Published var mushroomIdleEnabled: Bool {
        didSet {
            UserDefaults.standard.set(mushroomIdleEnabled, forKey: Self.mushroomIdleKey)
            if !mushroomIdleEnabled { hasIdleMushroom = false }
        }
    }
    @Published var nightLampEnabled: Bool {
        didSet {
            UserDefaults.standard.set(nightLampEnabled, forKey: Self.nightLampKey)
            if !nightLampEnabled { previewNightLamp = false }
        }
    }
    @Published var confettiEnabled: Bool {
        didSet {
            UserDefaults.standard.set(confettiEnabled, forKey: Self.confettiKey)
            if !confettiEnabled {
                confettiActive = false
                confettiPieces = []
            }
        }
    }

    @Published private(set) var kpm: Int = 0
    @Published private(set) var intensity: Double = 0
    @Published private(set) var tier: Int = 0
    @Published private(set) var combo: Int = 0
    @Published private(set) var lastStrikeAt: TimeInterval = 0
    @Published private(set) var strikeToggle: Bool = false
    @Published private(set) var todayMerit: Int = 0
    @Published private(set) var todayKeystrokes: Int = 0
    @Published private(set) var bursts: [VFXBurstItem] = []
    @Published private(set) var hasIdleMushroom: Bool = false
    @Published private(set) var previewNightLamp: Bool = false
    @Published private(set) var confettiActive: Bool = false
    @Published private(set) var confettiBornAt: TimeInterval = 0
    @Published private(set) var confettiPieces: [ConfettiPiece] = []
    @Published private(set) var hasGlobalInputAccess: Bool = false
    @Published private(set) var afterglowActive: Bool = false

    let field = VFXParticleField()

    private var recentTimestamps: [TimeInterval] = []
    private var lastInputTime: TimeInterval = Date().timeIntervalSinceReferenceDate
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var decayTimer: Timer?
    private var simTimer: Timer?

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            Self.themeKey: TypingVFXTheme.fire.rawValue,
            Self.sensitivityKey: 1.0,
            Self.woodenFishSoundKey: false,
            Self.mushroomIdleKey: true,
            Self.nightLampKey: true,
            Self.confettiKey: true,
        ])
        theme = TypingVFXTheme(rawValue: d.string(forKey: Self.themeKey) ?? "") ?? .fire
        let sens = d.double(forKey: Self.sensitivityKey)
        sensitivity = sens > 0.1 ? sens : 1.0
        woodenFishSound = d.bool(forKey: Self.woodenFishSoundKey)
        mushroomIdleEnabled = d.bool(forKey: Self.mushroomIdleKey)
        nightLampEnabled = d.bool(forKey: Self.nightLampKey)
        confettiEnabled = d.bool(forKey: Self.confettiKey)

        let today = Day.today
        if d.string(forKey: Self.meritDayKey) == today {
            todayMerit = d.integer(forKey: Self.meritCountKey)
            todayKeystrokes = d.integer(forKey: Self.todayKeysCountKey)
        } else {
            d.set(today, forKey: Self.meritDayKey)
            todayMerit = 0
            todayKeystrokes = 0
        }
    }

    func start() {
        refreshPermissionStatus()
        installMonitors()

        let t = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in
            self?.tickDecay()
        }
        RunLoop.main.add(t, forMode: .common)
        decayTimer = t

        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshPermissionStatus()
            self?.installMonitors()
        }
    }

    func refreshPermissionStatus() {
        hasGlobalInputAccess = CGPreflightListenEventAccess()
    }

    func requestGlobalInputPermission() {
        let granted = CGRequestListenEventAccess()
        hasGlobalInputAccess = granted || CGPreflightListenEventAccess()
        installMonitors()
        if !hasGlobalInputAccess {
            openInputMonitoringSettings()
        }
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    private func installMonitors() {
        if localMonitor == nil {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                if !event.isARepeat {
                    self?.recordKeystroke()
                }
                return event
            }
        }
        if let gm = globalMonitor {
            NSEvent.removeMonitor(gm)
            globalMonitor = nil
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard !event.isARepeat else { return }
            DispatchQueue.main.async {
                self?.hasGlobalInputAccess = true
                self?.recordKeystroke()
            }
        }
    }

    /// 记录一次敲击（绝不访问键值内容，仅记录时间点）
    func recordKeystroke() {
        let now = Date().timeIntervalSinceReferenceDate

        if hasIdleMushroom {
            hasIdleMushroom = false
            spawnBurst(text: "🍄💨", color: .orange, startX: 0, startY: -55, driftX: 48, riseY: -70, scale: 1.25, lifetime: 1.0)
        }

        if now - lastInputTime > 2.4 {
            combo = 1
        } else {
            combo += 1
        }
        lastInputTime = now
        lastStrikeAt = now
        afterglowActive = true
        strikeToggle.toggle()

        checkDayRollover()
        todayKeystrokes += 1
        UserDefaults.standard.set(todayKeystrokes, forKey: Self.todayKeysCountKey)

        recentTimestamps.append(now)
        recentTimestamps.removeAll { now - $0 > 3.2 }

        updateSpeedMetrics(now: now)
        guard theme != .none else { return }

        let contour = PetContourCache.shared.currentContour()
        field.emitKeystrokeImpulse(
            theme: theme,
            power: intensity,
            contour: contour,
            facingLeft: PetModel.shared.facingLeft
        )
        emitStrokeOverlayItem(now: now)
    }

    private func checkDayRollover() {
        let today = Day.today
        let d = UserDefaults.standard
        if d.string(forKey: Self.meritDayKey) != today {
            d.set(today, forKey: Self.meritDayKey)
            todayMerit = 0
            todayKeystrokes = 0
            d.set(0, forKey: Self.meritCountKey)
            d.set(0, forKey: Self.todayKeysCountKey)
        }
    }

    private func updateSpeedMetrics(now: TimeInterval) {
        let windowSec: TimeInterval = 3.0
        let valid = recentTimestamps.filter { now - $0 <= windowSec }
        let rawKPM = Int((Double(valid.count) / windowSec * 60.0).rounded())
        kpm = rawKPM

        let fullScaleKPM = 225.0 * sensitivity
        let targetIntensity = min(1.0, Double(rawKPM) / max(80.0, fullScaleKPM))
        intensity = intensity * 0.30 + targetIntensity * 0.70

        if rawKPM == 0 || intensity < 0.03 {
            tier = 0
        } else if intensity < 0.36 {
            tier = 1
        } else if intensity < 0.74 {
            tier = 2
        } else {
            tier = 3
        }
    }

    private func emitStrokeOverlayItem(now: TimeInterval) {
        switch theme {
        case .woodenFish:
            let isCrit = (tier == 3 && combo % 20 == 0)
            let gain = isCrit ? 99 : 1
            todayMerit += gain
            UserDefaults.standard.set(todayMerit, forKey: Self.meritCountKey)
            if woodenFishSound {
                NSSound(named: NSSound.Name("Tink"))?.play()
            }
            let label = isCrit ? L("vfx.meritCrit") : L("vfx.meritPlus1")
            spawnBurst(
                text: label,
                color: Color(red: 0.898, green: 0.675, blue: 0.267),
                style: .gildedWeibei,
                startX: 46 + CGFloat.random(in: -10...10),
                startY: -10,
                driftX: CGFloat.random(in: -10...14),
                riseY: isCrit ? -86 : -58,
                scale: isCrit ? 1.24 : 1.0,
                lifetime: isCrit ? 1.35 : 0.98
            )

        case .music:
            let notes = ["♪", "♫", "♬", "♩"]
            let colors: [Color] = [
                Color(red: 1.0, green: 0.45, blue: 0.78),
                Color(red: 0.68, green: 0.45, blue: 1.0),
                Color(red: 0.25, green: 0.88, blue: 1.0),
                Color(red: 1.0, green: 0.78, blue: 0.25)
            ]
            spawnBurst(
                text: notes[combo % notes.count],
                color: colors[combo % colors.count],
                startX: CGFloat.random(in: -34...34),
                startY: -18,
                driftX: CGFloat.random(in: -38...38),
                riseY: CGFloat.random(in: -88 ... -48),
                scale: tier == 3 ? 1.22 : 0.96,
                lifetime: 1.05
            )

        case .hardWork:
            if tier >= 2 && combo % 3 == 0 {
                let isSteam = (tier == 3 && combo % 6 == 0)
                spawnBurst(
                    text: isSteam ? "💨" : "💧",
                    color: .cyan,
                    startX: CGFloat.random(in: -36...36),
                    startY: -26,
                    driftX: CGFloat.random(in: -34...34),
                    riseY: isSteam ? -70 : -34,
                    scale: tier == 3 ? 1.02 : 0.84,
                    lifetime: 0.75
                )
            }

        default:
            break
        }
    }

    private func spawnBurst(text: String, color: Color, style: VFXBurstStyle = .standard,
                            startX: CGFloat, startY: CGFloat,
                            driftX: CGFloat, riseY: CGFloat, scale: CGFloat, lifetime: TimeInterval) {
        let now = Date().timeIntervalSinceReferenceDate
        let item = VFXBurstItem(
            text: text,
            color: color,
            style: style,
            startX: startX,
            startY: startY,
            driftX: driftX,
            riseY: riseY,
            scale: scale,
            bornAt: now,
            lifetime: lifetime
        )
        bursts.append(item)
        if bursts.count > 26 {
            bursts.removeFirst(bursts.count - 26)
        }
    }

    private func tickDecay() {
        let now = Date().timeIntervalSinceReferenceDate

        if !bursts.isEmpty {
            bursts.removeAll { now - $0.bornAt >= $0.lifetime }
        }

        if confettiActive && now - confettiBornAt > 2.7 {
            confettiActive = false
            confettiPieces = []
        }

        if !recentTimestamps.isEmpty || intensity > 0.008 {
            recentTimestamps.removeAll { now - $0 > 3.2 }
            if recentTimestamps.isEmpty {
                // 平滑余烬衰减：熊熊烈火先退为星星之火，再柔和熄灭
                intensity *= 0.83
                if intensity < 0.015 {
                    intensity = 0
                    kpm = 0
                    tier = 0
                    if now - lastInputTime > 2.5 { combo = 0 }
                }
            } else {
                updateSpeedMetrics(now: now)
            }
        }

        let stillWarm = (now - lastStrikeAt) < 2.25
            || !field.sparks.isEmpty
            || !field.wisps.isEmpty
            || !field.petals.isEmpty
            || !field.bubbles.isEmpty
        if afterglowActive != stillWarm {
            afterglowActive = stillWarm
        }

        if mushroomIdleEnabled && !hasIdleMushroom && (now - lastInputTime) >= 300 {
            hasIdleMushroom = true
        }
    }

    // MARK: 工坊交互预览与庆典触发

    func simulateOverdriveBurst() {
        simTimer?.invalidate()
        if theme == .none { theme = .fire }
        var ticks = 0
        simTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            self.recordKeystroke()
            ticks += 1
            if ticks >= 34 {
                t.invalidate()
                self.simTimer = nil
            }
        }
    }

    func triggerMushroomPreview() {
        guard mushroomIdleEnabled else { return }
        if hasIdleMushroom {
            recordKeystroke()
        } else {
            hasIdleMushroom = true
        }
    }

    private var nightPreviewWork: DispatchWorkItem?

    /// 预览小夜灯：8 秒后自动结束，关闭开关时立即熄灭
    func toggleNightLampPreview() {
        guard nightLampEnabled else { previewNightLamp = false; return }
        nightPreviewWork?.cancel()
        previewNightLamp.toggle()
        if previewNightLamp {
            let work = DispatchWorkItem { [weak self] in self?.previewNightLamp = false }
            nightPreviewWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
        }
    }

    var shouldShowNightLamp: Bool {
        guard nightLampEnabled else { return false }
        if previewNightLamp { return true }
        let h = Calendar.current.component(.hour, from: Date())
        return h >= 23 || h < 5
    }

    var needsRealtimeLoop: Bool {
        intensity > 0.01
            || afterglowActive
            || !bursts.isEmpty
            || confettiActive
            || shouldShowNightLamp
            || hasIdleMushroom
    }

    func triggerConfetti(force: Bool = false) {
        guard force || confettiEnabled else { return }
        let palette: [Color] = [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink]
        var pieces: [ConfettiPiece] = []
        for i in 0..<46 {
            pieces.append(
                ConfettiPiece(
                    color: palette[i % palette.count],
                    startX: CGFloat.random(in: -35...35),
                    vx: CGFloat.random(in: -130...130),
                    vy: CGFloat.random(in: -200 ... -85),
                    spin: Double.random(in: -8...8),
                    width: CGFloat.random(in: 5...9),
                    height: CGFloat.random(in: 8...13)
                )
            )
        }
        confettiPieces = pieces
        confettiBornAt = Date().timeIntervalSinceReferenceDate
        confettiActive = true
    }
}

// MARK: - 后景特效层（挂载于宠物图像正后方：环绕图像轮廓熊熊燃烧的焰冠、光环与背光）

struct PetVFXBackdrop: View {
    let petSize: CGFloat
    @ObservedObject var engine = PetVFXEngine.shared
    @ObservedObject var pet = PetModel.shared

    var body: some View {
        ZStack {
            if engine.needsRealtimeLoop {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let contour = PetContourCache.shared.currentContour()
                    Canvas { g, size in
                        engine.field.stepIfNeeded(now: t, engine: engine, contour: contour, facingLeft: pet.facingLeft)

                        if engine.shouldShowNightLamp {
                            VFXArtRenderer.drawNightLampBack(ctx: &g, size: size, petSize: petSize, t: t)
                        }
                        if engine.theme != .none && (engine.intensity > 0.01 || engine.afterglowActive) {
                            VFXArtRenderer.drawThemeBackdrop(
                                ctx: &g,
                                size: size,
                                petSize: petSize,
                                t: t,
                                engine: engine,
                                contour: contour,
                                facingLeft: pet.facingLeft
                            )
                        }
                    }
                }
            }
        }
        .frame(width: petSize * 1.95, height: petSize * 1.95)
        .allowsHitTesting(false)
    }
}

// MARK: - 前景特效层（挂载于宠物图像正前方：星星之火流光轨迹、轮廓边缘轻舔火苗、挂件与礼花）

struct PetVFXOverlay: View {
    let petSize: CGFloat
    @ObservedObject var engine = PetVFXEngine.shared
    @ObservedObject var pet = PetModel.shared

    var body: some View {
        ZStack {
            if engine.needsRealtimeLoop {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let contour = PetContourCache.shared.currentContour()
                    ZStack {
                        Canvas { g, size in
                            engine.field.stepIfNeeded(now: t, engine: engine, contour: contour, facingLeft: pet.facingLeft)

                            if engine.shouldShowNightLamp {
                                VFXArtRenderer.drawNightLampFront(ctx: &g, size: size, petSize: petSize, t: t)
                            }
                            if engine.theme != .none && (engine.intensity > 0.01 || engine.afterglowActive) {
                                VFXArtRenderer.drawThemeForeground(
                                    ctx: &g,
                                    size: size,
                                    petSize: petSize,
                                    t: t,
                                    engine: engine,
                                    contour: contour,
                                    facingLeft: pet.facingLeft
                                )
                            }
                            if engine.confettiActive {
                                VFXArtRenderer.drawConfetti(ctx: &g, size: size, t: t, engine: engine)
                            }
                        }

                        // 精雕檀木鱼 + 挥槌挂件
                        if engine.theme == .woodenFish && (engine.intensity > 0.015 || (t - engine.lastStrikeAt) < 3.6) {
                            woodenFishAccessory(t: t)
                        }

                        // 极客发光迷你笔电挂件
                        if engine.theme == .hardWork && engine.intensity > 0.03 {
                            sleekLaptopAccessory(t: t)
                        }

                        // 飘字粒子
                        ForEach(engine.bursts) { b in
                            burstItemView(b, now: t)
                        }

                        // 发呆头顶小蘑菇
                        if engine.hasIdleMushroom {
                            Text("🍄")
                                .font(.system(size: max(20, petSize * 0.2)))
                                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                                .scaleEffect(1.0 + 0.06 * sin(t * 3.2), anchor: .bottom)
                                .offset(x: -petSize * 0.08, y: -petSize * 0.46)
                        }

                        // 暴走连击徽章
                        if engine.theme != .none && engine.tier == 3 && engine.combo >= 12 {
                            overdriveComboBadge
                                .offset(y: petSize * 0.46)
                        }
                    }
                }
            }
        }
        .frame(width: petSize * 1.95, height: petSize * 1.95)
        .allowsHitTesting(false)
    }

    // MARK: 温润原木木鱼 + 实木托座挂件
    private func woodenFishAccessory(t: TimeInterval) -> some View {
        let dt = t - engine.lastStrikeAt
        let hitProgress = dt < 0.12 ? (1.0 - dt / 0.12) : 0
        let hitAngle: Double = hitProgress * -40.0
        let squish: CGFloat = dt < 0.09 ? (0.89 + 0.11 * CGFloat(dt / 0.09)) : 1.0

        return ZStack {
            // 敲击瞬间的琉璃暖金 + 青碧色彩晕染脉冲
            if dt < 0.28 {
                let fade = 1.0 - dt / 0.28
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 1.0, green: 0.88, blue: 0.56).opacity(0.50 * fade),
                                Color(red: 1.0, green: 0.62, blue: 0.42).opacity(0.24 * fade),
                                Color(red: 0.40, green: 0.88, blue: 0.80).opacity(0.14 * fade),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 32
                        )
                    )
                    .frame(width: 64, height: 64)
            }

            // 原木/老檀木鱼本体 + 深胡桃木实木底座（无红色）
            Canvas { ctx, sz in
                let cx = sz.width / 2
                let cy = sz.height / 2 + 2

                // 1. 深胡桃木实木雕花托座（自然木质层次，非红色）
                let footL = CGRect(x: cx - 13, y: cy + 14.5, width: 6.5, height: 3.2)
                let footR = CGRect(x: cx + 6.5, y: cy + 14.5, width: 6.5, height: 3.2)
                let darkWood = Color(red: 0.26, green: 0.17, blue: 0.10)
                ctx.fill(Path(roundedRect: footL, cornerRadius: 1.5), with: .color(darkWood))
                ctx.fill(Path(roundedRect: footR, cornerRadius: 1.5), with: .color(darkWood))

                var stand = Path()
                stand.move(to: CGPoint(x: cx - 17.5, y: cy + 9.5))
                stand.addQuadCurve(to: CGPoint(x: cx + 17.5, y: cy + 9.5), control: CGPoint(x: cx, y: cy + 11.2))
                stand.addLine(to: CGPoint(x: cx + 15.0, y: cy + 15.2))
                stand.addQuadCurve(to: CGPoint(x: cx - 15.0, y: cy + 15.2), control: CGPoint(x: cx, y: cy + 16.2))
                stand.closeSubpath()

                ctx.fill(
                    stand,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.55, green: 0.39, blue: 0.24),
                            Color(red: 0.41, green: 0.28, blue: 0.16),
                            Color(red: 0.28, green: 0.18, blue: 0.10)
                        ]),
                        startPoint: CGPoint(x: cx - 16, y: cy + 9),
                        endPoint: CGPoint(x: cx + 16, y: cy + 16)
                    )
                )
                // 木托上沿温润木纹高光线
                var standRim = Path()
                standRim.move(to: CGPoint(x: cx - 16.5, y: cy + 10.0))
                standRim.addQuadCurve(to: CGPoint(x: cx + 16.5, y: cy + 10.0), control: CGPoint(x: cx, y: cy + 11.5))
                ctx.stroke(standRim, with: .color(Color(red: 0.76, green: 0.60, blue: 0.42).opacity(0.55)), lineWidth: 0.9)

                // 2. 木鱼圆润饱满鱼身轮廓（左侧饱满共鸣腹，右侧微收鱼尾脊）
                var body = Path()
                body.move(to: CGPoint(x: cx - 18.5, y: cy + 0.5))
                body.addCurve(
                    to: CGPoint(x: cx + 2.0, y: cy - 12.5),
                    control1: CGPoint(x: cx - 18.5, y: cy - 8.5),
                    control2: CGPoint(x: cx - 9.5, y: cy - 12.8)
                )
                body.addCurve(
                    to: CGPoint(x: cx + 18.0, y: cy + 1.0),
                    control1: CGPoint(x: cx + 11.5, y: cy - 12.2),
                    control2: CGPoint(x: cx + 18.2, y: cy - 6.0)
                )
                body.addCurve(
                    to: CGPoint(x: cx - 1.0, y: cy + 11.5),
                    control1: CGPoint(x: cx + 17.8, y: cy + 7.8),
                    control2: CGPoint(x: cx + 9.5, y: cy + 11.5)
                )
                body.addCurve(
                    to: CGPoint(x: cx - 18.5, y: cy + 0.5),
                    control1: CGPoint(x: cx - 11.5, y: cy + 11.5),
                    control2: CGPoint(x: cx - 18.5, y: cy + 7.5)
                )
                body.closeSubpath()

                // 雅致楠木 / 老黄花梨原木渐变色泽（去高饱和橘黄，呈温润木质哑光感）
                ctx.fill(
                    body,
                    with: .radialGradient(
                        Gradient(colors: [
                            Color(red: 0.88, green: 0.76, blue: 0.58),
                            Color(red: 0.74, green: 0.57, blue: 0.38),
                            Color(red: 0.55, green: 0.39, blue: 0.24),
                            Color(red: 0.39, green: 0.26, blue: 0.15)
                        ]),
                        center: CGPoint(x: cx - 5, y: cy - 6),
                        startRadius: 2,
                        endRadius: 28
                    )
                )

                // 天然细腻年轮木纹弧线
                var grain1 = Path()
                grain1.move(to: CGPoint(x: cx - 12, y: cy - 6))
                grain1.addQuadCurve(to: CGPoint(x: cx + 11, y: cy - 4), control: CGPoint(x: cx - 1, y: cy - 10))
                ctx.stroke(grain1, with: .color(Color(red: 0.44, green: 0.29, blue: 0.16).opacity(0.20)), lineWidth: 0.9)

                var grain2 = Path()
                grain2.move(to: CGPoint(x: cx - 14, y: cy + 6))
                grain2.addQuadCurve(to: CGPoint(x: cx + 12, y: cy + 6.5), control: CGPoint(x: cx - 1, y: cy + 9.5))
                ctx.stroke(grain2, with: .color(Color(red: 0.92, green: 0.80, blue: 0.62).opacity(0.18)), lineWidth: 0.8)

                // 顶部丝滑包浆柔光
                let glossRect = CGRect(x: cx - 11.5, y: cy - 10.2, width: 18, height: 6.5)
                ctx.fill(Path(ellipseIn: glossRect), with: .color(Color(red: 1.0, green: 0.95, blue: 0.86).opacity(0.20)))

                // 3. 木鱼音槽雕纹（内凹斜切浅木边 + 深胡桃木共鸣腔）
                var slitBevel = Path()
                slitBevel.move(to: CGPoint(x: cx - 16.5, y: cy + 2.3))
                slitBevel.addQuadCurve(to: CGPoint(x: cx + 6.0, y: cy + 1.3), control: CGPoint(x: cx - 5.0, y: cy + 5.3))
                ctx.stroke(slitBevel, with: .color(Color(red: 0.88, green: 0.74, blue: 0.54).opacity(0.45)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))

                let cavityColor = Color(red: 0.21, green: 0.12, blue: 0.06)
                let holeRect = CGRect(x: cx + 3.5, y: cy - 2.0, width: 5.6, height: 5.6)
                ctx.fill(Path(ellipseIn: holeRect), with: .color(cavityColor))
                var slit = Path()
                slit.move(to: CGPoint(x: cx - 16.8, y: cy + 1.8))
                slit.addQuadCurve(to: CGPoint(x: cx + 5.8, y: cy + 0.9), control: CGPoint(x: cx - 5.0, y: cy + 4.8))
                ctx.stroke(slit, with: .color(cavityColor), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            }
            .frame(width: 50, height: 44)
            .shadow(color: .black.opacity(0.26), radius: 3, y: 2)
            .scaleEffect(x: 2.0 - squish, y: squish, anchor: .bottom)

            // 配套双色原木小木槌（胡桃木槌头 + 浅黄杨木嵌圈 + 原木槌柄）
            HStack(spacing: 0) {
                ZStack {
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.76, green: 0.59, blue: 0.40),
                                    Color(red: 0.48, green: 0.33, blue: 0.19)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 11.5, height: 9.2)
                    Rectangle()
                        .fill(Color(red: 0.90, green: 0.79, blue: 0.62).opacity(0.85))
                        .frame(width: 1.8, height: 8.8)
                }
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.64, green: 0.46, blue: 0.29),
                                Color(red: 0.44, green: 0.29, blue: 0.17)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 19, height: 2.8)
            }
            .offset(x: 9, y: -16)
            .rotationEffect(.degrees(24 + hitAngle), anchor: .trailing)
        }
        .offset(x: petSize * 0.36, y: petSize * 0.25)
    }

    // MARK: 极客发光迷你笔电挂件
    private func sleekLaptopAccessory(t: TimeInterval) -> some View {
        let dt = t - engine.lastStrikeAt
        let bounce: CGFloat = dt < 0.08 ? -2.2 : 0
        let screenGlow = 0.45 + 0.45 * abs(sin(t * 14))

        return ZStack {
            Canvas { ctx, sz in
                let cx = sz.width / 2
                let cy = sz.height / 2 + 2

                // 屏幕发出的蓝青色键盘冷光
                ctx.blendMode = .plusLighter
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - 22, y: cy - 14, width: 44, height: 24)),
                    with: .radialGradient(
                        Gradient(colors: [Color.cyan.opacity(0.32 * screenGlow), Color.clear]),
                        center: CGPoint(x: cx, y: cy - 2),
                        startRadius: 2,
                        endRadius: 22
                    )
                )
                ctx.blendMode = .normal

                // 键盘底座
                var base = Path()
                base.move(to: CGPoint(x: cx - 19, y: cy + 8))
                base.addLine(to: CGPoint(x: cx + 15, y: cy + 8))
                base.addLine(to: CGPoint(x: cx + 19, y: cy + 12))
                base.addLine(to: CGPoint(x: cx - 15, y: cy + 12))
                base.closeSubpath()
                ctx.fill(base, with: .color(Color(white: 0.74)))

                // 银灰金属屏幕背盖（微倾斜梯形）
                var lid = Path()
                lid.move(to: CGPoint(x: cx - 15, y: cy - 10))
                lid.addLine(to: CGPoint(x: cx + 13, y: cy - 10))
                lid.addLine(to: CGPoint(x: cx + 16, y: cy + 8))
                lid.addLine(to: CGPoint(x: cx - 12, y: cy + 8))
                lid.closeSubpath()
                ctx.fill(
                    lid,
                    with: .linearGradient(
                        Gradient(colors: [Color(white: 0.90), Color(white: 0.64)]),
                        startPoint: CGPoint(x: cx - 14, y: cy - 10),
                        endPoint: CGPoint(x: cx + 14, y: cy + 8)
                    )
                )
                ctx.stroke(lid, with: .color(Color.white.opacity(0.65)), lineWidth: 0.8)

                // 背盖发光小爪印呼吸灯
                let logoRect = CGRect(x: cx - 1.5, y: cy - 3, width: 5, height: 5)
                ctx.fill(Path(ellipseIn: logoRect), with: .color(Color.cyan.opacity(0.9)))
            }
            .frame(width: 48, height: 34)
            .shadow(color: .black.opacity(0.25), radius: 2.5, y: 2)
            .offset(y: bounce)
        }
        .offset(x: petSize * 0.25, y: petSize * 0.28)
    }

    private var overdriveComboBadge: some View {
        HStack(spacing: 4) {
            Text(engine.theme.badge)
                .font(.system(size: 11))
            Text("\(engine.kpm) KPM · x\(engine.combo)")
                .font(.system(size: 10, weight: .heavy, design: .rounded).monospacedDigit())
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [engine.theme.accentColor, engine.theme == .fire ? .red : engine.theme.accentColor.opacity(0.8)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .foregroundStyle(.white)
        .shadow(color: engine.theme.accentColor.opacity(0.55), radius: 5)
    }

    private static func weibeiFont(size: CGFloat) -> Font {
        if let f = NSFont(name: "WeibeiSC-Bold", size: size)
            ?? NSFont(name: "Weibei SC", size: size)
            ?? NSFont(name: "STKaitiSC-Bold", size: size) {
            return Font(f)
        }
        return .system(size: size, weight: .bold, design: .serif)
    }

    @ViewBuilder
    private func burstItemView(_ item: VFXBurstItem, now: TimeInterval) -> some View {
        let p = min(1.0, max(0.0, (now - item.bornAt) / max(0.1, item.lifetime)))
        let eased = 1.0 - pow(1.0 - p, 2.0)
        let x = item.startX + item.driftX * CGFloat(eased)
        let y = item.startY + item.riseY * CGFloat(eased)
        let alpha = p < 0.65 ? 1.0 : (1.0 - (p - 0.65) / 0.35)

        if item.style == .gildedWeibei {
            let popScale: CGFloat = p < 0.18
                ? (0.90 + 0.14 * CGFloat(p / 0.18))
                : (1.04 - 0.04 * CGFloat(min(1.0, (p - 0.18) / 0.82)))
            // B · 古刹鎏金：#FFEAB3 (0%) -> #E5AC44 (52%) -> #B97318 (100%)
            let antiqueGilded = LinearGradient(
                stops: [
                    .init(color: Color(red: 1.000, green: 0.918, blue: 0.702), location: 0.0),
                    .init(color: Color(red: 0.898, green: 0.675, blue: 0.267), location: 0.52),
                    .init(color: Color(red: 0.725, green: 0.451, blue: 0.094), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Text(item.text)
                .font(Self.weibeiFont(size: 17.5 * item.scale))
                .tracking(0.6)
                .foregroundStyle(antiqueGilded)
                .shadow(color: Color(red: 0.898, green: 0.675, blue: 0.267).opacity(0.48), radius: 5, y: 1)
                .shadow(color: .black.opacity(0.55), radius: 1.5, y: 1)
                .scaleEffect(popScale)
                .offset(x: x, y: y)
                .opacity(alpha)
        } else {
            Text(item.text)
                .font(.system(size: 13 * item.scale, weight: .bold, design: .rounded))
                .foregroundStyle(item.color)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                .offset(x: x, y: y)
                .opacity(alpha)
        }
    }
}

// MARK: - 艺术级双层程序化渲染器（HDR 加法混合 `.plusLighter` + 真实轮廓贴合流火）

enum VFXArtRenderer {

    // MARK: 深夜萤火虫小夜灯（前后双层景深）

    static func drawNightLampBack(ctx: inout GraphicsContext, size: CGSize, petSize: CGFloat, t: TimeInterval) {
        let cx = size.width / 2
        let cy = size.height / 2 + petSize * 0.08
        let pulse = 0.94 + 0.06 * CGFloat(sin(t * 1.8))
        let glowR = petSize * 0.68 * pulse

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter
            let rect = CGRect(x: cx - glowR, y: cy - glowR * 0.8, width: glowR * 2, height: glowR * 1.6)
            layer.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 1.0, green: 0.82, blue: 0.36).opacity(0.28),
                        Color(red: 1.0, green: 0.56, blue: 0.16).opacity(0.10),
                        Color.clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 6,
                    endRadius: glowR
                )
            )
            drawFireflies(layer: &layer, cx: cx, cy: size.height / 2, petSize: petSize, t: t, indices: 0..<4)
        }
    }

    static func drawNightLampFront(ctx: inout GraphicsContext, size: CGSize, petSize: CGFloat, t: TimeInterval) {
        let cx = size.width / 2
        let cy = size.height / 2
        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter
            drawFireflies(layer: &layer, cx: cx, cy: cy, petSize: petSize, t: t, indices: 4..<8)
        }
    }

    private static func drawFireflies(layer: inout GraphicsContext, cx: CGFloat, cy: CGFloat, petSize: CGFloat, t: TimeInterval, indices: Range<Int>) {
        for i in indices {
            let seed = Double(i) * 1.41
            let rx = petSize * (0.42 + 0.12 * CGFloat(sin(seed * 2.3)))
            let ry = petSize * (0.28 + 0.10 * CGFloat(cos(seed * 1.9)))
            let fx = cx + CGFloat(cos(t * 0.75 + seed * 2.1)) * rx
            let fy = cy + CGFloat(sin(t * 1.05 + seed * 1.7)) * ry - 6
            let twinkle = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * 2.8 + seed * 3.1), 1.6)

            let haloR: CGFloat = 10.0
            layer.fill(
                Path(ellipseIn: CGRect(x: fx - haloR, y: fy - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 1.0, green: 0.93, blue: 0.45).opacity(0.55 * twinkle),
                        Color.orange.opacity(0.12 * twinkle),
                        Color.clear
                    ]),
                    center: CGPoint(x: fx, y: fy),
                    startRadius: 0.5,
                    endRadius: haloR
                )
            )
            let coreR: CGFloat = 2.0
            layer.fill(
                Path(ellipseIn: CGRect(x: fx - coreR, y: fy - coreR, width: coreR * 2, height: coreR * 2)),
                with: .color(Color(red: 1.0, green: 0.99, blue: 0.85).opacity(twinkle))
            )
        }
    }

    // MARK: 后景主渲染分发

    static func drawThemeBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        contour: PetSilhouetteContour,
        facingLeft: Bool
    ) {
        switch engine.theme {
        case .fire:
            drawFireBackdrop(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, contour: contour, facingLeft: facingLeft)
        case .woodenFish:
            drawWoodenFishBackdrop(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .lightning:
            drawLightningLayer(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, contour: contour, facingLeft: facingLeft, isFront: false)
        case .hardWork:
            drawHardWorkBackdrop(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, contour: contour, facingLeft: facingLeft)
        case .music:
            drawMusicBackdrop(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .sakura:
            drawSakuraLayer(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, isFront: false)
        case .alchemy:
            drawAlchemyBackdrop(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .none:
            break
        }
    }

    // MARK: 前景主渲染分发

    static func drawThemeForeground(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        contour: PetSilhouetteContour,
        facingLeft: Bool
    ) {
        switch engine.theme {
        case .fire:
            drawFireForeground(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .woodenFish:
            drawWoodenFishForeground(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .lightning:
            drawLightningLayer(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, contour: contour, facingLeft: facingLeft, isFront: true)
        case .hardWork:
            break
        case .music:
            break
        case .sakura:
            drawSakuraLayer(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine, isFront: true)
        case .alchemy:
            drawAlchemyForeground(ctx: &ctx, size: size, petSize: petSize, t: t, engine: engine)
        case .none:
            break
        }
    }

    // MARK: - 🔥 烈焰燃魂（星星之火 -> 沿着真实图片轮廓向上流淌 -> 360° 熊熊燃烧）

    private static func drawFireBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        contour: PetSilhouetteContour,
        facingLeft: Bool
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let p = CGFloat(engine.intensity)

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            // 1. 柔和热浪底光（低速微暖余烬光，高速炽烈绯红金光晕）
            if p > 0.02 {
                let glowR = petSize * (0.42 + 0.46 * p)
                let gCenter = CGPoint(x: cx, y: cy + petSize * (0.14 - 0.14 * p))
                let gRect = CGRect(x: gCenter.x - glowR, y: gCenter.y - glowR, width: glowR * 2, height: glowR * 2)
                layer.fill(
                    Path(ellipseIn: gRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color(red: 1.0, green: 0.42, blue: 0.06).opacity(Double(0.10 + 0.34 * p)),
                            Color(red: 0.85, green: 0.12, blue: 0.02).opacity(Double(0.04 + 0.18 * p)),
                            Color.clear
                        ]),
                        center: gCenter,
                        startRadius: petSize * 0.08,
                        endRadius: glowR
                    )
                )
            }

            // 2. 围绕图片真实轮廓的连续流火冠冕（从低速局部星火微光，平滑过渡到全图 360° 熊熊燃烧）
            if p > 0.14 {
                let coronaPower = min(1.0, (p - 0.14) / 0.86)
                drawContourFlameCorona(
                    layer: &layer,
                    cx: cx,
                    cy: cy,
                    petSize: petSize,
                    t: t,
                    power: coronaPower,
                    contour: contour,
                    facingLeft: facingLeft
                )
            } else if p > 0.02 {
                // 极慢打字时（「星星之火」阶段）：仅在轮廓底部边缘闪烁柔和的余烬暖边，突出飞舞的火星
                let rimAlpha = Double(p / 0.14) * 0.32
                let emberPath = buildContourFlameShellPath(
                    cx: cx, cy: cy, petSize: petSize, t: t,
                    contour: contour, facingLeft: facingLeft,
                    coveragePower: 0.15,
                    radialAmplitude: 0.045,
                    upwardLift: 0.03,
                    freqScale: 1.0,
                    phaseOffset: 0
                )
                layer.fill(emberPath, with: .color(Color(red: 1.0, green: 0.42, blue: 0.08).opacity(rimAlpha)))
            }

            // 3. 后景脱离轮廓向上翻卷的灵动 S 形流火舌
            for w in engine.field.wisps where !w.isFront {
                drawFlameWisp(layer: &layer, cx: cx, cy: cy, petSize: petSize, wisp: w, opacityScale: 0.92)
            }

            // 4. 后景星星之火流光火星
            for s in engine.field.sparks where !s.isFront {
                drawFireSpark(layer: &layer, cx: cx, cy: cy, petSize: petSize, spark: s, t: t)
            }
        }
    }

    private static func drawFireForeground(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let cx = size.width / 2
        let cy = size.height / 2

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            // 1. 前景贴边轻舔的半透明小火舌（营造火焰从背后环抱到前方的立体包裹感，不挡宠物五官）
            for w in engine.field.wisps where w.isFront {
                drawFlameWisp(layer: &layer, cx: cx, cy: cy, petSize: petSize, wisp: w, opacityScale: 0.56)
            }

            // 2. 前景灵动飞舞的「星星之火」流光火星（带运动拖尾与呼吸闪烁）
            for s in engine.field.sparks where s.isFront {
                drawFireSpark(layer: &layer, cx: cx, cy: cy, petSize: petSize, spark: s, t: t)
            }
        }
    }

    /// 三层黑体辐射渐变轮廓焰冠（外层绯红烈焰 + 中层流金橘火 + 内层炽白贴边背光）
    private static func drawContourFlameCorona(
        layer: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        petSize: CGFloat,
        t: TimeInterval,
        power: CGFloat,
        contour: PetSilhouetteContour,
        facingLeft: Bool
    ) {
        // 第一层：外焰绯红深橘巨焰（体积感与向上升腾的火浪尖峰）
        let outerPath = buildContourFlameShellPath(
            cx: cx, cy: cy, petSize: petSize, t: t,
            contour: contour, facingLeft: facingLeft,
            coveragePower: power,
            radialAmplitude: 0.06 + 0.19 * power,
            upwardLift: 0.05 + 0.24 * power,
            freqScale: 1.0,
            phaseOffset: 0.0
        )
        let topY = cy - petSize * (0.45 + 0.35 * power)
        let botY = cy + petSize * 0.48
        layer.fill(
            outerPath,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.92, green: 0.14, blue: 0.02).opacity(Double(0.32 + 0.38 * power)),
                    Color(red: 1.0, green: 0.36, blue: 0.04).opacity(Double(0.45 + 0.38 * power)),
                    Color(red: 0.95, green: 0.22, blue: 0.02).opacity(Double(0.28 + 0.30 * power))
                ]),
                startPoint: CGPoint(x: cx, y: topY),
                endPoint: CGPoint(x: cx, y: botY)
            )
        )

        // 第二层：中焰明亮琥珀金橘火舌（不同相位与更高频率，交叠出真实火焰层次）
        let midPath = buildContourFlameShellPath(
            cx: cx, cy: cy, petSize: petSize, t: t * 1.18,
            contour: contour, facingLeft: facingLeft,
            coveragePower: power,
            radialAmplitude: 0.04 + 0.13 * power,
            upwardLift: 0.03 + 0.16 * power,
            freqScale: 1.35,
            phaseOffset: 2.1
        )
        layer.fill(
            midPath,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 1.0, green: 0.58, blue: 0.08).opacity(Double(0.35 + 0.42 * power)),
                    Color(red: 1.0, green: 0.76, blue: 0.16).opacity(Double(0.42 + 0.44 * power))
                ]),
                startPoint: CGPoint(x: cx, y: topY + petSize * 0.08),
                endPoint: CGPoint(x: cx, y: botY)
            )
        )

        // 第三层：紧贴宠物图像边缘的炽白流金轮廓内焰（把宠物抠图边缘勾勒得熠熠生辉）
        let corePath = buildContourFlameShellPath(
            cx: cx, cy: cy, petSize: petSize, t: t * 1.35,
            contour: contour, facingLeft: facingLeft,
            coveragePower: power,
            radialAmplitude: 0.018 + 0.055 * power,
            upwardLift: 0.015 + 0.075 * power,
            freqScale: 1.7,
            phaseOffset: 4.3
        )
        layer.fill(
            corePath,
            with: .color(Color(red: 1.0, green: 0.95, blue: 0.70).opacity(Double(0.24 + 0.48 * power)))
        )
    }

    /// 沿宠物真实轮廓 `polarRadii` 构建平滑闭合且火浪自下而上攀升的有机火焰曲线
    private static func buildContourFlameShellPath(
        cx: CGFloat,
        cy: CGFloat,
        petSize: CGFloat,
        t: TimeInterval,
        contour: PetSilhouetteContour,
        facingLeft: Bool,
        coveragePower: CGFloat,
        radialAmplitude: CGFloat,
        upwardLift: CGFloat,
        freqScale: Double,
        phaseOffset: Double
    ) -> Path {
        let n = PetSilhouetteContour.binCount
        var pts: [CGPoint] = []
        pts.reserveCapacity(n)

        // activeTopThreshold 控制火焰从底部向上蔓延包裹整张图片的程度：
        // coveragePower = 0.1 -> 仅底部托起微火；coveragePower = 1.0 -> 360° 完全围绕整张图片熊熊燃烧！
        let spreadThreshold = 1.0 - Double(min(1.0, coveragePower * 1.15)) * 2.15 // 从 +1(底) 推进到 -1.15(越过头顶全包裹)

        for k in 0..<n {
            let baseAngle = Double(k) * (2.0 * .pi / Double(n))
            let sinA = sin(baseAngle) // +1 为底部，-1 为顶部
            let cosA = cos(baseAngle)

            // 计算当前轮廓角度处的燃烧激活度（平滑渐变过渡，无硬切边）
            let env = min(1.0, max(0.0, (sinA - spreadThreshold) / 0.55))

            // 关键动态原理：climb 相位随 sinA 减小（向上）与 t 增大同步推进 -> 火舌沿图片左右两侧边缘源源不断向上攀升！
            let climb = sinA * 4.2 * freqScale + t * (6.8 + 5.2 * Double(coveragePower)) + phaseOffset
            let w1 = sin(climb + cosA * 2.4)
            let w2 = sin(climb * 1.9 - baseAngle * 4.0 + 1.3)
            let w3 = sin(climb * 3.3 + baseAngle * 7.0 - t * 4.0)
            let raw = max(0.0, 0.52 + 0.27 * w1 + 0.13 * w2 + 0.08 * w3)
            // 幂函数塑形：让火焰波谷柔和贴合图片，波峰化作灵动尖锐的火舌
            let tongue = CGFloat(pow(raw, 1.55) * env)

            let extraR = radialAmplitude * (0.22 * CGFloat(env) + 1.05 * tongue)
            var p = contour.point(atBin: k, facingLeft: facingLeft, extraRadius: extraR)

            // 火焰受热浮力自然向上拉伸，顶部轮廓处拔起熊熊火冠
            let upwardFactor = CGFloat(max(0.15, 0.65 - 0.5 * sinA))
            let swayX = CGFloat(sin(t * 7.5 + sinA * 5.0 + phaseOffset)) * 0.022 * tongue
            p.x += swayX
            p.y -= upwardLift * tongue * upwardFactor

            pts.append(CGPoint(x: cx + p.x * petSize, y: cy + p.y * petSize))
        }

        // 用中点二次贝塞尔曲线连接 72 个轮廓采样点，保证 100% 丝滑有机的流体火焰边缘
        var path = Path()
        guard pts.count >= 3 else { return path }
        let mid0 = CGPoint(x: (pts[pts.count - 1].x + pts[0].x) * 0.5, y: (pts[pts.count - 1].y + pts[0].y) * 0.5)
        path.move(to: mid0)
        for i in 0..<pts.count {
            let curr = pts[i]
            let next = pts[(i + 1) % pts.count]
            let mid = CGPoint(x: (curr.x + next.x) * 0.5, y: (curr.y + next.y) * 0.5)
            path.addQuadCurve(to: mid, control: curr)
        }
        path.closeSubpath()
        return path
    }

    /// 单簇脱离轮廓向上翻卷的 S 形水滴流火舌
    private static func drawFlameWisp(
        layer: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        petSize: CGFloat,
        wisp: FireFlameWisp,
        opacityScale: Double
    ) {
        let p = min(1.0, max(0.0, wisp.age / max(0.05, wisp.life)))
        let fadeIn = min(1.0, p / 0.18)
        let fadeOut = pow(1.0 - p, 1.25)
        let alpha = fadeIn * fadeOut * opacityScale
        guard alpha > 0.02 else { return }

        let x = cx + wisp.x * petSize
        let y = cy + wisp.y * petSize
        let w = wisp.width * petSize * CGFloat(1.0 - 0.45 * p)
        let h = wisp.height * petSize * CGFloat(0.75 + 0.45 * sin(p * .pi))
        let bend = CGFloat(sin(wisp.age * wisp.curlFreq + wisp.seed)) * w * 0.85

        // S 形灵动水滴火苗路径（底部圆润饱满，向上弯曲收成锐利火尖）
        var flame = Path()
        let baseCenter = CGPoint(x: x, y: y + h * 0.35)
        let tip = CGPoint(x: x + bend, y: y - h * 0.65)
        flame.move(to: baseCenter)
        flame.addCurve(
            to: tip,
            control1: CGPoint(x: x - w, y: y + h * 0.25),
            control2: CGPoint(x: x - w * 0.35 + bend * 0.4, y: y - h * 0.25)
        )
        flame.addCurve(
            to: baseCenter,
            control1: CGPoint(x: x + w * 0.35 + bend * 0.4, y: y - h * 0.25),
            control2: CGPoint(x: x + w, y: y + h * 0.25)
        )
        flame.closeSubpath()

        // 随生命周期黑体降温变色：炽白金黄 -> 亮橘烈焰 -> 绯红余烬
        let topColor: Color
        let bottomColor: Color
        if p < 0.32 {
            topColor = Color(red: 1.0, green: 0.68, blue: 0.12).opacity(alpha)
            bottomColor = Color(red: 1.0, green: 0.96, blue: 0.72).opacity(alpha)
        } else if p < 0.68 {
            topColor = Color(red: 0.96, green: 0.24, blue: 0.03).opacity(alpha)
            bottomColor = Color(red: 1.0, green: 0.70, blue: 0.14).opacity(alpha)
        } else {
            topColor = Color(red: 0.78, green: 0.08, blue: 0.02).opacity(alpha * 0.85)
            bottomColor = Color(red: 0.98, green: 0.36, blue: 0.05).opacity(alpha)
        }

        layer.fill(
            flame,
            with: .linearGradient(
                Gradient(colors: [topColor, bottomColor]),
                startPoint: tip,
                endPoint: baseCenter
            )
        )
    }

    /// 精致的「星星之火」粒子（柔光琥珀晕轮 + 运动流光拖尾 + 炽白闪烁星芯）
    private static func drawFireSpark(
        layer: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        petSize: CGFloat,
        spark: FireSparkParticle,
        t: TimeInterval
    ) {
        let p = min(1.0, max(0.0, spark.age / max(0.05, spark.life)))
        let twinkle = 0.52 + 0.48 * sin(spark.age * 20.0 + spark.seed)
        let alpha = min(1.0, p / 0.12) * pow(1.0 - p, 0.85) * twinkle
        guard alpha > 0.03 else { return }

        let x = cx + spark.x * petSize
        let y = cy + spark.y * petSize
        let r = max(1.3, spark.size * petSize * CGFloat(1.0 - 0.35 * p))

        // 沿速度反方向绘制灵动流光细尾
        let tailX = cx + (spark.x - spark.vx * 0.055) * petSize
        let tailY = cy + (spark.y - spark.vy * 0.055) * petSize
        var streak = Path()
        streak.move(to: CGPoint(x: tailX, y: tailY))
        streak.addLine(to: CGPoint(x: x, y: y))

        let emberCol = spark.warmth > 0.45
            ? Color(red: 1.0, green: 0.56, blue: 0.10)
            : Color(red: 1.0, green: 0.32, blue: 0.06)

        layer.stroke(
            streak,
            with: .linearGradient(
                Gradient(colors: [emberCol.opacity(0), emberCol.opacity(alpha * 0.85)]),
                startPoint: CGPoint(x: tailX, y: tailY),
                endPoint: CGPoint(x: x, y: y)
            ),
            style: StrokeStyle(lineWidth: r * 1.35, lineCap: .round)
        )

        // 柔和星火光晕
        let haloR = r * 3.4
        layer.fill(
            Path(ellipseIn: CGRect(x: x - haloR, y: y - haloR, width: haloR * 2, height: haloR * 2)),
            with: .radialGradient(
                Gradient(colors: [
                    emberCol.opacity(alpha * 0.65),
                    Color(red: 0.9, green: 0.18, blue: 0.02).opacity(alpha * 0.18),
                    Color.clear
                ]),
                center: CGPoint(x: x, y: y),
                startRadius: 0.2,
                endRadius: haloR
            )
        )

        // 炽白金黄亮芯
        let coreR = r * 0.78
        layer.fill(
            Path(ellipseIn: CGRect(x: x - coreR, y: y - coreR, width: coreR * 2, height: coreR * 2)),
            with: .color(Color(red: 1.0, green: 0.97, blue: 0.80).opacity(min(1.0, alpha * 1.25)))
        )
    }

    // MARK: - 🪵 赛博木鱼（琉璃幻彩晕染声波 + 敦煌流金青碧渐变光轮）

    private static func drawWoodenFishBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let power = CGFloat(engine.intensity)
        let dt = t - engine.lastStrikeAt

        let glazedPalette: [Color] = [
            Color(red: 1.00, green: 0.86, blue: 0.46), // 暖玉流金
            Color(red: 1.00, green: 0.62, blue: 0.36), // 蜜珀暖霞
            Color(red: 0.96, green: 0.48, blue: 0.62), // 珊瑚莲粉
            Color(red: 0.46, green: 0.88, blue: 0.80), // 琉璃翡翠青
            Color(red: 0.56, green: 0.78, blue: 1.00), // 赛博天青
            Color(red: 1.00, green: 0.86, blue: 0.46)  // 闭合回流金
        ]

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            // 1. 敲击瞬间向外晕染的彩色琉璃声波涟漪（带柔光晕染带，不再是生硬单色细线）
            if dt < 1.05 {
                let p = CGFloat(dt / 1.05)
                let origin = CGPoint(x: cx + petSize * 0.35, y: cy + petSize * 0.25)
                for ring in 0..<2 {
                    let rp = max(0, p - CGFloat(ring) * 0.16)
                    guard rp > 0 && rp < 1 else { continue }
                    let eased = 1.0 - pow(1.0 - rp, 2.0)
                    let fade = Double(pow(1.0 - rp, 1.35))
                    let rx = petSize * (0.14 + 0.62 * eased)
                    let ry = rx * 0.54
                    let rect = CGRect(x: origin.x - rx, y: origin.y - ry, width: rx * 2, height: ry * 2)
                    let ellipsePath = Path(ellipseIn: rect)

                    // 柔光色彩晕染宽边
                    layer.stroke(
                        ellipsePath,
                        with: .conicGradient(
                            Gradient(colors: glazedPalette.map { $0.opacity(0.34 * fade) }),
                            center: origin,
                            angle: .radians(t * 1.2 + Double(ring))
                        ),
                        lineWidth: 7.5 * (1.0 - 0.5 * rp)
                    )
                    // 晶莹高光丝线内芯
                    layer.stroke(
                        ellipsePath,
                        with: .conicGradient(
                            Gradient(colors: glazedPalette.map { $0.opacity(0.82 * fade) }),
                            center: origin,
                            angle: .radians(t * 1.2 + Double(ring))
                        ),
                        lineWidth: 1.8 * (1.0 - 0.4 * rp)
                    )
                }
            }

            // 2. 宠物背后的流光琉璃禅意光轮（多层色彩晕染 + 柔美呼吸莲瓣，低手速即渐显微光）
            let strikeBoost = dt < 0.9 ? CGFloat((1.0 - dt / 0.9) * 0.22) : 0
            let effectivePower = min(1.0, power + strikeBoost)
            if effectivePower > 0.08 {
                let haloAlpha = Double(min(1.0, (effectivePower - 0.08) / 0.72))
                let breathe = 1.0 + 0.025 * CGFloat(sin(t * 2.4))
                let haloR = petSize * (0.44 + 0.10 * effectivePower) * breathe
                let center = CGPoint(x: cx, y: cy - petSize * 0.03)

                // (a) 底层三色氛围漫射光晕（暖金 + 晚霞珊瑚 + 翡翠青碧 柔和交融晕染）
                let ambientR = haloR * 1.38
                layer.fill(
                    Path(ellipseIn: CGRect(x: center.x - ambientR, y: center.y - ambientR, width: ambientR * 2, height: ambientR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color(red: 1.00, green: 0.84, blue: 0.42).opacity(0.22 * haloAlpha),
                            Color(red: 0.98, green: 0.54, blue: 0.44).opacity(0.12 * haloAlpha),
                            Color(red: 0.36, green: 0.86, blue: 0.78).opacity(0.08 * haloAlpha),
                            Color.clear
                        ]),
                        center: center,
                        startRadius: petSize * 0.08,
                        endRadius: ambientR
                    )
                )

                // 两团缓慢绕行的色彩光云，赋予光圈灵动的晕染渐变感
                for cloud in 0..<2 {
                    let cAng = t * 0.65 + Double(cloud) * .pi
                    let cCenter = CGPoint(
                        x: center.x + CGFloat(cos(cAng)) * haloR * 0.38,
                        y: center.y + CGFloat(sin(cAng)) * haloR * 0.38
                    )
                    let cloudR = haloR * 0.85
                    let cloudCol = cloud == 0
                        ? Color(red: 1.00, green: 0.56, blue: 0.48) // 珊瑚暖霞云
                        : Color(red: 0.38, green: 0.88, blue: 0.80) // 琉璃翠青云
                    layer.fill(
                        Path(ellipseIn: CGRect(x: cCenter.x - cloudR, y: cCenter.y - cloudR, width: cloudR * 2, height: cloudR * 2)),
                        with: .radialGradient(
                            Gradient(colors: [cloudCol.opacity(0.16 * haloAlpha), Color.clear]),
                            center: cCenter,
                            startRadius: 4,
                            endRadius: cloudR
                        )
                    )
                }

                // (b) 外围柔美半透明莲华光瓣（替代原先呆板的短直线刻度）
                let petalCount = 8
                for i in 0..<petalCount {
                    let baseA = t * 0.32 + Double(i) * (2.0 * .pi / Double(petalCount))
                    let span = (.pi / Double(petalCount)) * 0.88
                    let p1 = CGPoint(
                        x: center.x + CGFloat(cos(baseA - span)) * haloR * 0.92,
                        y: center.y + CGFloat(sin(baseA - span)) * haloR * 0.92
                    )
                    let p2 = CGPoint(
                        x: center.x + CGFloat(cos(baseA + span)) * haloR * 0.92,
                        y: center.y + CGFloat(sin(baseA + span)) * haloR * 0.92
                    )
                    let tipR = haloR * (1.16 + 0.06 * effectivePower + 0.025 * CGFloat(sin(t * 3.0 + Double(i))))
                    let tip = CGPoint(
                        x: center.x + CGFloat(cos(baseA)) * tipR,
                        y: center.y + CGFloat(sin(baseA)) * tipR
                    )

                    var lotusPetal = Path()
                    lotusPetal.move(to: p1)
                    lotusPetal.addQuadCurve(to: p2, control: tip)
                    lotusPetal.closeSubpath()

                    let petalTint = glazedPalette[i % (glazedPalette.count - 1)]
                    layer.fill(
                        lotusPetal,
                        with: .radialGradient(
                            Gradient(colors: [
                                petalTint.opacity(0.28 * haloAlpha),
                                Color(red: 1.0, green: 0.88, blue: 0.52).opacity(0.10 * haloAlpha),
                                Color.clear
                            ]),
                            center: center,
                            startRadius: haloR * 0.88,
                            endRadius: tipR
                        )
                    )
                    layer.stroke(
                        lotusPetal,
                        with: .color(petalTint.opacity(0.36 * haloAlpha)),
                        lineWidth: 1.1
                    )
                }

                // (c) 三层旋转流光渐变渲染主光圈（宽柔光色带 + 琉璃中环 + 鎏金亮丝内环）
                let mainRingPath = Path(ellipseIn: CGRect(x: center.x - haloR, y: center.y - haloR, width: haloR * 2, height: haloR * 2))
                let spinAngle = Angle.radians(t * 0.55)

                // 第一道：宽幅柔和色彩渲染光带
                layer.stroke(
                    mainRingPath,
                    with: .conicGradient(
                        Gradient(colors: glazedPalette.map { $0.opacity(0.24 * haloAlpha) }),
                        center: center,
                        angle: spinAngle
                    ),
                    lineWidth: petSize * 0.105
                )
                // 第二道：中层凝练幻彩晕染环
                layer.stroke(
                    mainRingPath,
                    with: .conicGradient(
                        Gradient(colors: glazedPalette.map { $0.opacity(0.46 * haloAlpha) }),
                        center: center,
                        angle: spinAngle
                    ),
                    lineWidth: petSize * 0.042
                )
                // 第三道：纤细明亮流光丝线
                layer.stroke(
                    mainRingPath,
                    with: .conicGradient(
                        Gradient(colors: glazedPalette.map { $0.opacity(0.86 * haloAlpha) }),
                        center: center,
                        angle: spinAngle
                    ),
                    lineWidth: 1.7
                )

                // 内层纤巧反向流光副环，增加空间精致度
                let innerR = haloR * 0.84
                let innerRingPath = Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
                layer.stroke(
                    innerRingPath,
                    with: .conicGradient(
                        Gradient(colors: glazedPalette.reversed().map { $0.opacity(0.42 * haloAlpha) }),
                        center: center,
                        angle: .radians(-t * 0.4)
                    ),
                    lineWidth: 1.2
                )
            }
        }
    }

    private static func drawWoodenFishForeground(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let power = CGFloat(engine.intensity)
        guard power > 0.18 else { return }
        let cx = size.width / 2
        let cy = size.height / 2
        let alpha = Double(min(1.0, (power - 0.18) / 0.7))
        let moteColors: [Color] = [
            Color(red: 1.00, green: 0.88, blue: 0.50),
            Color(red: 0.46, green: 0.90, blue: 0.82),
            Color(red: 1.00, green: 0.64, blue: 0.52)
        ]

        // 围绕光圈缓缓升腾的几粒琉璃灵光微尘
        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter
            let count = Int(3 + round(power * 5))
            for i in 0..<count {
                let seed = Double(i) * 1.73
                let cycle = (t * 0.55 + seed).truncatingRemainder(dividingBy: 1.0)
                let fade = sin(cycle * .pi)
                let angle = seed * 2.4 + sin(t * 1.2 + seed) * 0.25
                let r = petSize * (0.40 + 0.12 * CGFloat(sin(seed * 3.1)))
                let mx = cx + CGFloat(cos(angle)) * r
                let my = cy + CGFloat(sin(angle)) * r * 0.65 - CGFloat(cycle) * petSize * 0.24
                let col = moteColors[i % moteColors.count]
                let haloR: CGFloat = 5.5
                layer.fill(
                    Path(ellipseIn: CGRect(x: mx - haloR, y: my - haloR, width: haloR * 2, height: haloR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [col.opacity(0.55 * alpha * fade), Color.clear]),
                        center: CGPoint(x: mx, y: my),
                        startRadius: 0.3,
                        endRadius: haloR
                    )
                )
                layer.fill(
                    Path(ellipseIn: CGRect(x: mx - 1.3, y: my - 1.3, width: 2.6, height: 2.6)),
                    with: .color(Color.white.opacity(0.85 * alpha * fade))
                )
            }
        }
    }

    // MARK: - ⚡ 雷电过载（沿轮廓跃动的 3 层霓虹辉光闪电链）

    private static func drawLightningLayer(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        contour: PetSilhouetteContour,
        facingLeft: Bool,
        isFront: Bool
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let power = CGFloat(engine.intensity)
        guard power > 0.02 else { return }

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            if !isFront {
                let glowR = petSize * (0.42 + 0.30 * power)
                layer.fill(
                    Path(ellipseIn: CGRect(x: cx - glowR, y: cy - glowR, width: glowR * 2, height: glowR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.cyan.opacity(Double(0.10 + 0.22 * power)),
                            Color.purple.opacity(Double(0.05 + 0.14 * power)),
                            Color.clear
                        ]),
                        center: CGPoint(x: cx, y: cy),
                        startRadius: 8,
                        endRadius: glowR
                    )
                )
            }

            let totalArcs = max(2, Int(2 + round(power * 7)))
            let bins = PetSilhouetteContour.binCount
            // 每 0.055 秒刷新一次闪电拓扑种子，呈现真实高压电弧跳跃感
            let tickSeed = floor(t * 18.0)

            for a in 0..<totalArcs {
                let belongsFront = (a % 3 == 0)
                guard belongsFront == isFront else { continue }

                let startBin = Int((tickSeed * 7 + Double(a * (bins / max(1, totalArcs))))) % bins
                let spanBins = 6 + Int(power * 10)

                var bolt = Path()
                var branch = Path()
                var hasBranch = false

                for s in 0...spanBins {
                    let frac = CGFloat(s) / CGFloat(spanBins)
                    let envelope = sin(frac * .pi)
                    let hash = sin(tickSeed * 13.7 + Double(a * 31 + s * 17))
                    let jitter = CGFloat(hash) * (0.025 + 0.085 * power) * envelope
                    let pt = contour.point(atBin: startBin + s, facingLeft: facingLeft, extraRadius: 0.025 + 0.04 * power + jitter)
                    let canvasPt = CGPoint(x: cx + pt.x * petSize, y: cy + pt.y * petSize)

                    if s == 0 {
                        bolt.move(to: canvasPt)
                    } else {
                        bolt.addLine(to: canvasPt)
                    }

                    // 高能电弧分叉支流
                    if power > 0.45 && s == spanBins / 2 {
                        hasBranch = true
                        branch.move(to: canvasPt)
                        let forkPt = contour.point(atBin: startBin + s + 3, facingLeft: facingLeft, extraRadius: 0.14 + 0.10 * power)
                        branch.addLine(to: CGPoint(x: cx + forkPt.x * petSize, y: cy + forkPt.y * petSize))
                    }
                }

                let alpha = isFront ? 0.78 : 0.95
                // 三层霓虹辉光：宽紫罗兰外晕 -> 电光青中层 -> 纯白高亮电芯
                layer.stroke(bolt, with: .color(Color(red: 0.55, green: 0.25, blue: 1.0).opacity(0.42 * alpha)), style: StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round))
                layer.stroke(bolt, with: .color(Color.cyan.opacity(0.80 * alpha)), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                layer.stroke(bolt, with: .color(Color.white.opacity(0.95 * alpha)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))

                if hasBranch {
                    layer.stroke(branch, with: .color(Color.cyan.opacity(0.65 * alpha)), lineWidth: 1.6)
                    layer.stroke(branch, with: .color(Color.white.opacity(0.85 * alpha)), lineWidth: 0.8)
                }
            }
        }
    }

    // MARK: - 💦 疯狂搬砖（极速流线 + 轮廓残影回声）

    private static func drawHardWorkBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        contour: PetSilhouetteContour,
        facingLeft: Bool
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let power = CGFloat(engine.intensity)
        guard power > 0.15 else { return }

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            // 高手速时沿真实宠物轮廓向左右两侧投射半透明青蓝残影分身
            if power > 0.55 {
                let echoAlpha = Double((power - 0.55) / 0.45) * 0.36
                for side in [-1.0, 1.0] {
                    let shift = CGFloat(side * (8 + 8 * sin(t * 30))) * power
                    var sil = Path()
                    let n = PetSilhouetteContour.binCount
                    for k in 0..<n {
                        let p = contour.point(atBin: k, facingLeft: facingLeft, extraRadius: 0.01)
                        let pt = CGPoint(x: cx + shift + p.x * petSize, y: cy + p.y * petSize)
                        if k == 0 { sil.move(to: pt) } else { sil.addLine(to: pt) }
                    }
                    sil.closeSubpath()
                    layer.stroke(sil, with: .color(Color.cyan.opacity(echoAlpha)), lineWidth: 2.0)
                }
            }

            // 漫画感动感速度流线
            let lines = Int(4 + power * 8)
            for i in 0..<lines {
                let seed = Double(i) * 2.3
                let progress = (t * (2.5 + Double(power) * 3.0) + seed).truncatingRemainder(dividingBy: 1.0)
                let side: CGFloat = (i % 2 == 0) ? -1 : 1
                let x = cx + side * petSize * (0.34 + 0.22 * CGFloat((i * 7) % 5) / 5.0)
                let yStart = cy + petSize * 0.35 - CGFloat(progress) * petSize * 0.85
                let len = petSize * (0.10 + 0.16 * power)
                var line = Path()
                line.move(to: CGPoint(x: x, y: yStart))
                line.addLine(to: CGPoint(x: x, y: yStart - len))
                let fade = sin(progress * .pi)
                layer.stroke(line, with: .color(Color.cyan.opacity(Double(0.45 * power) * fade)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
        }
    }

    // MARK: - 🎹 律动音符（霓虹流光频谱 + 镜面倒影）

    private static func drawMusicBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let cx = size.width / 2
        let baseY = size.height / 2 + petSize * 0.38
        let power = CGFloat(engine.intensity)
        guard power > 0.02 else { return }

        let bars = 15
        let totalW = petSize * 0.96
        let gap: CGFloat = 3.0
        let barW = (totalW - CGFloat(bars - 1) * gap) / CGFloat(bars)
        let startX = cx - totalW / 2
        let palette: [Color] = [
            Color(red: 1.0, green: 0.32, blue: 0.68),
            Color(red: 0.75, green: 0.36, blue: 1.0),
            Color(red: 0.36, green: 0.56, blue: 1.0),
            Color(red: 0.18, green: 0.90, blue: 0.96),
            Color(red: 0.30, green: 0.95, blue: 0.62),
            Color(red: 1.0, green: 0.80, blue: 0.22)
        ]

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            for i in 0..<bars {
                let centerBias = 1.0 - abs(CGFloat(i) / CGFloat(bars - 1) - 0.5) * 0.85
                let wave = 0.32 + 0.68 * CGFloat(abs(sin(t * (6.2 + Double(i % 5) * 1.5) + Double(i) * 0.65)))
                let bh = max(4, petSize * 0.38 * power * wave * centerBias)
                let bx = startX + CGFloat(i) * (barW + gap)
                let col = palette[i % palette.count]

                let barRect = CGRect(x: bx, y: baseY - bh, width: barW, height: bh)
                layer.fill(
                    Path(roundedRect: barRect, cornerRadius: barW / 2),
                    with: .linearGradient(
                        Gradient(colors: [col.opacity(0.95), col.opacity(0.45)]),
                        startPoint: CGPoint(x: bx, y: baseY - bh),
                        endPoint: CGPoint(x: bx, y: baseY)
                    )
                )

                // 镜面柔和倒影
                let refH = bh * 0.36
                let refRect = CGRect(x: bx, y: baseY + 2, width: barW, height: refH)
                layer.fill(
                    Path(roundedRect: refRect, cornerRadius: barW / 2),
                    with: .linearGradient(
                        Gradient(colors: [col.opacity(0.28), Color.clear]),
                        startPoint: CGPoint(x: bx, y: baseY + 2),
                        endPoint: CGPoint(x: bx, y: baseY + 2 + refH)
                    )
                )
            }
        }
    }

    // MARK: - 🌸 樱花星尘（前后 3D 环绕星轨 + 矢量缺口樱花瓣）

    private static func drawSakuraLayer(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine,
        isFront: Bool
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let power = CGFloat(engine.intensity)

        // 1. 3D 倾斜环绕星尘光点（sin(ang) < 0 在宠物后方，sin(ang) >= 0 在宠物前方）
        if power > 0.04 {
            ctx.drawLayer { layer in
                layer.blendMode = .plusLighter
                let orbitCount = Int(6 + round(power * 10))
                let speed = 1.5 + Double(power) * 2.6
                for i in 0..<orbitCount {
                    let ang = t * speed + Double(i) * (2.0 * .pi / Double(orbitCount))
                    let inFrontHalf = sin(ang) >= 0
                    guard inFrontHalf == isFront else { continue }

                    let rx = petSize * (0.44 + 0.10 * power)
                    let ry = petSize * 0.18
                    let tilt: CGFloat = -0.24
                    let ox = CGFloat(cos(ang)) * rx
                    let oy = CGFloat(sin(ang)) * ry
                    let px = cx + ox
                    let py = cy + oy + ox * tilt

                    let starR: CGFloat = (2.8 + 2.4 * power) * (inFrontHalf ? 1.1 : 0.85)
                    let col = (i % 2 == 0)
                        ? Color(red: 1.0, green: 0.58, blue: 0.78)
                        : Color(red: 1.0, green: 0.90, blue: 0.52)
                    drawFourPointStar(layer: &layer, x: px, y: py, radius: starR * 1.8, color: col.opacity(0.75))
                }
            }
        }

        // 2. 3D 翻飞矢量樱花瓣与星芒粒子
        for petal in engine.field.petals where petal.isFront == isFront {
            let p = min(1.0, max(0.0, petal.age / max(0.05, petal.life)))
            let alpha = min(1.0, p / 0.15) * (1.0 - pow(p, 1.6))
            guard alpha > 0.03 else { continue }

            let px = cx + petal.x * petSize
            let py = cy + petal.y * petSize
            let sz = petal.size * petSize

            if petal.isStar {
                ctx.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    drawFourPointStar(
                        layer: &layer,
                        x: px,
                        y: py,
                        radius: sz * 0.95,
                        color: Color(red: 1.0, green: 0.92, blue: 0.62).opacity(alpha)
                    )
                }
            } else {
                ctx.drawLayer { layer in
                    layer.translateBy(x: px, y: py)
                    layer.rotate(by: .radians(petal.spin))
                    let flipScale = max(0.28, CGFloat(abs(cos(petal.age * 4.2 + petal.tumble))))
                    layer.scaleBy(x: flipScale, y: 1.0)

                    // 真实带顶端微缺口的心形樱花单瓣矢量曲线
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: sz * 0.5))
                    path.addCurve(
                        to: CGPoint(x: -sz * 0.14, y: -sz * 0.48),
                        control1: CGPoint(x: -sz * 0.52, y: sz * 0.18),
                        control2: CGPoint(x: -sz * 0.44, y: -sz * 0.34)
                    )
                    path.addLine(to: CGPoint(x: 0, y: -sz * 0.34)) // 樱花瓣顶端标志性小缺口
                    path.addLine(to: CGPoint(x: sz * 0.14, y: -sz * 0.48))
                    path.addCurve(
                        to: CGPoint(x: 0, y: sz * 0.5),
                        control1: CGPoint(x: sz * 0.44, y: -sz * 0.34),
                        control2: CGPoint(x: sz * 0.52, y: sz * 0.18)
                    )
                    path.closeSubpath()

                    layer.fill(
                        path,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 1.0, green: 0.86, blue: 0.92).opacity(alpha),
                                Color(red: 1.0, green: 0.56, blue: 0.74).opacity(alpha)
                            ]),
                            startPoint: CGPoint(x: 0, y: -sz * 0.5),
                            endPoint: CGPoint(x: 0, y: sz * 0.5)
                        )
                    )
                }
            }
        }
    }

    private static func drawFourPointStar(layer: inout GraphicsContext, x: CGFloat, y: CGFloat, radius: CGFloat, color: Color) {
        var star = Path()
        let inner = radius * 0.24
        star.move(to: CGPoint(x: x, y: y - radius))
        star.addQuadCurve(to: CGPoint(x: x + radius, y: y), control: CGPoint(x: x + inner, y: y - inner))
        star.addQuadCurve(to: CGPoint(x: x, y: y + radius), control: CGPoint(x: x + inner, y: y + inner))
        star.addQuadCurve(to: CGPoint(x: x - radius, y: y), control: CGPoint(x: x - inner, y: y + inner))
        star.addQuadCurve(to: CGPoint(x: x, y: y - radius), control: CGPoint(x: x - inner, y: y - inner))
        star.closeSubpath()
        layer.fill(star, with: .color(color))
    }

    // MARK: - 🫧 魔法炼丹（透视双环旋转符文阵 + 虹彩高光气泡）

    private static func drawAlchemyBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        let baseY = cy + petSize * 0.36
        let power = CGFloat(engine.intensity)

        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter

            if power > 0.03 {
                let alpha = Double(min(1.0, 0.32 + 0.65 * power))
                let rx = petSize * (0.42 + 0.14 * power)
                let ry = rx * 0.32

                // 底部青碧色魔法辉光
                layer.fill(
                    Path(ellipseIn: CGRect(x: cx - rx * 1.2, y: baseY - ry * 1.4, width: rx * 2.4, height: ry * 2.8)),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.teal.opacity(0.28 * alpha),
                            Color.purple.opacity(0.10 * alpha),
                            Color.clear
                        ]),
                        center: CGPoint(x: cx, y: baseY),
                        startRadius: 4,
                        endRadius: rx * 1.2
                    )
                )

                // 外圈顺时针符文环 + 内圈逆时针星芒几何阵
                let outerRect = CGRect(x: cx - rx, y: baseY - ry, width: rx * 2, height: ry * 2)
                let innerRect = CGRect(x: cx - rx * 0.72, y: baseY - ry * 0.72, width: rx * 1.44, height: ry * 1.44)
                layer.stroke(Path(ellipseIn: outerRect), with: .color(Color.cyan.opacity(0.75 * alpha)), lineWidth: 1.8)
                layer.stroke(Path(ellipseIn: innerRect), with: .color(Color.mint.opacity(0.55 * alpha)), style: StrokeStyle(lineWidth: 1.3, dash: [6, 4]))

                // 透视旋转六芒几何连线
                for tri in 0..<2 {
                    var poly = Path()
                    for v in 0..<3 {
                        let ang = t * (tri == 0 ? 1.1 : -1.1) + Double(tri) * (.pi / 3.0) + Double(v) * (2.0 * .pi / 3.0)
                        let px = cx + CGFloat(cos(ang)) * rx * 0.85
                        let py = baseY + CGFloat(sin(ang)) * ry * 0.85
                        if v == 0 { poly.move(to: CGPoint(x: px, y: py)) }
                        else { poly.addLine(to: CGPoint(x: px, y: py)) }
                    }
                    poly.closeSubpath()
                    layer.stroke(poly, with: .color(Color(red: 0.45, green: 0.95, blue: 0.90).opacity(0.50 * alpha)), lineWidth: 1.2)
                }
            }

            for b in engine.field.bubbles where !b.isFront {
                drawIridescentBubble(layer: &layer, cx: cx, cy: cy, petSize: petSize, bubble: b)
            }
        }
    }

    private static func drawAlchemyForeground(
        ctx: inout GraphicsContext,
        size: CGSize,
        petSize: CGFloat,
        t: TimeInterval,
        engine: PetVFXEngine
    ) {
        let cx = size.width / 2
        let cy = size.height / 2
        ctx.drawLayer { layer in
            layer.blendMode = .plusLighter
            for b in engine.field.bubbles where b.isFront {
                drawIridescentBubble(layer: &layer, cx: cx, cy: cy, petSize: petSize, bubble: b)
            }
        }
    }

    private static func drawIridescentBubble(
        layer: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        petSize: CGFloat,
        bubble: ArcaneBubbleParticle
    ) {
        let p = min(1.0, max(0.0, bubble.age / max(0.05, bubble.life)))
        let alpha = min(1.0, p / 0.15) * (1.0 - pow(p, 1.8))
        guard alpha > 0.03 else { return }

        let x = cx + bubble.x * petSize
        let y = cy + bubble.y * petSize
        let r = max(2.5, bubble.radius * petSize)
        let hues: [Color] = [.cyan, .mint, Color(red: 0.72, green: 0.48, blue: 1.0), Color(red: 1.0, green: 0.55, blue: 0.85), .teal]
        let tint = hues[bubble.hueIndex % hues.count]

        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
        layer.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [Color.clear, tint.opacity(0.28 * alpha), tint.opacity(0.65 * alpha)]),
                center: CGPoint(x: x, y: y),
                startRadius: r * 0.2,
                endRadius: r
            )
        )
        layer.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(0.85 * alpha)), lineWidth: 1.2)

        // 左上角晶莹月牙反光高光点
        let specR = r * 0.26
        let specRect = CGRect(x: x - r * 0.52, y: y - r * 0.52, width: specR * 1.4, height: specR)
        layer.fill(Path(ellipseIn: specRect), with: .color(Color.white.opacity(0.85 * alpha)))
    }

    // MARK: - 🎊 庆典物理礼花雨

    static func drawConfetti(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval, engine: PetVFXEngine) {
        let dt = max(0, t - engine.confettiBornAt)
        let cx = size.width / 2
        let cy = size.height / 2
        let gravity: CGFloat = 210
        let fade = dt < 1.9 ? 1.0 : max(0, 1.0 - (dt - 1.9) / 0.8)

        for piece in engine.confettiPieces {
            let tt = CGFloat(dt)
            let x = cx + piece.startX + piece.vx * tt * 0.65
            let y = cy - 20 + piece.vy * tt + 0.5 * gravity * tt * tt
            ctx.drawLayer { layer in
                layer.translateBy(x: x, y: y)
                layer.rotate(by: .radians(piece.spin * dt))
                let flip = max(0.25, CGFloat(abs(cos(piece.spin * dt * 1.3))))
                layer.scaleBy(x: flip, y: 1.0)
                let rect = CGRect(x: -piece.width / 2, y: -piece.height / 2, width: piece.width, height: piece.height)
                layer.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(piece.color.opacity(fade)))
            }
        }
    }
}
