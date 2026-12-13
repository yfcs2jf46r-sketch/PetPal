import SwiftUI
import AppKit
import Charts

enum PanelTab: String, CaseIterable, Identifiable {
    case today, week, ddl, goals, aiAssistant, memo, history, pet, vfx, screenTime, settings
    var id: String { rawValue }
    var title: String { L("tab.\(rawValue)") }
    var icon: String {
        switch self {
        case .today: return "sun.max"
        case .week: return "calendar"
        case .ddl: return "timer"
        case .goals: return "mountain.2"
        case .aiAssistant: return "sparkles"
        case .memo: return "note.text"
        case .history: return "archivebox"
        case .pet: return "pawprint.fill"
        case .vfx: return "wand.and.stars"
        case .screenTime: return "hourglass"
        case .settings: return "gearshape"
        }
    }
    static let planTabs: [PanelTab] = [.today, .week, .ddl, .goals, .aiAssistant, .memo, .history]
    static let petTabs: [PanelTab] = [.pet, .vfx, .screenTime, .settings]
}

final class PanelState: ObservableObject {
    static let shared = PanelState()
    @Published var tab: PanelTab? = .today
}

struct MainPanelView: View {
    @ObservedObject var state = PanelState.shared
    @AppStorage(L10n.key) var language = AppLanguage.system.rawValue   // 语言变化时整页刷新

    var body: some View {
        NavigationSplitView {
            List(selection: $state.tab) {
                Section(L("side.plan")) {
                    ForEach(PanelTab.planTabs) { tab in Label(tab.title, systemImage: tab.icon).tag(tab) }
                }
                Section(L("side.pet")) {
                    ForEach(PanelTab.petTabs) { tab in Label(tab.title, systemImage: tab.icon).tag(tab) }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            Group {
                switch state.tab ?? .today {
                case .today: TodayView()
                case .week: WeekView()
                case .ddl: ProjectDDLView()
                case .goals: GoalsView()
                case .aiAssistant: AIAssistantView()
                case .memo: MemoView()
                case .history: HistoryView()
                case .pet: PetCreatorView()
                case .vfx: PetVFXWorkshopView()
                case .screenTime: ScreenTimeView()
                case .settings: SettingsView()
                }
            }
            .id(language)
        }
        .environment(\.locale, L10n.locale)
        .frame(minWidth: 820, minHeight: 560)
    }
}

// MARK: - 屏幕时长

struct ScreenTimeView: View {
    @ObservedObject var tracker = ScreenTimeTracker.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(L("tab.screenTime")).font(.title2.bold())

                HStack(spacing: 14) {
                    StatCard(title: L("st.today"), value: formatDuration(tracker.today.total), icon: "desktopcomputer", color: .blue)
                    StatCard(title: L("st.continuous"), value: formatDuration(tracker.continuousSeconds), icon: "timer", color: .orange)
                    StatCard(title: L("st.untilReminder"), value: formatDuration(tracker.secondsUntilReminder), icon: "figure.walk", color: .green)
                    StatCard(title: L("st.breaks"), value: L("st.breaksCount", tracker.today.breaks), icon: "cup.and.saucer", color: .purple)
                }

                HStack {
                    Button { tracker.markBreakTaken() } label: {
                        Label(L("st.breakTaken"), systemImage: "checkmark.circle")
                    }
                    if tracker.isAway {
                        Text(L("st.away")).foregroundStyle(.secondary)
                    }
                }

                GroupBox(L("st.last7")) {
                    Chart(tracker.recentDays(), id: \.date) { item in
                        BarMark(x: .value("Date", item.date, unit: .day),
                                y: .value("Hours", Double(item.seconds) / 3600))
                            .foregroundStyle(Calendar.current.isDateInToday(item.date) ? Color.orange : Color.blue.opacity(0.6))
                            .cornerRadius(4)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                        }
                    }
                    .chartYAxisLabel { Text(L("st.hours")) }
                    .frame(height: 180)
                    .padding(8)
                }

                GroupBox(L("st.appRanking")) {
                    let apps = tracker.today.apps.sorted { $0.value > $1.value }.prefix(10)
                    let maxV = Double(apps.first?.value ?? 1)
                    if apps.isEmpty {
                        Text(L("st.noData")).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity).padding()
                    } else {
                        VStack(spacing: 8) {
                            ForEach(Array(apps), id: \.key) { name, secs in
                                HStack {
                                    Text(name).frame(width: 150, alignment: .leading).lineLimit(1)
                                    GeometryReader { g in
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color.blue.gradient)
                                            .frame(width: max(4, g.size.width * Double(secs) / maxV))
                                    }
                                    .frame(height: 12)
                                    Text(formatDuration(secs)).monospacedDigit()
                                        .frame(width: 90, alignment: .trailing).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(8)
                    }
                }
            }
            .padding(24)
        }
    }
}

