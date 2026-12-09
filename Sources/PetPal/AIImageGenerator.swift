import Foundation
import CoreGraphics
import ImageIO
#if canImport(ImagePlayground)
import ImagePlayground
#endif

/// AI 生图服务
enum AIProvider: String, CaseIterable, Identifiable {
    case apple, zhipu, siliconflow, openai, gemini
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .apple: return L("ai.provider.apple")
        case .zhipu: return L("ai.provider.zhipu")
        case .siliconflow: return L("ai.provider.siliconflow")
        case .openai: return "OpenAI"
        case .gemini: return "Google Gemini"
        }
    }

    /// 申请 API Key 的官方控制台网址（使用稳定入口，避免深层子路由改版导致 404）
    var keyURL: URL? {
        switch self {
        case .apple: return nil
        case .zhipu: return URL(string: "https://open.bigmodel.cn/")
        case .siliconflow: return URL(string: "https://cloud.siliconflow.cn/")
        case .openai: return URL(string: "https://platform.openai.com/api-keys")
        case .gemini: return URL(string: "https://aistudio.google.com/app/apikey")
        }
    }

    var needsKey: Bool { self != .apple }
    var hasKey: Bool { !needsKey || !Keychain.get(rawValue).isEmpty }
}

/// 画风分类
enum PetArtStyleCategory: String, CaseIterable, Identifiable {
    case all, anime2D, craft3D, pixelRetro, artistic, special
    var id: String { rawValue }
    var title: String { L("ai.styleCat.\(rawValue)") }
}

/// 宠物画风预设（24 种多元风格 + 自定义画风）
enum PetArtStyle: String, CaseIterable, Identifiable {
    // 卡通与二次元
    case cartoon, chibi, ghibli, sticker, flatVector, comic, doodle
    // 立体潮玩与手作
    case clay3D, blindBox, pixar3D, plushToy, woolFelt, crystal, origami, legoVoxel
    // 像素与复古游戏
    case pixel, tamagotchi
    // 艺术绘本与国风
    case watercolor, inkWash, crayon, oilImpasto, sketch
    // 奇幻科幻与自定义
    case cyberpunk, custom

    var id: String { rawValue }

    var title: String { L("ai.style.\(rawValue)") }

    var icon: String {
        switch self {
        case .cartoon: return "🎨"
        case .chibi: return "✨"
        case .ghibli: return "🌿"
        case .sticker: return "🏷️"
        case .flatVector: return "🟦"
        case .comic: return "💥"
        case .doodle: return "✏️"
        case .clay3D: return "🧸"
        case .blindBox: return "🎁"
        case .pixar3D: return "🎬"
        case .plushToy: return "🧶"
        case .woolFelt: return "🐑"
        case .crystal: return "💎"
        case .origami: return "📄"
        case .legoVoxel: return "🧱"
        case .pixel: return "👾"
        case .tamagotchi: return "📟"
        case .watercolor: return "💧"
        case .inkWash: return "🖌️"
        case .crayon: return "🖍️"
        case .oilImpasto: return "🖼️"
        case .sketch: return "📝"
        case .cyberpunk: return "🤖"
        case .custom: return "🎯"
        }
    }

    var category: PetArtStyleCategory {
        switch self {
        case .cartoon, .chibi, .ghibli, .sticker, .flatVector, .comic, .doodle:
            return .anime2D
        case .clay3D, .blindBox, .pixar3D, .plushToy, .woolFelt, .crystal, .origami, .legoVoxel:
            return .craft3D
        case .pixel, .tamagotchi:
            return .pixelRetro
        case .watercolor, .inkWash, .crayon, .oilImpasto, .sketch:
            return .artistic
        case .cyberpunk, .custom:
            return .special
        }
    }

