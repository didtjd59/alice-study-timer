import AppKit
import SwiftUI

// MARK: - 공용

func fmt(_ t: TimeInterval) -> String {
    let s = max(0, Int(t.rounded()))
    let h = s / 3600, m = (s % 3600) / 60, ss = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, ss)
                 : String(format: "%02d:%02d", m, ss)
}

let minuteFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .none
    f.minimum = 0
    f.maximum = 300
    return f
}()

// MARK: - 문제풀이 모델

struct Lap: Codable, Identifiable {
    var id: Int { no }
    let no: Int
    let seconds: Int
    let targetMin: Int
}

final class TimerModel: ObservableObject {
    @Published var running = false
    @Published var problemNo = 1
    @Published var targetMin: Int = 0
    @Published var laps: [Lap] = []
    @Published var tickDate = Date()   // 매 틱마다 갱신 → 뷰 리렌더

    private var startTs: Date?
    private var acc: TimeInterval = 0
    private var chimeBlock = 0
    private var overSent = false

    init() {
        targetMin = UserDefaults.standard.integer(forKey: "targetMin")
        if let data = UserDefaults.standard.data(forKey: "laps"),
           let saved = try? JSONDecoder().decode([Lap].self, from: data) {
            laps = saved
            problemNo = saved.count + 1
        }
    }

    var elapsed: TimeInterval {
        acc + (running ? Date().timeIntervalSince(startTs ?? Date()) : 0)
    }
    var isOver: Bool { targetMin > 0 && elapsed > Double(targetMin * 60) }

    func startPause() {
        if running {
            acc = elapsed
            running = false
        } else {
            startTs = Date()
            running = true
        }
    }

    func lap() {
        let e = elapsed
        guard e >= 1 else { return }
        laps.append(Lap(no: problemNo, seconds: Int(e.rounded()), targetMin: targetMin))
        problemNo += 1
        acc = 0
        startTs = Date()
        chimeBlock = 0
        overSent = false
        save()
        NSSound(named: "Pop")?.play()
    }

    func reset() {
        running = false
        acc = 0
        startTs = nil
        problemNo = 1
        laps = []
        chimeBlock = 0
        overSent = false
        save()
    }

    func setTarget(_ v: Int) {
        targetMin = max(0, min(180, v))
        overSent = false
        UserDefaults.standard.set(targetMin, forKey: "targetMin")
    }

    private func save() {
        if let d = try? JSONEncoder().encode(laps) {
            UserDefaults.standard.set(d, forKey: "laps")
        }
    }

    func tick() {
        // 재생 중이 아니면 화면이 바뀔 일이 없으니 @Published 갱신도 건너뛴다.
        // (여기서 매번 tickDate를 갱신하면 패널이 닫혀 있어도 SwiftUI가
        //  계속 재계산을 하게 되어 유휴 상태에서도 CPU를 씀)
        guard running else { return }
        tickDate = Date()
        let e = elapsed
        let block = Int(e / 300)
        if block > chimeBlock {
            chimeBlock = block
            NSSound(named: "Glass")?.play()
        }
        if isOver && !overSent {
            overSent = true
            NSSound(named: "Basso")?.play()
        }
    }
}

// MARK: - 모의고사 모델

struct ExamSection: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var min: Int
}

struct ExamResult: Identifiable {
    let id = UUID()
    let name: String
    let plannedMin: Int
    let seconds: Int
}

final class ExamModel: ObservableObject {
    enum Phase { case setup, run, done }

    @Published var phase: Phase = .setup
    @Published var sections: [ExamSection] { didSet { if loaded { saveTemplate() } } }
    @Published var idx = 0
    @Published var running = false
    @Published var results: [ExamResult] = []
    @Published var tickDate = Date()

    private var loaded = false
    private var startTs: Date?
    private var acc: TimeInterval = 0
    private var chimeBlock = 0
    private var overSent = false

    init() {
        if let d = UserDefaults.standard.data(forKey: "examTemplate"),
           let s = try? JSONDecoder().decode([ExamSection].self, from: d), !s.isEmpty {
            sections = s
        } else {
            sections = [
                ExamSection(name: "유형 1", min: 20),
                ExamSection(name: "유형 2", min: 25),
                ExamSection(name: "유형 3", min: 15)
            ]
        }
        loaded = true
    }

    var elapsed: TimeInterval {
        acc + (running ? Date().timeIntervalSince(startTs ?? Date()) : 0)
    }
    var current: ExamSection? { idx < sections.count ? sections[idx] : nil }
    var remaining: TimeInterval { Double((current?.min ?? 0) * 60) - elapsed }
    var totalPlanned: Int { sections.reduce(0) { $0 + $1.min } }
    var totalRemaining: TimeInterval {
        let doneSec = results.reduce(0) { $0 + $1.seconds }
        return Double(totalPlanned * 60) - Double(doneSec) - elapsed
    }

