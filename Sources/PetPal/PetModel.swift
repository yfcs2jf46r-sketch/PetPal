import AppKit
import SwiftUI

enum PetMood { case idle, happy, sleeping, alert, walking }

struct BubbleAction: Identifiable {
    let id = UUID()
    let title: String
    let action: () -> Void
}

struct FloatingParticle: Identifiable {
    let id = UUID()
    let symbol: String
    let dx: CGFloat
}

/// 宠物的全部状态：形象、心情、气泡台词、粒子特效
final class PetModel: ObservableObject {
    static let shared = PetModel()
    static let presetEmojis = ["🐱", "🐶", "🐰", "🐼", "🦊", "🐹", "🐧", "🐻", "🐥", "🐲", "🦄", "🐙"]

    @Published var image: NSImage?
    @Published var presetEmoji: String = UserDefaults.standard.string(forKey: Settings.petEmoji) ?? "🐱"
    @Published var imageRevision = 0
    @Published var mood: PetMood = .idle
    @Published var bubble: String?
    @Published var bubbleActions: [BubbleAction] = []
    @Published var facingLeft = false
    @Published var particles: [FloatingParticle] = []
    @Published var jumpCount = 0
    @Published var petCount = 0   // 今天被摸了多少次
    @Published var showMiniToday = false
    @Published var isReminderActive = false

    private var bubbleWork: DispatchWorkItem?
    private var moodWork: DispatchWorkItem?

    init() { reloadImage() }

    // MARK: 形象
    func reloadImage() {
        if let data = try? Data(contentsOf: Storage.petImageURL), let nsImg = NSImage(data: data) {
            image = nsImg
        } else {
            image = nil
        }
        presetEmoji = UserDefaults.standard.string(forKey: Settings.petEmoji) ?? "🐱"
        imageRevision += 1
    }

    func selectPresetEmoji(_ emoji: String) {
        try? FileManager.default.removeItem(at: Storage.petImageURL)
        UserDefaults.standard.set(emoji, forKey: Settings.petEmoji)
        presetEmoji = emoji
        image = nil
        imageRevision += 1
        jumpCount += 1
        emit("✨", count: 4)
        say(L("pet.newLook"), seconds: 4)
    }

    func resetToDefault() {
        try? FileManager.default.removeItem(at: Storage.petImageURL)
        UserDefaults.standard.set("🐱", forKey: Settings.petEmoji)
        reloadImage()
        say(L("pet.reset"))
    }

    // MARK: 说话
    func say(_ text: String, seconds: Double = 4, actions: [BubbleAction] = [], isReminder: Bool = false) {
        // 如果当前正在展示重要提醒气泡，不让普通闲聊或早安播报把它顶掉
        if isReminderActive && !isReminder { return }
        bubbleWork?.cancel()
        isReminderActive = isReminder
        if isReminder {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            bubble = text
            bubbleActions = actions
        }
        let work = DispatchWorkItem { [weak self] in self?.hideBubble() }
        bubbleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func hideBubble() {
        isReminderActive = false
        withAnimation(.easeOut(duration: 0.2)) {
            bubble = nil
            bubbleActions = []
        }
    }

    func setMood(_ m: PetMood, for seconds: Double? = nil) {
        moodWork?.cancel()
        mood = m
        if let s = seconds {
            let work = DispatchWorkItem { [weak self] in
                if self?.mood == m { self?.mood = .idle }
            }
            moodWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: work)
        }
    }