    var prompt: String {
        switch self {
        case .cartoon:
            return "cute kawaii 2D cartoon, bold clean outlines, soft cheerful flat colors"
        case .chibi:
            return "Japanese anime chibi character, 2-head-tall proportions, big sparkling eyes, soft cel shading, pastel palette"
        case .ghibli:
            return "healing Japanese hand-drawn animation style inspired by whimsical storybook anime, warm gentle lighting, expressive cozy linework"
        case .sticker:
            return "glossy die-cut vinyl emoji sticker, thick clean white border, vibrant saturated colors"
        case .flatVector:
            return "modern minimalist flat vector illustration, geometric shapes, clean crisp edges, harmonious designer palette"
        case .comic:
            return "vibrant pop-art comic illustration, expressive halftone accents, dynamic ink outlines"
        case .doodle:
            return "charming minimal hand-drawn ink doodle, simple playful monoline strokes with subtle spot color accents"
        case .clay3D:
            return "3D handmade polymer clay miniature, soft matte clay texture, rounded forms, gentle studio lighting"
        case .blindBox:
            return "designer collectible blind-box vinyl art toy figurine (Pop Mart aesthetic), smooth matte & glossy PVC finish, soft studio rim light"
        case .pixar3D:
            return "high-end 3D animated movie character render, ultra-soft fluffy fur detail, expressive eyes, warm cinematic lighting"
        case .plushToy:
            return "adorable stitched stuffed plush toy doll, soft fuzzy fabric texture, tiny embroidery details, cozy studio photo look"
        case .woolFelt:
            return "handmade needle-felted wool craft doll, fluffy fuzzy wool fibers, warm tactile miniature photography"
        case .crystal:
            return "translucent pastel crystal glass figurine, subtle subsurface scattering, sparkling caustic highlights"
        case .origami:
            return "cute 3D folded origami papercraft miniature, crisp textured colored paper folds, soft lighting"
        case .legoVoxel:
            return "cute 3D voxel / interlocking toy brick model, glossy plastic blocks, playful miniature build"
        case .pixel:
            return "16-bit retro RPG pixel art game sprite, crisp clean pixel clusters, charming limited palette"
        case .tamagotchi:
            return "nostalgic 90s virtual pet Tamagotchi retro dot-matrix pixel icon, cute low-res chunky pixels"
        case .watercolor:
            return "delicate hand-painted watercolor storybook illustration, soft pigment blooms, textured cold-press paper feel"
        case .inkWash:
            return "traditional Chinese ink wash and fine gongbi brush painting, graceful ink gradients, subtle mineral colors"
        case .crayon:
            return "whimsical children's picture book illustration drawn with wax crayons and oil pastels, warm textured strokes"
        case .oilImpasto:
            return "rich expressive impasto oil painting, visible creamy brushstrokes, warm painterly lighting"
        case .sketch:
            return "hand-drawn colored pencil and graphite sketch, delicate hatching lines, soft warm tint"
        case .cyberpunk:
            return "cute futuristic chibi mecha robot pet, sleek glossy armor panels, glowing neon cyan & pink accents"
        case .custom:
            return "cute charming character design, clean edges"
        }
    }

    #if canImport(ImagePlayground)
    @available(macOS 15.4, *)
    var appleStyle: ImagePlaygroundStyle {
        switch self {
        case .cartoon, .clay3D, .blindBox, .pixar3D, .plushToy, .woolFelt, .crystal, .origami, .legoVoxel, .cyberpunk:
            return .animation
        case .sticker:
            return .emoji
        case .sketch, .doodle, .crayon:
            return .sketch
        case .pixel, .tamagotchi, .chibi, .ghibli, .flatVector, .comic, .watercolor, .inkWash, .oilImpasto, .custom:
            return .illustration
        }
    }
    #endif
}

enum AIError: LocalizedError {
    case missingKey(AIProvider)
    case appleUnavailable
    case unsupportedLanguage
    case server(String)
    case noImage

    var errorDescription: String? {
        switch self {
        case .missingKey(let p): return L("ai.err.missingKey", p.displayName)
        case .appleUnavailable: return L("ai.err.appleUnavailable")
        case .unsupportedLanguage: return L("ai.err.language")
        case .server(let msg): return L("ai.err.server", msg)
        case .noImage: return L("ai.err.noImage")
        }
    }
}

enum AIImageGenerator {
    static let providerKey = "aiProvider"
    static let openAIModelKey = "openAIModel"
    static let openAIBaseKey = "openAIBaseURL"
    static let geminiModelKey = "geminiModel"
    static let zhipuModelKey = "zhipuModel"
    static let siliconModelKey = "siliconflowModel"

    static let defaultOpenAIModel = "gpt-image-1"
    static let defaultOpenAIBase = "https://api.openai.com/v1"
    static let defaultGeminiModel = "gemini-2.5-flash-image"
    static let defaultZhipuModel = "cogview-3-flash"
    static let defaultSiliconModel = "Kwai-Kolors/Kolors"

