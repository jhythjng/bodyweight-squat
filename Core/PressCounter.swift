import Foundation

/// 손목 움직임을 초당 50번 받아 컬 앤 아놀드 프레스를 센다. 스쿼트 규칙과는 따로다.
///
/// 팔을 내린 자세에서 팔뚝이 뒤집힐 만큼 말아 올리고(컬), 이어서 머리 위까지 밀어 올리면(프레스) 한 개다.
/// 팔뚝만 접으면 손목이 50cm쯤, 끝까지 밀면 1m쯤 올라간다. 그 사이에서 갈라 컬만 한 것은 세지 않는다.
/// 팔을 다시 내려야 다음 한 개를 센다. 상수는 팔 길이로 어림한 값이고, 실제 덤벨 기록으로 맞춘 것은 아니다.
struct PressCounter {
    private static let turn = 100.0 // 도. 팔뚝이 이만큼 돌아야 말아 올린 것이다.
    private static let full = 0.7 // m. 팔을 내린 자리에서 이만큼 올라가야 끝까지 민 것이다.
    private static let half = 0.3 // m. 컬만 하고 내렸다고 보는 가장 낮은 높이
    private static let step = 1 / SquatCounter.hz

    /// 끝까지 밀지 않고 내린 횟수.
    private(set) var halves = 0

    /// 팔을 내리고 있을 때의 중력 방향.
    private var down: Vector?
    private var gravity = Vector(x: 0, y: 0, z: 0)
    /// 팔을 내린 자리에서 잰 높이와 속도. 가속도를 더해 가므로 멈출 때마다 어긋난 것을 바로잡는다.
    private var height = 0.0, speed = 0.0
    /// 속도가 0이었던 때부터 지난 시간(초).
    private var since = 0.0
    private var fastest = 0.0, slowest = 0.0
    private var highest = 0.0, turned = 0.0
    private var still = 0.0
    private var smooth = Vector(x: 0, y: 0, z: 0)
    /// 센서가 늘 틀리는 만큼(m/s²). 가만히 있을 때와, 팔을 내린 때부터 다시 내린 때까지 속도가 남은 만큼으로 안다.
    private var error = 0.0
    /// 팔을 내린 때부터 더한 속도와 시간.
    private var total = 0.0, spent = 0.0
    /// 팔을 들기 시작한 뒤 지난 시간(초). 덤벨 없이 팔만 휙 드는 것은 이보다 빠르다.
    private var lifting = 0.0
    /// 팔뚝이 내린 쪽으로 가장 가까이, 또 가장 멀리 간 각도. 되돌아서는 때를 안다.
    private var near = 180.0, far = 0.0
    /// 이번에 올린 것을 이미 셌다. 팔을 내리면 지운다.
    private var isCounted = false

