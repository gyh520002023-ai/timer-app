import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var engine = TimerEngine()

    private let presets: [TimeInterval] = [60, 180, 300, 600, 900, 1500, 1800, 3600]

    var body: some View {
        ZStack {
            background
                .ignoresSafeArea()

            VStack(spacing: 20) {
                header
                Spacer(minLength: 0)
                ringView
                Spacer(minLength: 0)
                presetRow
                controlRow
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 28)
        }
        .onChange(of: scenePhase) { newPhase in
            // 从后台回来时用真实时间校正，避免显示滞后
            if newPhase == .active {
                engine.refresh()
            }
        }
    }

    // MARK: - 顶部标题

    private var header: some View {
        VStack(spacing: 4) {
            Text("计时器")
                .font(.title2.weight(.semibold))
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var subtitle: String {
        switch engine.phase {
        case .idle: return "选一个时长，点开始"
        case .running: return "正在计时"
        case .paused: return "已暂停，点继续恢复"
        case .finished: return "时间到"
        }
    }

    // MARK: - 圆环

    private var ringView: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.07), lineWidth: 18)

            Circle()
                .trim(from: 0, to: engine.progress)
                .stroke(
                    AngularGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.55)],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.1), value: engine.progress)

            VStack(spacing: 6) {
                Text(engine.remaining.clockText)
                    .font(.system(size: 58, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Text(stateLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(engine.phase == .finished ? Color.accentColor : Color.secondary)
            }
        }
        .frame(width: 280, height: 280)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("剩余 \(engine.remaining.clockText)，\(stateLabel)")
    }

    private var stateLabel: String {
        switch engine.phase {
        case .idle: return "准备开始"
        case .running: return "计时中"
        case .paused: return "已暂停"
        case .finished: return "已完成"
        }
    }

    // MARK: - 预设时长

    private var presetRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(presets, id: \.self) { item in
                    presetChip(item)
                }
            }
            .padding(.vertical, 2)
        }
        .opacity(engine.canSelectPreset ? 1 : 0.4)
        .animation(.easeInOut(duration: 0.2), value: engine.canSelectPreset)
    }

    private func presetChip(_ item: TimeInterval) -> some View {
        let selected = engine.duration == item
        return Button {
            engine.select(duration: item)
        } label: {
            Text(item.shortLabel)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(
                    Capsule().fill(selected ? Color.accentColor : Color.primary.opacity(0.06))
                )
                .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(!engine.canSelectPreset)
    }

    // MARK: - 控制按钮

    private var controlRow: some View {
        HStack(spacing: 12) {
            Button {
                engine.reset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(width: 56, height: 54)
                    .background(
                        Color.primary.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(engine.phase == .idle)
            .opacity(engine.phase == .idle ? 0.4 : 1)
            .accessibilityLabel("重置")

            Button {
                engine.toggle()
            } label: {
                Text(primaryTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        Color.accentColor,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
        }
    }

    private var primaryTitle: String {
        switch engine.phase {
        case .idle: return "开始"
        case .running: return "暂停"
        case .paused: return "继续"
        case .finished: return "再来一次"
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [Color(uiColor: .systemBackground), Color.accentColor.opacity(0.14)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - 时间格式化

private extension TimeInterval {
    /// 倒计时显示：59:59 / 1:05:00
    var clockText: String {
        let total = max(0, Int(rounded(.up)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    /// 预设按钮文字：5 分钟 / 1 小时
    var shortLabel: String {
        let minutes = Int(self / 60)
        if minutes >= 60 {
            return "\(minutes / 60) 小时"
        }
        return "\(minutes) 分钟"
    }
}

#Preview {
    ContentView()
}