    static func registerDefaults() {
        // 中国大陆地区默认使用免费的国内模型
        let inChina = Locale.current.region?.identifier == "CN"
        UserDefaults.standard.register(defaults: [
            providerKey: inChina ? AIProvider.zhipu.rawValue : AIProvider.apple.rawValue,
            openAIModelKey: defaultOpenAIModel,
            openAIBaseKey: defaultOpenAIBase,
            geminiModelKey: defaultGeminiModel,
            zhipuModelKey: defaultZhipuModel,
            siliconModelKey: defaultSiliconModel,
        ])
    }

    static var appleAvailable: Bool {
        #if canImport(ImagePlayground)
        if #available(macOS 15.4, *) { return true }
        #endif
        return false
    }

    /// 把用户的描述包装成适合「桌面宠物」的提示词
    static func buildPrompt(_ description: String, style: PetArtStyle, customStyle: String = "") -> String {
        let trimmedCustom = customStyle.trimmingCharacters(in: .whitespacesAndNewlines)
        let styleDesc: String
        if style == .custom, !trimmedCustom.isEmpty {
            styleDesc = trimmedCustom
        } else if !trimmedCustom.isEmpty {
            styleDesc = "\(style.prompt), \(trimmedCustom)"
        } else {
            styleDesc = style.prompt
        }
        return """
        Design ONE cute desktop pet character: \(description).
        Art style: \(styleDesc).
        Full body, centered, facing the viewer, friendly expression, the whole character visible with some margin around it.
        Plain solid white background, no scenery, no text, no watermark, no ground shadow.
        """
    }

    static func generate(description: String, style: PetArtStyle, customStyle: String = "", provider: AIProvider) async throws -> CGImage {
        let fullPrompt = buildPrompt(description, style: style, customStyle: customStyle)
        switch provider {
        case .apple:
            let appleDesc = customStyle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? description : "\(description), \(customStyle)"
            return try await generateApple(appleDesc, style: style)
        case .openai: return try await generateOpenAI(fullPrompt)
        case .gemini: return try await generateGemini(fullPrompt)
        case .zhipu: return try await generateZhipu(fullPrompt)
        case .siliconflow: return try await generateSiliconFlow(fullPrompt)
        }
    }

    // MARK: 智谱 CogView（免费模型 cogview-3-flash）
    private static func generateZhipu(_ prompt: String) async throws -> CGImage {
        let key = Keychain.get(AIProvider.zhipu.rawValue)
        guard !key.isEmpty else { throw AIError.missingKey(.zhipu) }
        let model = UserDefaults.standard.string(forKey: zhipuModelKey) ?? defaultZhipuModel
        let url = URL(string: "https://open.bigmodel.cn/api/paas/v4/images/generations")!
        let body: [String: Any] = ["model": model, "prompt": prompt, "size": "1024x1024"]
        let json = try await send(jsonRequest(url, key: key, body: body))
        return try await firstImage(in: json)
    }

    // MARK: 硅基流动（免费模型 Kwai-Kolors/Kolors）
    private static func generateSiliconFlow(_ prompt: String) async throws -> CGImage {
        let key = Keychain.get(AIProvider.siliconflow.rawValue)
        guard !key.isEmpty else { throw AIError.missingKey(.siliconflow) }
        let model = UserDefaults.standard.string(forKey: siliconModelKey) ?? defaultSiliconModel
        let url = URL(string: "https://api.siliconflow.cn/v1/images/generations")!
        let body: [String: Any] = [
            "model": model,
            "prompt": prompt,
            "negative_prompt": "text, watermark, multiple characters, scenery, busy background, cropped body",
            "image_size": "1024x1024",
            "batch_size": 1,
            "num_inference_steps": 25,
            "guidance_scale": 7.5,
        ]
        let json = try await send(jsonRequest(url, key: key, body: body))
        return try await firstImage(in: json)
    }