    func add() {
        sections.append(ExamSection(name: "유형 \(sections.count + 1)", min: 20))
    }
    func remove(id: UUID) {
        guard sections.count > 1 else { return }
        sections.removeAll { $0.id == id }
    }

    func start() {
        for i in sections.indices {
            sections[i].min = max(1, min(300, sections[i].min))
        }
        phase = .run
        idx = 0
        results = []
        acc = 0
        startTs = Date()
        running = true
        chimeBlock = 0
        overSent = false
    }

    func next() {
        guard let cur = current else { return }
        results.append(ExamResult(name: cur.name, plannedMin: cur.min, seconds: Int(elapsed.rounded())))
        NSSound(named: "Pop")?.play()
        if idx == sections.count - 1 {
            finish()
            return
        }
        idx += 1
        acc = 0
        startTs = Date()
        chimeBlock = 0
        overSent = false
    }

    func pauseResume() {
        if running {
            acc = elapsed
            running = false
        } else {
            startTs = Date()
            running = true
        }
    }

    func abort() {
        if let cur = current, elapsed >= 1 {
            results.append(ExamResult(name: cur.name, plannedMin: cur.min, seconds: Int(elapsed.rounded())))
        }
        finish()
    }

    private func finish() {
        running = false
        phase = .done
        NSSound(named: "Hero")?.play()
    }

    func backToSetup() {
        phase = .setup
        running = false
        acc = 0
        idx = 0
    }

    private func saveTemplate() {
        if let d = try? JSONEncoder().encode(sections) {
            UserDefaults.standard.set(d, forKey: "examTemplate")
        }
    }

    func tick() {
        guard running else { return }
        tickDate = Date()
        let e = elapsed
        let block = Int(e / 300)
        if block > chimeBlock {
            chimeBlock = block
            NSSound(named: "Glass")?.play()
        }
        if remaining < 0 && !overSent {
            overSent = true
            NSSound(named: "Basso")?.play()
        }
    }
}

// MARK: - 문제풀이 뷰

struct ProblemView: View {
    @ObservedObject var model: TimerModel

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                Text("문제 \(model.problemNo)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(fmt(model.elapsed))
                    .font(.system(size: 36, weight: .light).monospacedDigit())
                    .foregroundColor(model.isOver ? .red : .primary)
            }

            HStack(spacing: 5) {
                Text("목표").font(.caption).foregroundColor(.secondary)
                TextField("0", value: Binding(
                    get: { model.targetMin },
                    set: { model.setTarget($0) }
                ), formatter: minuteFormatter)
                    .frame(width: 38)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                Text("분").font(.caption).foregroundColor(.secondary)
                Stepper("", value: Binding(
                    get: { model.targetMin },
                    set: { model.setTarget($0) }
                ), in: 0...180)
                    .labelsHidden()
            }

            HStack(spacing: 8) {
                Button(model.running ? "일시정지" : (model.elapsed >= 1 ? "재개" : "시작")) {
                    model.startPause()
                }
                Button("다음 문제") { model.lap() }
                    .disabled(model.elapsed < 1)
            }

            Divider()