    /// - Returns: 이번 값에서 한 개가 완성되었으면 true.
    mutating func add(acceleration: Vector, gravity now: Vector) -> Bool {
        guard down != nil else {
            gravity = now
            down = now
            return false
        }
        let old = gravity
        gravity = gravity + (now - gravity) * 0.35
        // SquatCounter와 같이, 중력 방향과 곱하면 위쪽이 양수가 된다.
        let up = acceleration.dot(now) * 9.81
        speed += (up - error) * Self.step
        total += up * Self.step
        spent += Self.step
        height += speed * Self.step
        since += Self.step
        // 무거운 것을 들고 떨리는 손은 가만히 있는 것으로 본다.
        smooth = smooth + (acceleration - smooth) * 0.25
        let isQuiet = smooth.length < 0.035 && gravity.angle(to: old) < 0.25
        still = isQuiet ? still + Self.step : 0
        if still > 0.3, abs(up) < 0.3 { error += (up - error) * 0.03 }

        // 한참 가만히 있으면 속도가 남아 보여도 센서 오차다.
        if still > 1.2 || still > 0.5 && abs(speed) < 0.3 || still > 0.24 && abs(speed) < 0.12 {
            height -= speed * since / 2
            rest()
            settle()
        } else if fastest > 0.2, speed <= 0 {
            rest()
        } else if slowest < -0.2, speed >= 0 {
            rest()
            settle()
        }
        fastest = max(fastest, speed)
        slowest = min(slowest, speed)

        guard let down else { return false }
        let angle = gravity.angle(to: down)
        lifting = angle < 15 ? 0 : lifting + Self.step
        if spent > 3, turned < 60, angle < 12 {
            // 아직 팔을 내리고 있다. 걷거나 덤벨을 고쳐 잡는 동안 어긋남이 쌓이지 않게 조금씩 잊는다.
            speed *= 0.95
            height *= 0.95
            self.down = down + (gravity - down) * 0.01
        } else if abs(height) > 1.8 {
            // 팔 길이를 넘었으니 잘못 잰 것이다.
            rest()
            begin()
            return false
        }
        turned = max(turned, angle)
        if turned > Self.turn {
            // 팔을 다 내리고 다시 올리기 시작하는 때. 속도가 0이라 여기서부터 새로 재면 어긋남이 쌓이지 않는다.
            near = min(near, angle)
            if near < 60, angle > near + 2 {
                rest()
                lower()
                return false
            }
            // 처음부터 덤벨을 어깨에 올리고 있었다. 내린 자리가 이제야 나왔다.
            far = max(far, angle)
            if !isCounted, highest < Self.half, height < 0.1, angle < far - 2 {
                rest()
                begin()
                return false
            }
        }
        // 지금 멈춘다고 보고 어긋난 만큼 뺀 높이.
        let real = height - max(0, speed) * since / 2
        highest = max(highest, real)
        guard !isCounted, angle > Self.turn, isFlipped, real > Self.full, speed < 0.5 * max(fastest, 0.3) else { return false }
        // 덤벨을 들고는 이렇게 빨리 밀 수 없다. 팔만 휙 든 것이다.
        isCounted = true
        return lifting > 0.8
    }

    /// 손목에 찬 워치의 x축은 팔뚝을 따라간다. 내렸을 때와 밀었을 때 팔뚝의 위아래가 바뀌어야 한다.
    private var isFlipped: Bool { down.map { abs($0.x) > 0.6 && abs(gravity.x) > 0.7 && $0.x * gravity.x < 0 } ?? false }

    private mutating func rest() {
        speed = 0
        since = 0
        fastest = 0
        slowest = 0
    }

    /// 내려오다 멈췄거나 가만히 있다. 팔을 다 내린 것이면 여기서부터 새로 잰다.
    private mutating func settle() {
        guard let down else { return }
        let angle = gravity.angle(to: down)
        if turned > Self.turn {
            if still > 0.2, angle < (still > 0.5 ? 60 : 25) { return lower() }
            // 한 개를 세고 위나 어깨 앞에서, 또는 말아 올리고 어깨 앞에서 쉬는 중이다.
            if isCounted || highest > Self.half || height > 0.1 || angle < 60 { return }
        } else if height > 0.22, angle > 60 { return }
        begin()
    }

    /// 한 번 올렸던 팔을 다 내렸다.
    private mutating func lower() {
        if !isCounted, highest > Self.half { halves += 1 }
        if spent > 1 { error += (min(0.2, max(-0.2, total / spent)) - error) * 0.5 }
        begin()
    }

    private mutating func begin() {
        down = gravity
        isCounted = false
        height = 0
        highest = 0
        turned = 0
        total = 0
        spent = 0
        near = 180
        far = 0
    }
}

/// 운동에 맞는 규칙으로 센다.
struct RepCounter {
    private var squat = SquatCounter()
    private var press: PressCounter?

    init(_ move: Plan.Move?) { press = move == .press ? PressCounter() : nil }

    /// 끝까지 하지 않아 세지 않은 횟수. 스쿼트에서는 늘 0이다.
    var halves: Int { press?.halves ?? 0 }

    mutating func add(acceleration: Vector, gravity: Vector) -> Bool {
        guard press != nil else { return squat.add(acceleration: acceleration, gravity: gravity) }
        return press!.add(acceleration: acceleration, gravity: gravity)
    }
}