    private static func jsonRequest(_ url: URL, key: String, body: [String: Any]) throws -> URLRequest {
        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    /// 兼容 {"data":[{url|b64_json}]} 与 {"images":[{url}]} 两种返回格式
    private static func firstImage(in json: [String: Any]) async throws -> CGImage {
        let items = (json["data"] as? [[String: Any]]) ?? (json["images"] as? [[String: Any]]) ?? []
        guard let first = items.first else { throw AIError.noImage }
        if let b64 = first["b64_json"] as? String, let data = Data(base64Encoded: b64) {
            return try decode(data)
        }
        if let s = first["url"] as? String, let u = URL(string: s) {
            let (data, _) = try await URLSession.shared.data(from: u)
            return try decode(data)
        }
        throw AIError.noImage
    }

    // MARK: Apple Image Playground（本地、免费）
    private static func generateApple(_ description: String, style: PetArtStyle) async throws -> CGImage {
        #if canImport(ImagePlayground)
        if #available(macOS 15.4, *) {
            do {
                let creator = try await ImageCreator()
                let wanted = style.appleStyle
                let chosen = creator.availableStyles.contains(wanted) ? wanted
                    : (creator.availableStyles.first ?? .animation)
                let concepts: [ImagePlaygroundConcept] = [.text("\(description), cute pet character, full body")]
                for try await image in creator.images(for: concepts, style: chosen, limit: 1) {
                    return image.cgImage
                }
                throw AIError.noImage
            } catch let e as ImageCreator.Error {
                switch e {
                case .unsupportedLanguage: throw AIError.unsupportedLanguage
                case .notSupported, .unavailable: throw AIError.appleUnavailable
                default: throw AIError.server(String(describing: e))
                }
            }
        }
        #endif
        throw AIError.appleUnavailable
    }

    // MARK: OpenAI（或任何兼容 OpenAI 的服务）
    private static func generateOpenAI(_ prompt: String) async throws -> CGImage {
        let key = Keychain.get(AIProvider.openai.rawValue)
        guard !key.isEmpty else { throw AIError.missingKey(.openai) }
        let d = UserDefaults.standard
        let model = d.string(forKey: openAIModelKey) ?? defaultOpenAIModel
        var base = d.string(forKey: openAIBaseKey) ?? defaultOpenAIBase
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + "/images/generations") else { throw AIError.server("Invalid URL") }

        var body: [String: Any] = ["model": model, "prompt": prompt, "n": 1, "size": "1024x1024"]
        if model.hasPrefix("gpt-image") {
            body["background"] = "transparent"   // 直接输出透明背景
            body["output_format"] = "png"
        } else {
            body["response_format"] = "b64_json"
        }

        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let json = try await send(req)
        guard let first = (json["data"] as? [[String: Any]])?.first else { throw AIError.noImage }
        if let b64 = first["b64_json"] as? String, let data = Data(base64Encoded: b64) {
            return try decode(data)
        }
        if let s = first["url"] as? String, let u = URL(string: s) {
            let (data, _) = try await URLSession.shared.data(from: u)
            return try decode(data)
        }
        throw AIError.noImage
    }

    // MARK: Google Gemini
    private static func generateGemini(_ prompt: String) async throws -> CGImage {
        let key = Keychain.get(AIProvider.gemini.rawValue)
        guard !key.isEmpty else { throw AIError.missingKey(.gemini) }
        let model = UserDefaults.standard.string(forKey: geminiModelKey) ?? defaultGeminiModel
        let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
        guard let url = URL(string: urlString) else { throw AIError.server("Invalid model") }

        let body: [String: Any] = [
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": [
                "responseModalities": ["TEXT", "IMAGE"],
                "imageConfig": ["aspectRatio": "1:1"],
            ],
        ]
        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let json = try await send(req)
        let candidates = json["candidates"] as? [[String: Any]] ?? []
        for c in candidates {
            let parts = (c["content"] as? [String: Any])?["parts"] as? [[String: Any]] ?? []
            for p in parts {
                let inline = (p["inlineData"] ?? p["inline_data"]) as? [String: Any]
                if let b64 = inline?["data"] as? String, let data = Data(base64Encoded: b64) {
                    return try decode(data)
                }
            }
        }
        if let reason = (json["promptFeedback"] as? [String: Any])?["blockReason"] as? String {
            throw AIError.server(reason)
        }
        throw AIError.noImage
    }

    // MARK: 工具
    private static func send(_ req: URLRequest) async throws -> [String: Any] {
        let data: Data, resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw AIError.server(error.localizedDescription)
        }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let msg = (json["error"] as? [String: Any])?["message"] as? String
                ?? json["message"] as? String
                ?? String(data: data, encoding: .utf8)?.prefix(300).description ?? "HTTP \(http.statusCode)"
            throw AIError.server(msg)
        }
        return json
    }

    private static func decode(_ data: Data) throws -> CGImage {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { throw AIError.noImage }
        return img
    }
}
