import AppKit
import Foundation
import SwiftUI

// MARK: - 大模型对话与目标拆解服务（复用已配置的智谱/硅基流动/OpenAI/Gemini Key）

enum AIChatProvider: String, CaseIterable, Identifiable {
    case zhipu, siliconflow, openai, gemini
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .zhipu: return L("aichat.provider.zhipu")
        case .siliconflow: return L("aichat.provider.siliconflow")
        case .openai: return "OpenAI"
        case .gemini: return "Google Gemini"
        }
    }

    var hasKey: Bool { !Keychain.get(rawValue).isEmpty }

    var defaultModel: String {
        switch self {
        case .zhipu: return "glm-4-flash"
        case .siliconflow: return "Qwen/Qwen2.5-7B-Instruct"
        case .openai: return "gpt-4o-mini"
        case .gemini: return "gemini-2.5-flash"
        }
    }

    var modelSettingKey: String { "chatModel_\(rawValue)" }

    var currentModel: String {
        let saved = UserDefaults.standard.string(forKey: modelSettingKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return saved.isEmpty ? defaultModel : saved
    }
}

struct ChatTurn: Identifiable, Equatable {
    let id = UUID()
    let isUser: Bool
    let text: String
}

// MARK: - AI 生成的目标拆解草稿结构

struct DraftMilestone: Identifiable {
    let id = UUID()
    var include = true
    var title: String
    var offsetDays: Int
}

struct DraftRecurring: Identifiable {
    let id = UUID()
    var include = true
    var title: String
    var rule: RecurrenceRule
    var durationMinutes: Int
    var urgency: TaskUrgency
}

struct DraftStarterTask: Identifiable {
    let id = UUID()
    var include = true
    var title: String
    var doToday: Bool
    var urgency: TaskUrgency
}

struct AIGoalDraft {
    var title: String
    var why: String
    var durationMonths: Int
    var milestones: [DraftMilestone]
    var recurrings: [DraftRecurring]
    var starterTasks: [DraftStarterTask]
}

/// 跨页面跳转时携带的预填目标（例如从某张长期目标卡片点「AI 拆解」跳过来）
final class AIAssistantBridge: ObservableObject {
    static let shared = AIAssistantBridge()
    @Published var targetGoalID: UUID? = nil
    @Published var prefillPrompt: String = ""
    @Published var mode: String = "planner" // "planner" | "chat"

    func openForGoal(_ goal: Goal) {
        targetGoalID = goal.id
        let whyPart = goal.why.trimmingCharacters(in: .whitespacesAndNewlines)
        prefillPrompt = whyPart.isEmpty ? goal.title : "\(goal.title)（背景/初衷：\(whyPart)）"
        mode = "planner"
        PanelState.shared.tab = .aiAssistant
    }
}

enum AIChatClient {
    static let providerKey = "aiChatProvider"

    static func registerDefaults() {
        let inChina = Locale.current.region?.identifier == "CN"
        UserDefaults.standard.register(defaults: [
            providerKey: (inChina ? AIChatProvider.zhipu : AIChatProvider.openai).rawValue,
        ])
    }

    static func activeProvider() -> AIChatProvider {
        let raw = UserDefaults.standard.string(forKey: providerKey) ?? ""
        if let chosen = AIChatProvider(rawValue: raw), chosen.hasKey {
            return chosen
        }
        if let firstWithKey = AIChatProvider.allCases.first(where: \.hasKey) {
            return firstWithKey
        }
        return AIChatProvider(rawValue: raw) ?? .zhipu
    }