            // 기록 개수만큼 자라다가 상한에서 스크롤
            if model.laps.isEmpty {
                Text("아직 기록이 없습니다")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
            } else {
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(model.laps.reversed()) { lap in
                            HStack {
                                Text("문제 \(lap.no)").foregroundColor(.secondary)
                                Spacer()
                                Text(fmt(TimeInterval(lap.seconds))).monospacedDigit()
                                if lap.targetMin > 0 {
                                    let d = lap.seconds - lap.targetMin * 60
                                    Text((d >= 0 ? "+" : "−") + fmt(TimeInterval(abs(d))))
                                        .foregroundColor(d > 0 ? .red : .green)
                                        .monospacedDigit()
                                }
                            }
                            .font(.caption)
                        }
                    }
                }
                .frame(height: min(CGFloat(model.laps.count) * 17, 100))
            }

            HStack {
                let total = model.laps.reduce(0) { $0 + $1.seconds }
                Text(model.laps.isEmpty ? " " : "합계 \(fmt(TimeInterval(total))) · \(model.laps.count)문제")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Button("초기화") { model.reset() }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - 모의고사 뷰

struct ExamView: View {
    @ObservedObject var model: ExamModel

    var body: some View {
        switch model.phase {
        case .setup: setupView
        case .run: runView
        case .done: doneView
        }
    }

    private var setupView: some View {
        VStack(spacing: 8) {
            ScrollView {
                VStack(spacing: 4) {
                    ForEach($model.sections) { $sec in
                        HStack(spacing: 4) {
                            TextField("유형 이름", text: $sec.name)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                            TextField("분", value: $sec.min, formatter: minuteFormatter)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                                .frame(width: 36)
                                .multilineTextAlignment(.center)
                            Text("분").font(.caption2).foregroundColor(.secondary)
                            Button { model.remove(id: sec.id) } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary.opacity(0.4))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(height: min(CGFloat(model.sections.count) * 26, 130))

            HStack {
                Button("＋ 유형 추가") { model.add() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text("총 \(model.totalPlanned)분")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Button("시험 시작") { model.start() }
                .frame(maxWidth: .infinity)
        }
    }

    private var runView: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                Text("\(model.idx + 1)/\(model.sections.count) · \(model.current?.name ?? "")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                let r = model.remaining
                Text(r < 0 ? "+" + fmt(-r) : fmt(r))
                    .font(.system(size: 36, weight: .light).monospacedDigit())
                    .foregroundColor(r < 0 ? .red : .primary)
            }

            let tl = model.totalRemaining
            Text("경과 \(fmt(model.elapsed)) · 전체 남음 \(tl < 0 ? "+" + fmt(-tl) : fmt(tl))")
                .font(.caption2)
                .foregroundColor(.secondary)
                .monospacedDigit()

            HStack(spacing: 8) {
                Button(model.running ? "일시정지" : "재개") { model.pauseResume() }
                Button(model.idx == model.sections.count - 1 ? "시험 종료" : "다음 유형") {
                    model.next()
                }
            }

            if let nx = model.idx + 1 < model.sections.count ? model.sections[model.idx + 1] : nil {
                Text("다음: \(nx.name) (\(nx.min)분)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Button("시험 중단") { model.abort() }
                .buttonStyle(.plain)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    private var doneView: some View {
        VStack(spacing: 8) {
            Text("계획 대비 실제")
                .font(.caption)
                .foregroundColor(.secondary)

            ScrollView {
                VStack(spacing: 3) {
                    ForEach(model.results) { r in
                        HStack {
                            Text(r.name).foregroundColor(.secondary).lineLimit(1)
                            Spacer()
                            Text(fmt(TimeInterval(r.seconds))).monospacedDigit()
                            let d = r.seconds - r.plannedMin * 60
                            Text((d >= 0 ? "+" : "−") + fmt(TimeInterval(abs(d))))
                                .foregroundColor(d > 0 ? .red : .green)
                                .monospacedDigit()
                        }
                        .font(.caption)
                    }
                }
            }
            .frame(height: min(CGFloat(model.results.count) * 17, 110))

            HStack {
                let totalSec = model.results.reduce(0) { $0 + $1.seconds }
                let planSec = model.results.reduce(0) { $0 + $1.plannedMin } * 60
                let d = totalSec - planSec
                Text("합계 \(fmt(TimeInterval(totalSec))) (\(d >= 0 ? "+" : "−")\(fmt(TimeInterval(abs(d)))))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
            }

            Button("설정으로 돌아가기") { model.backToSetup() }
                .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 전체 패널

struct ContentView: View {
    @ObservedObject var pm: TimerModel
    @ObservedObject var exam: ExamModel
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 10) {
            Picker("", selection: $tab) {
                Text("문제풀이").tag(0)
                Text("모의고사").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if tab == 0 {
                ProblemView(model: pm)
            } else {
                ExamView(model: exam)
            }
        }
        .padding(14)
        .frame(width: 240)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
        )
    }
}

// MARK: - 메뉴 막대 아이콘 (토끼 머리 + 시계 얼굴 — 커스텀 벡터 드로잉)

func makeStatusIcon() -> NSImage {
    let img = NSImage(size: NSSize(width: 16, height: 18), flipped: false) { rect in
        let s = rect.height / 90.0
        func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: y * s) }
        NSColor.black.setFill()

        // 귀 두 개 — 길쭉한 타원을 바깥으로 살짝 기울임
        func ear(cx: CGFloat, cy: CGFloat, angle: CGFloat) {
            let p = NSBezierPath(ovalIn: NSRect(x: -9 * s, y: -21 * s, width: 18 * s, height: 42 * s))
            var t = AffineTransform()
            t.translate(x: cx * s, y: cy * s)
            t.rotate(byDegrees: angle)
            p.transform(using: t)
            p.fill()
        }
        ear(cx: 26, cy: 64, angle: 14)
        ear(cx: 54, cy: 64, angle: -14)

        // 머리 — 둥근 얼굴
        NSBezierPath(ovalIn: NSRect(x: 6 * s, y: 2 * s, width: 68 * s, height: 54 * s)).fill()

        // 시계 바늘 — 코(얼굴 중심)에서 분침·초침을 뚫어 새김
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setBlendMode(.destinationOut)
            NSColor.black.set()

            let hands = NSBezierPath()
            hands.lineWidth = 6 * s
            hands.lineCapStyle = .round
            hands.move(to: P(40, 29)); hands.line(to: P(40, 50))   // 분침 (12시)
            hands.move(to: P(40, 29)); hands.line(to: P(55, 24))   // 초침 (4시 방향)
            hands.stroke()

            // 중심축 (코)
            NSBezierPath(ovalIn: NSRect(x: 35.5 * s, y: 24.5 * s, width: 9 * s, height: 9 * s)).fill()

            ctx.setBlendMode(.normal)
        }
        return true
    }
    img.isTemplate = true   // 라이트/다크 메뉴 막대 자동 대응
    return img
}

// MARK: - 테두리 없는 패널 (텍스트 입력을 받을 수 있게 key 허용)

final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

// MARK: - 앱 (메뉴 막대 상주)

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = TimerModel()
    let exam = ExamModel()
    var statusItem: NSStatusItem!
    var panel: KeyPanel!
    var timer: Timer?
    var clickMonitor: Any?
    private var lastTitleText: String?
    private var lastTitleOver = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            btn.image = makeStatusIcon()
            btn.imagePosition = .imageOnly
            btn.target = self
            btn.action = #selector(statusClicked)
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let hv = NSHostingView(rootView: ContentView(pm: model, exam: exam))
        let size = hv.fittingSize
        hv.frame = NSRect(origin: .zero, size: size)

        panel = KeyPanel(contentRect: hv.frame,
                         styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: false)
        panel.contentView = hv
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true

        // 화면에 보이는 시간 표시는 초 단위라 0.5초마다 깨울 필요가 없다.
        // 1초 간격으로 줄여 타이머 firing 횟수를 절반으로 줄인다.
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.model.tick()
            self?.exam.tick()
            self?.updateTitle()
            self?.syncPanelSize()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        updateTitle()
    }

    func updateTitle() {
        guard let btn = statusItem.button else { return }
        var text: String? = nil
        var over = false

        if exam.phase == .run {
            let r = exam.remaining
            text = r < 0 ? "+" + fmt(-r) : fmt(r)
            over = r < 0
        } else if model.running || model.elapsed >= 1 {
            text = fmt(model.elapsed)
            over = model.isOver
        }

        // 표시할 내용이 실제로 바뀐 경우에만 NSAttributedString을 새로 만든다.
        // (매초 같은 문자열을 다시 그리면 불필요한 레이아웃/그리기 비용이 든다)
        guard text != lastTitleText || over != lastTitleOver else { return }
        lastTitleText = text
        lastTitleOver = over

        if let text {
            btn.attributedTitle = NSAttributedString(string: text, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
                .foregroundColor: over ? NSColor.systemRed : NSColor.controlTextColor
            ])
            btn.imagePosition = .imageLeading
        } else {
            btn.title = ""
            btn.imagePosition = .imageOnly
        }
    }

    // 탭 전환/화면 전환으로 내용 크기가 바뀌면 패널을 위쪽 기준으로 다시 맞춤
    func syncPanelSize() {
        guard panel.isVisible, let hv = panel.contentView else { return }
        let s = hv.fittingSize
        let f = panel.frame
        if abs(s.width - f.width) > 0.5 || abs(s.height - f.height) > 0.5 {
            panel.setFrame(NSRect(x: f.origin.x, y: f.maxY - s.height, width: s.width, height: s.height),
                           display: true)
        }
    }

    @objc func statusClicked() {
        // 우클릭(또는 control+클릭)이면 종료 메뉴
        if let ev = NSApp.currentEvent,
           ev.type == .rightMouseUp || ev.modifierFlags.contains(.control) {
            hidePanel()
            let menu = NSMenu()
            let quit = NSMenuItem(title: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            quit.target = NSApp
            menu.addItem(quit)
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil   // 다음 좌클릭은 다시 패널 토글로
            return
        }
        if panel.isVisible { hidePanel() } else { showPanel() }
    }

    func showPanel() {
        guard let btn = statusItem.button, let btnWindow = btn.window else { return }
        let anchor = btnWindow.frame
        var size = panel.frame.size
        if let hv = panel.contentView {
            size = hv.fittingSize
        }
        var x = anchor.midX - size.width / 2
        if let screen = btnWindow.screen {
            let vis = screen.visibleFrame
            x = min(max(x, vis.minX + 8), vis.maxX - size.width - 8)
        }
        let y = anchor.minY - 2 - size.height
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        panel.makeKeyAndOrderFront(nil)

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.hidePanel()
        }
    }

    func hidePanel() {
        panel.orderOut(nil)
        if let m = clickMonitor {
            NSEvent.removeMonitor(m)
            clickMonitor = nil
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // Dock에 안 뜨는 메뉴 막대 전용 앱
app.run()
