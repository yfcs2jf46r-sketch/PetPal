import AppKit
import SwiftUI

struct PetVFXWorkshopView: View {
    @ObservedObject var engine = PetVFXEngine.shared
    @ObservedObject var pet = PetModel.shared
    @LocalState private var sandboxText: String = ""

    private let gridColumns = [
        GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerBar
                liveStageAndSandboxCard
                typingThemesSection
                ambientEasterEggsSection
            }
            .padding(24)
        }
        .onAppear {
            engine.refreshPermissionStatus()
        }
    }

    // MARK: - 顶部标题栏

    private var headerBar: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(L("tab.vfx"))
                        .font(.title2.bold())
                    HStack(spacing: 4) {
                        Text(engine.theme.badge)
                        Text(engine.theme.title)
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(engine.theme.accentColor.opacity(0.16)))
                    .foregroundStyle(engine.theme == .none ? .secondary : engine.theme.accentColor)
                }
                Text(L("vfx.subtitle"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    // MARK: - 实时预览舞台 + 试打沙盒 + 权限状态

    private var liveStageAndSandboxCard: some View {
        HStack(alignment: .top, spacing: 18) {
            // 左侧：实时特效预览舞台
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.11, green: 0.12, blue: 0.17),
                                Color(red: 0.17, green: 0.18, blue: 0.25)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                // 柔和舞台聚光底座
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                (engine.theme == .none ? Color.orange : engine.theme.accentColor).opacity(0.26),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 4,
                            endRadius: 95
                        )
                    )
                    .frame(width: 180, height: 64)
                    .offset(y: 52)

                // 宠物本体 + 实时特效叠加层
                TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    stagePetAvatar
                        .scaleEffect(
                            x: 1.0 - 0.015 * sin(t * 2.6),
                            y: 1.0 + 0.025 * sin(t * 2.6),
                            anchor: .bottom
                        )
                }
                .frame(width: 116, height: 116)
                .background {
                    PetVFXBackdrop(petSize: 116)
                }
                .overlay {
                    PetVFXOverlay(petSize: 116)
                }
                .offset(y: -4)

                // 舞台左上角角标与底部强度档位条
                VStack {
                    HStack {
                        Text(L("vfx.stageTitle"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.1)))
                        Spacer()
                        Text(tierLabel)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(tierBadgeColor))
                    }
                    Spacer()
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.12))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            (engine.theme == .none ? Color.orange : engine.theme.accentColor).opacity(0.75),
                                            engine.tier == 3 ? Color.yellow : (engine.theme == .none ? Color.orange : engine.theme.accentColor)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geo.size.width * CGFloat(engine.intensity)))
                                .animation(.easeOut(duration: 0.15), value: engine.intensity)
                        }
                    }
                    .frame(height: 6)
                }
                .padding(12)
            }
            .frame(width: 256, height: 228)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            // 右侧：实时手速仪表盘 + 试打框 + 全局感应授权
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    vfxMetricPill(
                        title: L("vfx.kpmLabel"),
                        value: "\(engine.kpm) KPM",
                        icon: "gauge.with.dots.needle.67percent",
                        color: .orange
                    )
                    vfxMetricPill(
                        title: L("vfx.comboLabel"),
                        value: "x\(engine.combo)",
                        icon: "bolt.fill",
                        color: .cyan
                    )
                    vfxMetricPill(
                        title: L("vfx.todayKeysLabel"),
                        value: "\(engine.todayKeystrokes)",
                        icon: "keyboard",
                        color: .blue
                    )
                    vfxMetricPill(
                        title: L("vfx.todayMeritLabel"),
                        value: "\(engine.todayMerit)",
                        icon: "sparkles",
                        color: .yellow
                    )
                }

                // 试打体验框 + 一键模拟暴走按钮
                HStack(spacing: 10) {
                    TextField(L("vfx.sandboxPlaceholder"), text: $sandboxText)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.large)

                    Button {
                        engine.simulateOverdriveBurst()
                    } label: {
                        Label(L("vfx.simBurstBtn"), systemImage: "flame.fill")
                            .font(.callout.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(engine.theme == .none ? .orange : engine.theme.accentColor)
                }

                // 跨软件全局打字感应权限栏（隐私安全说明）
                permissionBanner
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
        )
    }

    @ViewBuilder
    private var stagePetAvatar: some View {
        if let img = pet.image {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
        } else {
            Text(pet.presetEmoji)
                .font(.system(size: 82))
                .shadow(color: .black.opacity(0.3), radius: 4, y: 3)
        }
    }

    private var tierLabel: String {
        switch engine.tier {
        case 1: return L("vfx.tier.1")
        case 2: return L("vfx.tier.2")
        case 3: return L("vfx.tier.3")
        default: return L("vfx.tier.0")
        }
    }

    private var tierBadgeColor: Color {
        switch engine.tier {
        case 1: return Color.blue.opacity(0.75)
        case 2: return Color.orange.opacity(0.85)
        case 3: return Color.red.opacity(0.92)
        default: return Color.white.opacity(0.16)
        }
    }

    private func vfxMetricPill(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.caption2.weight(.medium))
                .foregroundStyle(color)
                .lineLimit(1)
            Text(value)
                .font(.system(.title3, design: .rounded).bold().monospacedDigit())
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11)
                .fill(color.opacity(0.1))
        )
    }

    private var permissionBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: engine.hasGlobalInputAccess ? "checkmark.shield.fill" : "hand.raised.shield.fill")
                .font(.system(size: 16))
                .foregroundStyle(engine.hasGlobalInputAccess ? .green : .orange)

            Text(engine.hasGlobalInputAccess ? L("vfx.permGranted") : L("vfx.permMissing"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 6)

            if !engine.hasGlobalInputAccess {
                Button(L("vfx.permGrantBtn")) {
                    engine.requestGlobalInputPermission()
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                Button {
                    engine.refreshPermissionStatus()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .help(L("vfx.permRefreshBtn"))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill((engine.hasGlobalInputAccess ? Color.green : Color.orange).opacity(0.08))
        )
    }

    // MARK: - 7 款打字速度联动特效随时切换网格

    private var typingThemesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Label(L("vfx.typingSection"), systemImage: "sparkles.rectangle.stack.fill")
                    .font(.headline)

                Spacer()

                if engine.theme == .woodenFish {
                    Toggle(isOn: $engine.woodenFishSound) {
                        Label(L("vfx.woodSound"), systemImage: "speaker.wave.2.fill")
                            .font(.caption)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                HStack(spacing: 6) {
                    Text(L("vfx.sensitivity"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("", selection: Binding(
                        get: { sensitivityTag(engine.sensitivity) },
                        set: { engine.sensitivity = $0 }
                    )) {
                        Text(L("vfx.sens.easy")).tag(0.7)
                        Text(L("vfx.sens.normal")).tag(1.0)
                        Text(L("vfx.sens.hard")).tag(1.35)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .frame(width: 210)
                }
            }

            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(TypingVFXTheme.allCases) { item in
                    themeCard(item)
                }
            }
        }
    }

    private func sensitivityTag(_ val: Double) -> Double {
        if val < 0.85 { return 0.7 }
        if val > 1.18 { return 1.35 }
        return 1.0
    }

    private func themeCard(_ item: TypingVFXTheme) -> some View {
        let selected = engine.theme == item
        let tint = item == .none ? Color.secondary : item.accentColor

        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                engine.theme = item
            }
            if item != .none {
                triggerQuickSample()
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(item.badge)
                        .font(.system(size: 24))
                        .frame(width: 38, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(tint.opacity(selected ? 0.22 : 0.1))
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.callout.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(selected ? tint : Color.secondary.opacity(0.35))
                }

                Text(item.desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(selected ? tint.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(selected ? tint : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func triggerQuickSample() {
        for i in 0..<6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.08) {
                PetVFXEngine.shared.recordKeystroke()
            }
        }
    }

    // MARK: - 3 款桌面氛围与里程碑庆典彩蛋

    private var ambientEasterEggsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("vfx.ambientSection"), systemImage: "moon.stars.fill")
                .font(.headline)

            VStack(spacing: 10) {
                ambientRow(
                    emoji: "🍄",
                    title: L("vfx.mushroomTitle"),
                    desc: L("vfx.mushroomDesc"),
                    accent: .orange,
                    isOn: $engine.mushroomIdleEnabled,
                    previewActive: engine.hasIdleMushroom,
                    onPreview: { engine.triggerMushroomPreview() }
                )

                ambientRow(
                    emoji: "🕯️",
                    title: L("vfx.nightTitle"),
                    desc: L("vfx.nightDesc"),
                    accent: .yellow,
                    isOn: $engine.nightLampEnabled,
                    previewActive: engine.previewNightLamp,
                    onPreview: { engine.toggleNightLampPreview() }
                )

                ambientRow(
                    emoji: "🎊",
                    title: L("vfx.confettiTitle"),
                    desc: L("vfx.confettiDesc"),
                    accent: .pink,
                    isOn: $engine.confettiEnabled,
                    previewActive: engine.confettiActive,
                    onPreview: { engine.triggerConfetti() }
                )
            }
        }
    }

    private func ambientRow(
        emoji: String,
        title: String,
        desc: String,
        accent: Color,
        isOn: Binding<Bool>,
        previewActive: Bool,
        onPreview: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Text(emoji)
                .font(.system(size: 24))
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 11).fill(accent.opacity(0.14)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            Button(action: onPreview) {
                Label(
                    previewActive ? L("vfx.previewingBtn") : L("vfx.previewBtn"),
                    systemImage: previewActive ? "sparkles" : "play.fill"
                )
                .font(.caption.weight(.medium))
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
            .tint(previewActive ? accent : .secondary)
            .disabled(!isOn.wrappedValue)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 13)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
        )
    }
}