    static func complete(messages: [[String: String]], provider: AIChatProvider) async throws -> String {
        let key = Keychain.get(provider.rawValue)
        guard !key.isEmpty else {
            throw NSError(domain: "PetPalAI", code: 401,
                          userInfo: [NSLocalizedDescriptionKey: L("ai.err.missingKey", provider.displayName)])
        }
        let model = provider.currentModel

        switch provider {
        case .zhipu:
            let url = URL(string: "https://open.bigmodel.cn/api/paas/v4/chat/completions")!
            return try await sendOpenAICompatible(url: url, key: key, model: model, messages: messages)

        case .siliconflow:
            let url = URL(string: "https://api.siliconflow.com/v1/chat/completions")!
            return try await sendOpenAICompatible(url: url, key: key, model: model, messages: messages)

        case .openai:
            var base = UserDefaults.standard.string(forKey: AIImageGenerator.openAIBaseKey) ?? AIImageGenerator.defaultOpenAIBase
            while base.hasSuffix("/") { base.removeLast() }
            guard let url = URL(string: base + "/chat/completions") else {
                throw NSError(domain: "PetPalAI", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid Base URL"])
            }
            return try await sendOpenAICompatible(url: url, key: key, model: model, messages: messages)

        case .gemini:
            return try await sendGemini(key: key, model: model, messages: messages)
        }
    }

    private static func sendOpenAICompatible(url: URL, key: String, model: String, messages: [[String: String]]) async throws -> String {
        var req = URLRequest(url: url, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "model": model,
            "messages": messages,
            "temperature": 0.6,
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let msg = (json["error"] as? [String: Any])?["message"] as? String
                ?? json["message"] as? String
                ?? String(data: data, encoding: .utf8)?.prefix(260).description
                ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "PetPalAI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        guard let choices = json["choices"] as? [[String: Any]],
              let msg = choices.first?["message"] as? [String: Any],
              let content = msg["content"] as? String else {
            throw NSError(domain: "PetPalAI", code: 500, userInfo: [NSLocalizedDescriptionKey: L("aichat.err.empty")])
        }
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func sendGemini(key: String, model: String, messages: [[String: String]]) async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent") else {
            throw NSError(domain: "PetPalAI", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid Gemini model"])
        }
        var sysText = ""
        var contents: [[String: Any]] = []
        for m in messages {
            let role = m["role"] ?? "user"
            let content = m["content"] ?? ""
            if role == "system" {
                sysText += (sysText.isEmpty ? "" : "\n") + content
            } else {
                contents.append([
                    "role": role == "assistant" ? "model" : "user",
                    "parts": [["text": content]],
                ])
            }
        }
        var body: [String: Any] = ["contents": contents]
        if !sysText.isEmpty {
            body["systemInstruction"] = ["parts": [["text": sysText]]]
        }

        var req = URLRequest(url: url, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let msg = (json["error"] as? [String: Any])?["message"] as? String ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "PetPalAI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        let candidates = json["candidates"] as? [[String: Any]] ?? []
        let parts = (candidates.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]] ?? []
        let text = parts.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else {
            throw NSError(domain: "PetPalAI", code: 500, userInfo: [NSLocalizedDescriptionKey: L("aichat.err.empty")])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: 目标制定与结构化拆解
    static func generateGoalBlueprint(wish: String, months: Int, provider: AIChatProvider) async throws -> AIGoalDraft {
        let langName: String = {
            switch L10n.current {
            case .zhHans: return "Simplified Chinese (简体中文)"
            case .zhHant: return "Traditional Chinese (繁體中文)"
            case .ja: return "Japanese (日本語)"
            default: return "English"
            }
        }()
        let totalDays = max(14, months * 30)

        let systemPrompt = """
        You are an expert personal goal architect inside a desktop pet planner app.
        Break the user's goal/wish into a concrete, realistic, encouraging plan over ~\(months) month(s) (\(totalDays) days).
        Write ALL titles and text in \(langName).
        Return ONLY valid JSON (no markdown commentary outside JSON) with this exact schema:
        {
          "title": "concise inspiring goal title",
          "why": "1-2 warm sentences on why this matters & core strategy",
          "milestones": [
            {"title": "phase milestone", "offsetDays": 30}
          ],
          "recurring": [
            {
              "title": "specific repeatable habit",
              "kind": "daily | weekdays | weekends | weekly | everyNDays",
              "weekdays": [1,3,5],
              "interval": 2,
              "durationMinutes": 30,
              "urgency": "high | medium | normal"
            }
          ],
          "starterTasks": [
            {"title": "concrete first action to do today or this week", "doToday": true, "urgency": "critical | high | normal"}
          ]
        }
        Guidelines:
        - 3 to 5 milestones with increasing offsetDays between 7 and \(totalDays).
        - 2 to 4 recurring habits (weekdays use 1=Mon..7=Sun).
        - 3 to 5 concrete starterTasks (first 1-2 with doToday=true).
        """

        let raw = try await complete(messages: [
            ["role": "system", "content": systemPrompt],
            ["role": "user", "content": wish],
        ], provider: provider)

        guard let jsonData = extractJSONObject(from: raw),
              let obj = (try? JSONSerialization.jsonObject(with: jsonData)) as? [String: Any] else {
            throw NSError(domain: "PetPalAI", code: 422, userInfo: [NSLocalizedDescriptionKey: L("aichat.err.parse")])
        }

        let title = (obj["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? wish
        let why = (obj["why"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let rawMilestones = obj["milestones"] as? [[String: Any]] ?? []
        let milestones: [DraftMilestone] = rawMilestones.compactMap { m in
            guard let t = m["title"] as? String, !t.isEmpty else { return nil }
            let days = max(1, (m["offsetDays"] as? Int) ?? 30)
            return DraftMilestone(title: t, offsetDays: days)
        }

        let rawRec = obj["recurring"] as? [[String: Any]] ?? []
        let recurrings: [DraftRecurring] = rawRec.compactMap { r in
            guard let t = r["title"] as? String, !t.isEmpty else { return nil }
            let kindStr = r["kind"] as? String ?? "daily"
            let kind = RecurrenceKind(rawValue: kindStr) ?? .daily
            let wds = (r["weekdays"] as? [Int])?.filter { (1...7).contains($0) } ?? [1, 3, 5]
            let interval = max(2, (r["interval"] as? Int) ?? 2)
            let dur = max(10, min(180, (r["durationMinutes"] as? Int) ?? 30))
            let urg = parseUrgency(r["urgency"] as? String)
            let rule = RecurrenceRule(kind: kind, weekdays: wds.isEmpty ? [1, 3, 5] : wds,
                                      interval: interval, anchorDay: Day.today)
            return DraftRecurring(title: t, rule: rule, durationMinutes: dur, urgency: urg)
        }

        let rawStarters = obj["starterTasks"] as? [[String: Any]] ?? []
        let starters: [DraftStarterTask] = rawStarters.compactMap { s in
            guard let t = s["title"] as? String, !t.isEmpty else { return nil }
            let doToday = (s["doToday"] as? Bool) ?? false
            let urg = parseUrgency(s["urgency"] as? String)
            return DraftStarterTask(title: t, doToday: doToday, urgency: urg)
        }

        return AIGoalDraft(
            title: title,
            why: why,
            durationMonths: months,
            milestones: milestones,
            recurrings: recurrings,
            starterTasks: starters
        )
    }

    private static func parseUrgency(_ str: String?) -> TaskUrgency {
        switch (str ?? "").lowercased() {
        case "critical": return .critical
        case "high": return .high
        case "medium": return .medium
        case "focus": return .focus
        case "low": return .low
        default: return .normal
        }
    }

    private static func extractJSONObject(from text: String) -> Data? {
        guard let firstBrace = text.firstIndex(of: "{"),
              let lastBrace = text.lastIndex(of: "}"),
              firstBrace <= lastBrace else { return nil }
        let slice = String(text[firstBrace...lastBrace])
        return slice.data(using: .utf8)
    }
}

// MARK: - AI 目标助手与桌宠对话界面

struct AIAssistantView: View {
    @ObservedObject var store = PlannerStore.shared
    @ObservedObject var bridge = AIAssistantBridge.shared
    @AppStorage(AIChatClient.providerKey) var providerRaw = AIChatProvider.zhipu.rawValue

    // 目标拆解状态
    @LocalState private var wishInput = ""
    @LocalState private var months = 3
    @LocalState private var generatingPlan = false
    @LocalState private var draft: AIGoalDraft? = nil
    @LocalState private var planError: String? = nil
    @LocalState private var appliedSuccess = false

    // 对话状态
    @LocalState private var chatTurns: [ChatTurn] = []
    @LocalState private var chatInput = ""
    @LocalState private var sendingChat = false

    private var provider: AIChatProvider {
        if let p = AIChatProvider(rawValue: providerRaw), p.hasKey { return p }
        return AIChatClient.activeProvider()
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部栏
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("tab.aiAssistant")).font(.title2.bold())
                    Text(L("aichat.subtitle")).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()

                Picker("", selection: $providerRaw) {
                    ForEach(AIChatProvider.allCases) { p in
                        Text(p.displayName + (p.hasKey ? "" : " ⚠︎")).tag(p.rawValue)
                    }
                }
                .labelsHidden()
                .frame(width: 190)

                Picker("", selection: $bridge.mode) {
                    Label(L("aichat.mode.planner"), systemImage: "wand.and.stars").tag("planner")
                    Label(L("aichat.mode.chat"), systemImage: "bubble.left.and.bubble.right").tag("chat")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 12)

            if !provider.hasKey {
                HStack(spacing: 8) {
                    Image(systemName: "key.fill").foregroundStyle(.orange)
                    Text(L("ai.err.missingKey", provider.displayName)).font(.callout)
                    Button(L("ai.openSettings")) { PanelState.shared.tab = .settings }
                        .buttonStyle(.link)
                    Spacer()
                }
                .padding(.horizontal, 24).padding(.bottom, 10)
            }

            Divider()

            if bridge.mode == "chat" {
                chatBody
            } else {
                plannerBody
            }
        }
        .onAppear { consumeBridgePrefill() }
        .onChange(of: bridge.prefillPrompt) { _, _ in consumeBridgePrefill() }
    }

    private func consumeBridgePrefill() {
        if !bridge.prefillPrompt.isEmpty {
            wishInput = bridge.prefillPrompt
            bridge.prefillPrompt = ""
        }
    }

    // MARK: ① 目标制定与拆解器
    private var plannerBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 选择已有目标或新建
                let activeGoals = store.data.goals.filter { !$0.completed }
                if !activeGoals.isEmpty {
                    HStack(spacing: 8) {
                        Text(L("aichat.targetMode")).font(.callout.weight(.medium))
                        Picker("", selection: $bridge.targetGoalID) {
                            Text(L("aichat.newGoalOption")).tag(UUID?.none)
                            ForEach(activeGoals) { g in
                                Text(L("aichat.refineGoalOption", g.title.isEmpty ? L("goal.untitled") : g.title))
                                    .tag(Optional(g.id))
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 320)
                        .onChange(of: bridge.targetGoalID) { _, gid in
                            if let gid, let g = store.goal(gid), wishInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                wishInput = g.why.isEmpty ? g.title : "\(g.title)（\(g.why)）"
                            }
                        }
                        Spacer()
                    }
                }

                // 输入框
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("aichat.wishLabel")).font(.subheadline.weight(.semibold))
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $wishInput)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                        if wishInput.isEmpty {
                            Text(L("aichat.wishPlaceholder"))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 11).padding(.vertical, 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: 82)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.28)))

                    // 示例快捷词
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            Text(L("ai.tryThese")).font(.caption).foregroundStyle(.secondary)
                            ForEach(Lines("aichat.goalExamples"), id: \.self) { ex in
                                Button(ex) { wishInput = ex }
                                    .controlSize(.small)
                                    .buttonStyle(.bordered)
                            }
                        }
                    }
                }

                HStack(spacing: 14) {
                    Text(L("aichat.horizon")).font(.callout)
                    Picker("", selection: $months) {
                        Text(L("timeline.months", 1)).tag(1)
                        Text(L("timeline.months", 3)).tag(3)
                        Text(L("timeline.months", 6)).tag(6)
                        Text(L("timeline.months", 12)).tag(12)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)

                    Spacer()

                    Button {
                        runGoalBreakdown()
                    } label: {
                        if generatingPlan {
                            ProgressView().controlSize(.small)
                        } else {
                            Label(L("aichat.generatePlan"), systemImage: "sparkles")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(wishInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || generatingPlan || !provider.hasKey)
                }

                if let planError {
                    Label(planError, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .textSelection(.enabled)
                }

                if appliedSuccess {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                        Text(L("aichat.appliedMsg")).font(.callout.weight(.medium))
                        Button(L("tab.goals")) { PanelState.shared.tab = .goals }.buttonStyle(.link)
                        Button(L("tab.today")) { PanelState.shared.tab = .today }.buttonStyle(.link)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.green.opacity(0.1)))
                }

                // 拆解草稿预览与勾选微调卡片
                if draft != nil {
                    draftPreviewCard
                }
            }
            .padding(24)
        }
    }

    @ViewBuilder
    private var draftPreviewCard: some View {
        if let currentDraft = draft {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(L("aichat.previewTitle"), systemImage: "checklist.checked")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Spacer()
                    Button {
                        applyDraftToPlanner()
                    } label: {
                        Label(bridge.targetGoalID == nil ? L("aichat.applyNew") : L("aichat.applyExisting"),
                              systemImage: "tray.and.arrow.down.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }

                // 目标标题与意义（可直接编辑）
                VStack(alignment: .leading, spacing: 6) {
                    TextField(L("goal.titlePlaceholder"), text: Binding(
                        get: { draft?.title ?? "" },
                        set: { draft?.title = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.title3.weight(.semibold))

                    TextField(L("goal.why"), text: Binding(
                        get: { draft?.why ?? "" },
                        set: { draft?.why = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.callout)
                }

                // 1. 阶段里程碑
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("goal.milestones")).font(.subheadline.weight(.semibold))
                    ForEach(Array(currentDraft.milestones.enumerated()), id: \.element.id) { idx, item in
                        let targetDate = Calendar.current.date(byAdding: .day, value: item.offsetDays, to: Date()) ?? Date()
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { draft?.milestones[idx].include ?? true },
                                set: { draft?.milestones[idx].include = $0 }
                            ))
                            .labelsHidden()

                            TextField("", text: Binding(
                                get: { draft?.milestones[idx].title ?? "" },
                                set: { draft?.milestones[idx].title = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            Text(Day.format(targetDate, "MMMd"))
                                .font(.caption)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Capsule().fill(Color.orange.opacity(0.14)))
                                .foregroundStyle(.orange)
                        }
                    }
                }

                // 2. 周期性习惯待办
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("rec.section")).font(.subheadline.weight(.semibold))
                    ForEach(Array(currentDraft.recurrings.enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { draft?.recurrings[idx].include ?? true },
                                set: { draft?.recurrings[idx].include = $0 }
                            ))
                            .labelsHidden()

                            UrgencyQuickMenu(urgency: Binding(
                                get: { draft?.recurrings[idx].urgency ?? .high },
                                set: { draft?.recurrings[idx].urgency = $0 }
                            ))

                            TextField("", text: Binding(
                                get: { draft?.recurrings[idx].title ?? "" },
                                set: { draft?.recurrings[idx].title = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            Text("\(item.rule.summary) · \(Day.formatHours(item.durationMinutes))")
                                .font(.caption)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Capsule().fill(Color.blue.opacity(0.14)))
                                .foregroundStyle(.blue)
                        }
                    }
                }

                // 3. 近期起步行动项
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("aichat.starters")).font(.subheadline.weight(.semibold))
                    ForEach(Array(currentDraft.starterTasks.enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { draft?.starterTasks[idx].include ?? true },
                                set: { draft?.starterTasks[idx].include = $0 }
                            ))
                            .labelsHidden()

                            UrgencyQuickMenu(urgency: Binding(
                                get: { draft?.starterTasks[idx].urgency ?? .normal },
                                set: { draft?.starterTasks[idx].urgency = $0 }
                            ))

                            TextField("", text: Binding(
                                get: { draft?.starterTasks[idx].title ?? "" },
                                set: { draft?.starterTasks[idx].title = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)

                            Toggle(L("day.today"), isOn: Binding(
                                get: { draft?.starterTasks[idx].doToday ?? false },
                                set: { draft?.starterTasks[idx].doToday = $0 }
                            ))
                            .toggleStyle(.button)
                            .controlSize(.small)
                        }
                    }
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.orange.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.28), lineWidth: 1))
        }
    }

    // MARK: ② 与桌宠规划顾问对话
    private var chatBody: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if chatTurns.isEmpty {
                        VStack(spacing: 12) {
                            Text("🐾").font(.system(size: 42))
                            Text(L("aichat.welcome")).font(.callout).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            HStack(spacing: 8) {
                                ForEach(Lines("aichat.chatPrompts"), id: \.self) { q in
                                    Button(q) {
                                        chatInput = q
                                        sendChat()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }

                    ForEach(chatTurns) { turn in
                        HStack(alignment: .top, spacing: 10) {
                            if turn.isUser { Spacer(minLength: 60) }
                            if !turn.isUser { Text("🐾").font(.title3) }
                            Text(turn.text)
                                .textSelection(.enabled)
                                .padding(.horizontal, 12).padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(turn.isUser ? Color.orange.opacity(0.2) : Color.secondary.opacity(0.1))
                                )
                            if !turn.isUser { Spacer(minLength: 60) }
                        }
                    }

                    if sendingChat {
                        HStack(spacing: 8) {
                            Text("🐾")
                            ProgressView().controlSize(.small)
                            Text(L("aichat.thinking")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(20)
            }

            Divider()

            HStack(spacing: 8) {
                TextField(L("aichat.inputPlaceholder"), text: $chatInput)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { sendChat() }
                if !chatTurns.isEmpty {
                    Button { chatTurns.removeAll() } label: {
                        Image(systemName: "trash")
                    }
                    .help(L("common.delete"))
                }
                Button {
                    sendChat()
                } label: {
                    Label(L("aichat.send"), systemImage: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sendingChat || !provider.hasKey)
            }
            .padding(14)
        }
    }

    // MARK: 动作
    private func runGoalBreakdown() {
        let wish = wishInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wish.isEmpty else { return }
        generatingPlan = true
        planError = nil
        appliedSuccess = false
        let chosenProvider = provider
        let chosenMonths = months

        Task {
            do {
                let result = try await AIChatClient.generateGoalBlueprint(wish: wish, months: chosenMonths, provider: chosenProvider)
                await MainActor.run {
                    generatingPlan = false
                    draft = result
                }
            } catch {
                await MainActor.run {
                    generatingPlan = false
                    planError = error.localizedDescription
                }
            }
        }
    }

    private func applyDraftToPlanner() {
        guard let d = draft else { return }
        let goalID: UUID
        let endDate = Calendar.current.date(byAdding: .month, value: d.durationMonths, to: Date())

        if let existingID = bridge.targetGoalID, store.goal(existingID) != nil {
            goalID = existingID
            store.modifyGoal(goalID) { g in
                if !d.title.trimmingCharacters(in: .whitespaces).isEmpty { g.title = d.title }
                if !d.why.trimmingCharacters(in: .whitespaces).isEmpty { g.why = d.why }
                if g.targetDate == nil { g.targetDate = endDate }
            }
        } else {
            goalID = store.addGoal()
            store.modifyGoal(goalID) { g in
                g.title = d.title
                g.why = d.why
                g.startDate = Date()
                g.targetDate = endDate
            }
        }

        // 写入勾选的里程碑
        for m in d.milestones where m.include && !m.title.trimmingCharacters(in: .whitespaces).isEmpty {
            let mDate = Calendar.current.date(byAdding: .day, value: m.offsetDays, to: Date())
            store.modifyGoal(goalID) { g in
                g.milestones.append(Milestone(title: m.title, targetDate: mDate))
            }
        }

        // 写入勾选的周期性习惯
        for r in d.recurrings where r.include && !r.title.trimmingCharacters(in: .whitespaces).isEmpty {
            let rec = RecurringTask(
                title: r.title,
                goalID: goalID,
                rule: r.rule,
                startMinute: nil,
                durationMinutes: r.durationMinutes,
                priority: r.urgency.legacyPriority,
                urgencyColor: r.urgency.rawValue,
                active: true
            )
            store.saveRecurring(rec)
        }

        // 写入勾选的起步行动待办
        for s in d.starterTasks where s.include && !s.title.trimmingCharacters(in: .whitespaces).isEmpty {
            store.addTask(s.title,
                          day: s.doToday ? Day.today : nil,
                          urgencyColor: s.urgency.rawValue,
                          goalID: goalID)
        }

        draft = nil
        appliedSuccess = true

        let pet = PetModel.shared
        pet.setMood(.happy, for: 3)
        pet.jumpCount += 1
        pet.emit("🎉", count: 5)
        pet.say(L("aichat.petCheer"), seconds: 5)
    }

    private func sendChat() {
        let q = chatInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !sendingChat else { return }
        chatInput = ""
        chatTurns.append(ChatTurn(isUser: true, text: q))
        sendingChat = true
        let chosenProvider = provider

        let goalsSummary = store.data.goals.filter { !$0.completed }
            .map { "- \($0.title) (\(Int(store.progress($0) * 100))%)" }
            .joined(separator: "\n")
        let todayOpen = store.todayPending.map { "- \($0.title)" }.joined(separator: "\n")
        let todayDoneCount = store.todayDone.count

        let systemContext = """
        You are PetPal, a warm, cute, practical desktop pet & personal productivity coach on macOS.
        Keep replies concise, encouraging, and actionable.
        User's active long-term goals:
        \(goalsSummary.isEmpty ? "(none yet)" : goalsSummary)
        Today's completed tasks: \(todayDoneCount).
        Today's remaining tasks:
        \(todayOpen.isEmpty ? "(none)" : todayOpen)
        """

        var msgs: [[String: String]] = [["role": "system", "content": systemContext]]
        for t in chatTurns.suffix(10) {
            msgs.append(["role": t.isUser ? "user" : "assistant", "content": t.text])
        }

        Task {
            do {
                let reply = try await AIChatClient.complete(messages: msgs, provider: chosenProvider)
                await MainActor.run {
                    sendingChat = false
                    chatTurns.append(ChatTurn(isUser: false, text: reply))
                    let shortLine = reply.components(separatedBy: "\n").first ?? reply
                    PetModel.shared.jumpCount += 1
                    PetModel.shared.say(String(shortLine.prefix(60)), seconds: 4)
                }
            } catch {
                await MainActor.run {
                    sendingChat = false
                    chatTurns.append(ChatTurn(isUser: false, text: "⚠️ \(error.localizedDescription)"))
                }
            }
        }
    }
}