    func emit(_ symbol: String, count: Int = 3) {
        for i in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) { [weak self] in
                let p = FloatingParticle(symbol: symbol, dx: CGFloat.random(in: -45...45))
                self?.particles.append(p)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    self?.particles.removeAll { $0.id == p.id }
                }
            }
        }
    }

    // MARK: 互动
    func pet() {
        if mood == .sleeping {
            setMood(.idle)
            say(L("pet.wokenUp"))
            return
        }
        petCount += 1
        setMood(.happy, for: 1.6)
        jumpCount += 1
        emit("❤️")
        let lines = Lines(petCount > 15 ? "pet.linesTooMuch" : "pet.lines")
        say(lines.randomElement()!, seconds: 3)
    }

    func greet() {
        let h = Calendar.current.component(.hour, from: Date())
        let key: String
        switch h {
        case 5..<11: key = "greet.morning"
        case 11..<14: key = "greet.noon"
        case 14..<18: key = "greet.afternoon"
        case 18..<23: key = "greet.evening"
        default: key = "greet.late"
        }
        jumpCount += 1
        say(L(key), seconds: 5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.briefToday() }
    }

    func randomChatter() {
        let h = Calendar.current.component(.hour, from: Date())
        var lines = Lines("chatter.lines")
        if h >= 23 || h < 5 { lines += Lines("chatter.late") }
        say(lines.randomElement()!, seconds: 4)
    }

    func fallAsleep() {
        guard mood != .sleeping else { return }
        hideBubble()
        setMood(.sleeping)
    }

    func wakeUp() {
        guard mood == .sleeping else { return }
        setMood(.idle)
        jumpCount += 1
        say(L("pet.welcomeBack"), seconds: 4)
    }

    func praiseBreak() {
        setMood(.happy, for: 2)
        emit("✨")
        say(L("pet.praiseBreak"), seconds: 5)
    }

    // MARK: 事项管理联动
    func celebrateTask(allDone: Bool) {
        setMood(.happy, for: allDone ? 3 : 1.6)
        jumpCount += 1
        if allDone {
            emit("🎉", count: 6)
            PetVFXEngine.shared.triggerConfetti()
            say(L("pet.allDone"), seconds: 6)
        } else {
            emit("⭐", count: 2)
            say(Lines("pet.taskDone").randomElement()!, seconds: 3)
        }
    }

    func celebrateGoal() {
        setMood(.happy, for: 3)
        jumpCount += 1
        emit("🏆", count: 5)
        PetVFXEngine.shared.triggerConfetti()
        say(L("pet.goalDone"), seconds: 6)
    }

    /// 启动时播报今日计划
    func briefToday() {
        let n = PlannerStore.shared.todayPending.count
        guard n > 0 else { return }
        say(L("pet.todayBrief", n), seconds: 7, actions: [
            BubbleAction(title: L("pet.viewPlan")) { [weak self] in
                self?.hideBubble()
                (NSApp.delegate as? AppDelegate)?.openPanel(.today)
            },
        ])
    }

    /// 定时任务到点 / 提前 5 分钟提醒
    func remindScheduledTask(_ task: TaskItem, inMinutes: Int) {
        let timeStr = task.startMinute.map(Day.formatTime) ?? ""
        let text = inMinutes > 0
            ? L("pet.scheduleSoon", inMinutes, timeStr, task.title)
            : L("pet.scheduleNow", timeStr, task.title)
        setMood(.alert, for: 8)
        jumpCount += 1
        showMiniToday = false
        say(text, seconds: 25, actions: [
            BubbleAction(title: L("pet.scheduleStart")) { [weak self] in
                self?.hideBubble()
                self?.setMood(.happy, for: 1.5)
                self?.emit("💪", count: 2)
            },
            BubbleAction(title: L("pet.scheduleDone")) { [weak self] in
                self?.hideBubble()
                PlannerStore.shared.toggle(task.id)
            },
        ], isReminder: true)
    }

    /// 项目 DDL 临期预警（3天 / 1天 / 3小时 / 到点截止）
    func remindDDL(_ ddl: ProjectDDL, stage: String, remainText: String) {
        let title = ddl.title.isEmpty ? L("ddl.untitled") : ddl.title
        let doneSteps = ddl.subtasks.filter(\.done).count
        let totalSteps = ddl.subtasks.count
        let progPart = totalSteps > 0 ? "（\(doneSteps)/\(totalSteps)）" : ""
        let text: String
        if stage == "due" {
            text = L("pet.ddlDueNow", title)
        } else {
            text = L("pet.ddlSoon", title + progPart, remainText)
        }
        setMood(.alert, for: 10)
        jumpCount += 1
        showMiniToday = false
        say(text, seconds: 25, actions: [
            BubbleAction(title: L("pet.viewDDL")) { [weak self] in
                self?.hideBubble()
                (NSApp.delegate as? AppDelegate)?.openPanel(.ddl)
            },
            BubbleAction(title: L("pet.ddlMarkDone")) { [weak self] in
                self?.hideBubble()
                PlannerStore.shared.toggleDDLCompleted(ddl.id)
            },
        ], isReminder: true)
    }

    /// 傍晚提醒未完成的今日计划（每天一次）
    func eveningCheckIfNeeded() {
        let h = Calendar.current.component(.hour, from: Date())
        let d = UserDefaults.standard
        guard h >= 18, h < 23, d.string(forKey: "eveningCheckDay") != Day.today else { return }
        d.set(Day.today, forKey: "eveningCheckDay")
        let n = PlannerStore.shared.todayPending.count
        guard n > 0 else { return }
        say(L("pet.eveningCheck", n), seconds: 10, actions: [
            BubbleAction(title: L("pet.viewPlan")) { [weak self] in
                self?.hideBubble()
                (NSApp.delegate as? AppDelegate)?.openPanel(.today)
            },
        ], isReminder: true)
    }

    func remindBreak(minutes: Int) {
        setMood(.alert, for: 15)
        say(L("pet.remind", minutes),
            seconds: 30,
            actions: [
                BubbleAction(title: L("pet.remind.ok")) { [weak self] in
                    self?.hideBubble()
                    self?.setMood(.happy, for: 1.5)
                    self?.emit("👍", count: 1)
                },
                BubbleAction(title: L("pet.remind.later")) { [weak self] in
                    self?.hideBubble()
                    self?.setMood(.idle)
                },
            ], isReminder: true)
    }
}