struct StatCard: View {
    let title: String, value: String, icon: String, color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(color)
            Text(value).font(.title3.bold()).monospacedDigit()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.1)))
    }
}

// MARK: - 设置

struct SettingsView: View {
    @AppStorage(Settings.reminderMinutes) var reminderMinutes = 45
    @AppStorage(Settings.walkEnabled) var walkEnabled = true
    @AppStorage(Settings.notifyEnabled) var notifyEnabled = true
    @AppStorage(Settings.chatterEnabled) var chatterEnabled = true
    @AppStorage(Settings.autoHideFullscreenVideo) var hideInFullscreen = true
    @AppStorage(L10n.key) var language = AppLanguage.system.rawValue
    @AppStorage(AIImageGenerator.providerKey) var providerRaw = AIProvider.apple.rawValue
    @AppStorage(AIImageGenerator.openAIModelKey) var openAIModel = AIImageGenerator.defaultOpenAIModel
    @AppStorage(AIImageGenerator.openAIBaseKey) var openAIBase = AIImageGenerator.defaultOpenAIBase
    @AppStorage(AIImageGenerator.geminiModelKey) var geminiModel = AIImageGenerator.defaultGeminiModel
    @AppStorage(AIImageGenerator.zhipuModelKey) var zhipuModel = AIImageGenerator.defaultZhipuModel
    @AppStorage(AIImageGenerator.siliconModelKey) var siliconModel = AIImageGenerator.defaultSiliconModel
    @AppStorage(QuickCaptureController.settingKey) var qcShortcut = QuickCaptureShortcut.optSpace.rawValue
    @AppStorage(AIChatClient.providerKey) var chatProviderRaw = AIChatProvider.zhipu.rawValue
    @AppStorage("chatModel_zhipu") var zhipuChatModel = "glm-4-flash"
    @AppStorage("chatModel_siliconflow") var siliconChatModel = "Qwen/Qwen2.5-7B-Instruct"
    @AppStorage("chatModel_openai") var openAIChatModel = "gpt-4o-mini"
    @AppStorage("chatModel_gemini") var geminiChatModel = "gemini-2.5-flash"
    @ObservedObject var calManager = SystemCalendarManager.shared
    @LocalState private var reminderText = ""

    private let reminderPresets = [15, 25, 30, 45, 60, 90]

