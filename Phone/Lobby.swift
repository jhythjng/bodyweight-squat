import SwiftUI

/// 게임 탭에 놓이는 게임 하나. 새 게임은 `LobbyView.games`에 하나 더하면 자리가 잡힌다.
/// 모든 게임은 다섯 단계로 나뉘고, 같은 자리에 이름과 다음 목표, 진행 막대를 보여 준다.
struct GameEntry: Identifiable {
    enum Picture { case ski, run, monster }

    var id: String
    var name: String
    /// 다섯 단계를 부르는 말. 산, 세계.
    var unit: String
    /// 단계마다 나아간 정도(0~1).
    var parts: [Double]
    /// 다음 목표. 모두 끝냈으면 없다.
    var next: String?
    var page: Page
    var picture: Picture

    var step: Int { min((parts.firstIndex { $0 < 1 } ?? parts.count) + 1, parts.count) }
}

/// 게임 탭의 첫 화면. 게임이 둘이면 큰 카드 두 장, 셋부터는 마지막에 한 게임만 크게 보여 준다.
struct LobbyView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var tv: TV
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Binding var page: Page
    @State private var sheet: Int? = 0

    var body: some View {
        let records = library.records, games = Self.games(records)
        VStack(spacing: px(12)) {
            header(records.level)
            if games.count <= 2 {
                ForEach(games) { Poster(game: $0, tag: nil, level: records.level.number, page: $page) }
            } else {
                let last = lastPlayed, first = games.first { $0.id == last } ?? games[0]
                Poster(game: first, tag: last == first.id ? "마지막에 한 게임" : nil, level: records.level.number, page: $page)
                others(games.filter { $0.id != first.id }, newest: games.last?.id, records.level.number)
            }
        }
    }

    static func games(_ records: Records) -> [GameEntry] {
        let stage = Game.stages[records.nextStage], isAll = records.stars.count == Game.stages.count
        var games = [
            entry(.ski, "스쿼트 스키", unit: "산", .ski, records),
            GameEntry(id: Game.program, name: "몬스터 대결", unit: "세계",
                      parts: Game.worlds.indices.map { w in
                          Double((0..<Game.size).filter { records.stars[w * Game.size + $0] != nil }.count) / Double(Game.size)
                      },
                      next: isAll ? nil : "\(stage.isBoss ? "\(stage.world.name) 대장" : stage.name) \(stage.reps)개", page: .stages, picture: .monster),
            entry(.run, "장애물 달리기", unit: "코스", .run, records),
        ]
        #if targetEnvironment(simulator)
        // 화면 검사용: -games 9 처럼 게임이 늘었을 때를 본다.
        for i in games.count..<max(games.count, UserDefaults.standard.integer(forKey: "games")) {
            var copy = games[i % 2]
            copy.id = "sample\(i)"
            copy.name = "예시 게임 \(i + 1)"
            games.append(copy)
        }
        #endif
        return games
    }

    private static func entry(_ journey: Journey, _ name: String, unit: String, _ picture: GameEntry.Picture, _ records: Records) -> GameEntry {
        GameEntry(id: journey.program, name: name, unit: unit, parts: journey.names.indices.map { records.courses(journey).contains($0) ? 1 : 0 },
                  next: records.nextCourse(journey).map { "\(journey.names[$0]) \(journey.reps[$0])개" }, page: .web(journey.program), picture: picture)
    }

    private var lastPlayed: String? {
        library.workouts.filter { $0.plan?.step?.program == Game.program || Journey.of($0.plan) != nil }.max { $0.start < $1.start }?.plan?.step?.program
    }

    /// 레벨은 모든 게임이 함께 쌓으므로 맨 위에 하나만 둔다.
    private func header(_ level: Level) -> some View {
        HStack {
            Text("게임").text(34, .bold).accessibilityAddTraits(.isHeader)
            Button { page = .tv } label: {
                Image(systemName: tv.isOn ? "tv.fill" : "tv").text(19, .semibold)
                    .foregroundStyle(tv.isOn ? theme.onAccent : .white)
                    .frame(width: max(44, px(44)), height: max(44, px(44)))
                    .background(tv.isOn ? theme.accent : theme.control, in: Circle())
            }
            .buttonStyle(Springy())
            .accessibilityLabel("티비로 보기")
            .accessibilityValue(tv.isOn ? "연결됨" : "연결 안 됨")
            Spacer()
            Button { page = .level } label: {
                VStack(alignment: .trailing, spacing: px(6)) {
                    HStack(alignment: .firstTextBaseline, spacing: px(6)) {
                        Text("레벨 \(level.number)").text(17, .bold).monospacedDigit()
                        Text(level.title).text(15)
                    }
                    LevelBar(part: level.part).frame(width: px(176))
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(Springy())
        }
    }

    /// 나머지 게임. 네 개씩 옆으로 넘긴다.
    private func others(_ games: [GameEntry], newest: String?, _ level: Int) -> some View {
        let sheets = stride(from: 0, to: games.count, by: 4).map { Array(games[$0..<min($0 + 4, games.count)]) }
        return VStack(spacing: px(6)) {
            HStack(spacing: 0) {
                Text("다른 게임").text(18, .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                if sheets.count > 1 {
                    HStack(spacing: px(8)) {
                        ForEach(sheets.indices, id: \.self) { i in
                            Capsule().fill(i == sheet ? theme.accent : .white.opacity(0.3)).frame(width: px(i == sheet ? 20 : 9), height: px(9))
                        }
                    }
                    .animation(isStill ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: sheet)
                    .accessibilityElement()
                    .accessibilityLabel("쪽")
                    .accessibilityValue("\(sheets.count)쪽 가운데 \((sheet ?? 0) + 1)쪽")
                    .accessibilityAdjustableAction { way in
                        sheet = min(max((sheet ?? 0) + (way == .increment ? 1 : -1), 0), sheets.count - 1)
                    }
                }
            }
            .padding(.horizontal, px(4))
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(sheets.indices, id: \.self) { i in
                        VStack(spacing: px(10)) {
                            ForEach(Array(stride(from: 0, to: sheets[i].count, by: 2)), id: \.self) { row in
                                HStack(spacing: px(10)) {
                                    ForEach(sheets[i][row..<min(row + 2, sheets[i].count)]) {
                                        Tile(game: $0, isNew: $0.id == newest && $0.parts.allSatisfy { $0 == 0 }, level: level, page: $page)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, px(20))
                        .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $sheet)
            .scrollIndicators(.hidden)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, px(-20))
        }
    }
}

/// 다섯 단계 가운데 어디까지 왔는지.
private struct FiveBars: View {
    @Environment(\.theme) private var theme
    let parts: [Double]
    var height: CGFloat = 7

    var body: some View {
        HStack(spacing: px(5)) {
            ForEach(parts.indices, id: \.self) { i in
                Capsule().fill(.white.opacity(0.17))
                    .overlay(alignment: .leading) {
                        GeometryReader { area in Rectangle().fill(theme.accent).frame(width: area.size.width * parts[i]) }
                    }
                    .clipShape(Capsule())
            }
        }
        .frame(height: px(height))
        .accessibilityHidden(true)
    }
}

private struct Poster: View {
    @Environment(\.theme) private var theme
    let game: GameEntry
    let tag: String?
    let level: Int
    @Binding var page: Page

    var body: some View {
        Button { page = game.page } label: {
            VStack(spacing: 0) {
                GamePicture(picture: game.picture, level: level, moves: true)
                    .frame(minHeight: px(110), maxHeight: .infinity)
                    .overlay(alignment: .topLeading) { if let tag { Tag(text: tag, isBright: false).padding(px(14)) } }
                VStack(spacing: px(10)) {
                    HStack {
                        VStack(alignment: .leading, spacing: px(2)) {
                            Text(game.name).text(25, .bold)
                            Text(game.next.map { "\(game.unit) \(game.step)/\(game.parts.count) · 다음은 \($0)" } ?? "\(game.unit) \(game.parts.count)개를 모두 끝냈어요")
                                .text(16).foregroundStyle(theme.quiet).monospacedDigit()
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        Spacer(minLength: px(8))
                        Text("시작").text(17, .bold).fixedSize()
                            .foregroundStyle(theme.onAccent)
                            .padding(.horizontal, px(21))
                            .frame(minHeight: max(44, px(48)))
                            .background(theme.accent, in: Capsule())
                    }
                    FiveBars(parts: game.parts)
                }
                .padding(.horizontal, px(16))
                .padding(.top, px(11))
                .padding(.bottom, px(15))
            }
            .background(theme.card)
            .clipShape(RoundedRectangle(cornerRadius: px(28)))
        }
        .buttonStyle(Springy())
    }
}

private struct Tile: View {
    @Environment(\.theme) private var theme
    let game: GameEntry
    let isNew: Bool
    let level: Int
    @Binding var page: Page

    var body: some View {
        Button { page = game.page } label: {
            VStack(alignment: .leading, spacing: 0) {
                GamePicture(picture: game.picture, level: level, moves: false)
                    .frame(height: px(80))
                    .overlay(alignment: .topTrailing) { if isNew { Tag(text: "새 게임", isBright: true).padding(px(9)) } }
                VStack(alignment: .leading, spacing: 0) {
                    Text(game.name).text(17, .bold)
                    Text(game.next.map { "다음 \($0)" } ?? "모두 끝냈어요").text(14).foregroundStyle(theme.quiet).monospacedDigit()
                    FiveBars(parts: game.parts, height: 5).padding(.top, px(7))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, px(12))
                .padding(.top, px(7))
                .padding(.bottom, px(11))
            }
            .frame(maxWidth: .infinity)
            .background(theme.card)
            .clipShape(RoundedRectangle(cornerRadius: px(22)))
        }
        .buttonStyle(Springy())
    }
}

private struct Tag: View {
    @Environment(\.theme) private var theme
    let text: String
    let isBright: Bool

    var body: some View {
        Text(text).text(13, .bold)
            .foregroundStyle(isBright ? theme.onAccent : .white)
            .padding(.horizontal, px(9))
            .padding(.vertical, px(4))
            .background(isBright ? theme.accent : theme.base.opacity(0.88), in: RoundedRectangle(cornerRadius: px(10)))
    }
}

struct GamePicture: View {
    let picture: GameEntry.Picture
    let level: Int
    let moves: Bool

    var body: some View {
        switch picture {
        case .ski: photo("SkiPoster")
        case .run: photo("RunPoster")
        case .monster: MonsterScene(stage: Game.stages[0], level: level, moves: moves)
        }
    }

    private func photo(_ name: String) -> some View {
        Color.clear.overlay(alignment: .top) { Image(name).resizable().scaledToFill() }.clipped().accessibilityHidden(true)
    }
}

/// 세계의 풍경 속에 선 상대. `level`이 있으면 용사도 마주 선다.
private struct MonsterScene: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let stage: Game.Stage
    var level: Int?
    var moves = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill || !moves)) { timeline in
            Canvas(opaque: true) { context, size in
                let t = isStill || !moves ? 1 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                let theme = Theme.of(stage.world.id), floor = 480.0
                var pen = Pen(g: context)
                // 혼자 있을 때는 칸이 좁으므로 상대가 칸을 채우게 하고, 둘이면 너비에 맞춘다.
                let z = level == nil ? size.width / 78 : size.width / Pen.width
                pen.g.translateBy(x: level == nil ? size.width / 2 - 262 * z : 0, y: size.height - (level == nil ? size.height * 0.16 : 30 * z))
                pen.g.scaleBy(x: z, y: z)
                pen.g.translateBy(x: 0, y: -floor)
                theme.back(pen, theme.battle, t, 0)
                theme.arena(pen, floor + 4, t)
                pen.moved(262, floor) { stage.monsters[0].draw($0, theme.id, t) }
                if let level {
                    let size = 128.0
                    pen.moved(92, floor - size * 0.967 + size / 2) {
                        Figure.draw($0, theme, squat: (1 - cos(t * 2 * .pi / 2.8)) / 2, arms: 0, size: size, raised: true, level: level, time: t)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// 몬스터 대결의 세계와 스테이지를 고르는 화면. 스키의 산 고르기와 같은 틀이다.
struct StagesView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @EnvironmentObject private var tv: TV
    @Environment(\.theme) private var theme
    @Binding var page: Page
    @State private var chosen = 0

    static let grades = ["쉬움", "보통", "어려움", "힘듦", "최고"]
    private static let notes = ["말랑이가 사는 곳", "복어와 문어가 사는 곳", "번개 새가 나는 곳", "로봇이 지키는 곳", "용이 잠든 곳"]

    var body: some View {
        let records = library.records, stage = Game.stages[chosen], world = chosen / Game.size
        VStack(spacing: px(12)) {
            ZStack(alignment: .top) {
                worlds(world).ignoresSafeArea(edges: .top)
                VStack(spacing: px(4)) {
                    HStack {
                        Button { page = .game } label: {
                            Image(systemName: "xmark").font(.system(size: px(19), weight: .bold)).foregroundStyle(.white)
                                .frame(width: max(44, px(48)), height: max(44, px(48)))
                                .background(Color(0x10244f), in: RoundedRectangle(cornerRadius: px(16)))
                        }
                        .buttonStyle(Springy())
                        .accessibilityLabel("닫기")
                        Spacer()
                    }
                    .padding(.horizontal, px(12))
                    Text("어디로 떠날까요?").text(27, .bold).accessibilityAddTraits(.isHeader).allowsHitTesting(false)
                }
            }
            .frame(minHeight: px(220), maxHeight: .infinity)
            HStack(spacing: 0) {
                ForEach(Game.worlds.indices, id: \.self) { w in
                    VStack(spacing: 0) {
                        Text(Game.worlds[w].name)
                        Text("\(Game.stages[w * Game.size..<(w + 1) * Game.size].reduce(0) { $0 + $1.reps })개").monospacedDigit()
                    }
                    .text(13, w == world ? .bold : .regular)
                    .foregroundStyle(w == world ? theme.accent : theme.quiet)
                    .frame(maxWidth: .infinity)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityHidden(true)
            VStack(spacing: px(12)) {
                HStack(alignment: .firstTextBaseline, spacing: px(8)) {
                    Text(stage.world.name).text(20, .bold)
                    Text(Self.notes[world]).text(15)
                }
                stages(world, records)
                plan(stage)
                HStack(spacing: px(5)) {
                    Text("끝까지, 4초 안에, 고르게 하면 별").foregroundStyle(theme.quiet)
                    Text("★★★").foregroundStyle(theme.accent).accessibilityLabel("세 개")
                }
                .text(15)
                Button { live.start(stage.plan(library.settings)) } label: {
                    Text("출발").text(18, .bold)
                        .foregroundStyle(theme.onAccent)
                        .frame(maxWidth: .infinity, minHeight: px(56))
                        .background(theme.accent, in: RoundedRectangle(cornerRadius: px(18)))
                }
                .buttonStyle(Springy())
            }
            .padding(.horizontal, px(14))
            .padding(.bottom, px(4))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear {
            chosen = records.nextStage
            tv.stage = chosen
        }
        .onChange(of: chosen) { tv.stage = chosen }
        .onDisappear { tv.stage = nil }
        .ticks(chosen)
    }

    /// 그 세계에서 다음에 할 스테이지.
    private func go(_ world: Int) {
        let records = library.records, all = world * Game.size..<(world + 1) * Game.size
        chosen = all.first { records.stars[$0] == nil } ?? all.lowerBound
    }

    private func worlds(_ world: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(Game.worlds.indices, id: \.self) { w in
                let isOn = w == world
                Button { go(w) } label: {
                    MonsterScene(stage: Game.stages[w * Game.size], moves: isOn)
                        .saturation(isOn ? 1 : 0.8)
                        .overlay(Color(0x0e2148).opacity(isOn ? 0 : 0.42))
                        .overlay(alignment: .bottom) {
                            Text(Self.grades[w]).text(14, .bold).fixedSize()
                                .foregroundStyle(isOn ? theme.onAccent : .white)
                                .padding(.horizontal, px(8))
                                .padding(.vertical, px(3))
                                .background(isOn ? theme.accent : theme.base, in: RoundedRectangle(cornerRadius: px(10)))
                                .padding(.bottom, px(9))
                        }
                }
                .buttonStyle(.plain)
                .shadow(color: .black.opacity(isOn ? 0.5 : 0), radius: 12)
                .zIndex(isOn ? 1 : 0)
                .accessibilityLabel("\(Game.worlds[w].name), \(Self.grades[w])")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .overlay(alignment: .top) {
            LinearGradient(colors: [Color(0x0a1836, 0.9), Color(0x0a1836, 0.6), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: px(175)).allowsHitTesting(false)
        }
    }

    private func stages(_ world: Int, _ records: Records) -> some View {
        HStack(spacing: px(4)) {
            ForEach(world * Game.size..<(world + 1) * Game.size, id: \.self) { i in
                let isOn = i == chosen, stars = records.stars[i]
                Button { chosen = i } label: {
                    VStack(spacing: 0) {
                        Text(Game.stages[i].isBoss ? "대장" : "\(i % Game.size + 1)").text(18, .bold)
                        Text(stars.map { String(repeating: "★", count: $0) + String(repeating: "☆", count: 3 - $0) } ?? "\(Game.stages[i].reps)개")
                            .text(stars == nil ? 13 : 12, .semibold).monospacedDigit()
                            .foregroundStyle(stars == nil ? (isOn ? Color(0x4a5a7d) : theme.quiet) : isOn ? Color(0x8a5200) : theme.accent)
                    }
                    .foregroundStyle(isOn ? Color(0x10244f) : .white)
                    .frame(maxWidth: .infinity, minHeight: px(58))
                    .background(isOn ? .white : .clear, in: RoundedRectangle(cornerRadius: px(14)))
                }
                .buttonStyle(Springy())
                .accessibilityLabel(Game.stages[i].name + (Game.stages[i].isBoss ? ", 대장" : ""))
                .accessibilityValue(stars.map { "별 \($0)개" } ?? "스쿼트 \(Game.stages[i].reps)개")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(px(4))
        .background(theme.card, in: RoundedRectangle(cornerRadius: px(18)))
    }

    private func plan(_ stage: Game.Stage) -> some View {
        let count = stage.monsters.count, breaks = Double(count - 1), rest = Color(0x7fb6ee)
        let minutes = (Double(stage.reps) * 3 + stage.rest * breaks) / 60
        return VStack(alignment: .leading, spacing: px(9)) {
            HStack {
                Text("상대 \(count)명, 모두 \(stage.reps)개")
                Spacer()
                Text("약 \(max(1, Int(minutes.rounded())))분")
            }
            .text(17, .bold)
            GeometryReader { area in
                let gap = px(3), unit = (area.size.width - gap * breaks * 2) / (Double(stage.reps) * 3 + stage.rest / 2 * breaks)
                HStack(spacing: gap) {
                    ForEach(stage.monsters.indices, id: \.self) { i in
                        RoundedRectangle(cornerRadius: px(5)).fill(theme.accent).frame(width: Double(stage.monsters[i].reps) * 3 * unit)
                        if i < count - 1 { Capsule().fill(rest).frame(width: stage.rest / 2 * unit, height: px(8)) }
                    }
                }
            }
            .frame(height: px(24))
            .accessibilityHidden(true)
            HStack(spacing: px(3)) {
                ForEach(stage.monsters.indices, id: \.self) { i in
                    VStack(spacing: 0) {
                        Text(stage.monsters[i].name).text(14)
                        Text("\(stage.monsters[i].reps)개").text(15, .bold)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            HStack(spacing: px(14)) {
                key(theme.accent, "스쿼트")
                key(rest, "쉬기 \(Int(stage.rest))초")
            }
        }
        .monospacedDigit()
        .padding(.horizontal, px(15))
        .padding(.vertical, px(13))
        .background(theme.card, in: RoundedRectangle(cornerRadius: px(20)))
    }

    private func key(_ color: Color, _ name: String) -> some View {
        HStack(spacing: px(6)) {
            RoundedRectangle(cornerRadius: px(3)).fill(color).frame(width: px(11), height: px(11))
            Text(name).text(14).foregroundStyle(theme.quiet)
        }
    }
}