    var body: some View {
        Form {
            Section(L("set.language")) {
                Picker(L("set.languageLabel"), selection: Binding(
                    get: { language },
                    set: { newValue in
                        language = newValue
                        PetModel.shared.jumpCount += 1
                        PetModel.shared.say(L("lang.changed"), seconds: 3)
                    })) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang.rawValue)
                    }
                }
            }
            Section(L("set.reminder")) {
                HStack(spacing: 8) {
                    Text(L("set.reminderPrefix"))
                    TextField("", text: $reminderText)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)
                        .monospacedDigit()
                        .frame(width: 58)
                        .onChange(of: reminderText) { _, txt in
                            let digits = txt.filter(\.isNumber)
                            if digits != txt { reminderText = digits; return }
                            if let v = Int(digits), (1...180).contains(v), v != reminderMinutes {
                                reminderMinutes = v
                            }
                        }
                        .onSubmit {
                            let v = min(180, max(1, Int(reminderText) ?? reminderMinutes))
                            reminderMinutes = v
                            reminderText = "\(v)"
                        }
                    Stepper("", value: $reminderMinutes, in: 1...180, step: 1)
                        .labelsHidden()
                    Text(L("set.reminderSuffix"))
                }
                .onAppear { reminderText = "\(reminderMinutes)" }
                .onChange(of: reminderMinutes) { _, v in
                    if Int(reminderText) != v { reminderText = "\(v)" }
                }

                HStack(spacing: 6) {
                    Text(L("set.reminderPresets")).font(.caption).foregroundStyle(.secondary)
                    ForEach(reminderPresets, id: \.self) { m in
                        Button("\(m)m") {
                            reminderMinutes = m
                            reminderText = "\(m)"
                        }
                        .controlSize(.small)
                        .buttonStyle(.bordered)
                        .tint(reminderMinutes == m ? .orange : .secondary)
                    }
                }
                Toggle(L("set.notify"), isOn: $notifyEnabled)
                Text(L("set.reminderNote"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L("set.behavior")) {
                Toggle(L("ctx.walk"), isOn: $walkEnabled)
                Toggle(L("set.chatter"), isOn: $chatterEnabled)
                Toggle(L("set.hideFullscreen"), isOn: $hideInFullscreen)
                Text(L("set.hideFullscreenNote")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("set.tools")) {
                HStack {
                    Picker(L("set.qcShortcut"), selection: $qcShortcut) {
                        ForEach(QuickCaptureShortcut.allCases) { sc in
                            Text(sc.displayName).tag(sc.rawValue)
                        }
                    }
                    .onChange(of: qcShortcut) { _, _ in
                        QuickCaptureController.shared.reloadShortcut()
                    }
                    Button {
                        QuickCaptureController.shared.show()
                    } label: {
                        Label(L("set.qcOpenNow"), systemImage: "bolt.fill")
                    }
                    .controlSize(.small)
                }
                Text(L("set.qcHint")).font(.caption).foregroundStyle(.secondary)

                Toggle(L("set.sysCalendar"), isOn: $calManager.isEnabled)
                if calManager.isDenied {
                    Button {
                        calManager.openSystemPrivacySettings()
                    } label: {
                        Label(L("syscal.openPrivacy"), systemImage: "lock.open")
                    }
                    .controlSize(.small)
                }
                Text(L("set.sysCalendarNote")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("set.ai")) {
                Picker(L("set.ai.default"), selection: $providerRaw) {
                    ForEach(AIProvider.allCases) { p in Text(p.displayName).tag(p.rawValue) }
                }
                Picker(L("set.ai.chatDefault"), selection: $chatProviderRaw) {
                    ForEach(AIChatProvider.allCases) { p in Text(p.displayName).tag(p.rawValue) }
                }
                Text(L("set.ai.note")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("ai.provider.zhipu")) {
                KeyField(account: AIProvider.zhipu.rawValue)
                TextField(L("set.ai.model"), text: $zhipuModel)
                TextField(L("set.chatModel"), text: $zhipuChatModel)
                GetKeyLink(provider: .zhipu, note: L("set.ai.zhipuNote"))
            }
            Section(L("ai.provider.siliconflow")) {
                KeyField(account: AIProvider.siliconflow.rawValue)
                TextField(L("set.ai.model"), text: $siliconModel)
                TextField(L("set.chatModel"), text: $siliconChatModel)
                GetKeyLink(provider: .siliconflow, note: L("set.ai.siliconNote"))
            }
            Section("OpenAI") {
                KeyField(account: AIProvider.openai.rawValue)
                TextField(L("set.ai.model"), text: $openAIModel)
                TextField(L("set.chatModel"), text: $openAIChatModel)
                TextField(L("set.ai.baseURL"), text: $openAIBase)
                Text(L("set.ai.baseNote")).font(.caption).foregroundStyle(.secondary)
                GetKeyLink(provider: .openai, note: nil)
            }
            Section("Google Gemini") {
                KeyField(account: AIProvider.gemini.rawValue)
                TextField(L("set.ai.model"), text: $geminiModel)
                TextField(L("set.chatModel"), text: $geminiChatModel)
                GetKeyLink(provider: .gemini, note: nil)
            }
            Section(L("set.about")) {
                Text(L("set.aboutText"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

/// 存在钥匙串里的 API Key 输入框
struct KeyField: View {
    let account: String
    @LocalState private var value: String = ""
    @LocalState private var loaded = false
    @LocalState private var reveal = false

    var body: some View {
        HStack {
            Group {
                if reveal { TextField("API Key", text: $value) } else { SecureField("API Key", text: $value) }
            }
            .onChange(of: value) { _, v in if loaded { Keychain.set(v.trimmingCharacters(in: .whitespacesAndNewlines), for: account) } }
            Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }
                .buttonStyle(.borderless)
            Button {
                if let s = NSPasteboard.general.string(forType: .string) {
                    value = s.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            } label: { Label(L("set.ai.paste"), systemImage: "doc.on.clipboard") }
                .controlSize(.small)
            if !value.isEmpty { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
        }
        .onAppear {
            if !loaded { value = Keychain.get(account); DispatchQueue.main.async { loaded = true } }
        }
    }
}

/// 「获取 API Key」链接 + 说明
struct GetKeyLink: View {
    let provider: AIProvider
    let note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
            if let url = provider.keyURL {
                Link(destination: url) {
                    Label(L("set.ai.getKey"), systemImage: "arrow.up.right.square")
                }
                .font(.callout)
            }
        }
    }
}
