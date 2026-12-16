class_name NetLerp
extends RefCounted
## 멀티: 받은 위치를 "보낸 시각"과 함께 모아 두었다가, 조금 늦은 시각(render_t)의 자리를 고르게 이어서 그려요.
## 받는 간격이 들쭉날쭉해도(몰려 오거나 끊겨도) 캐릭터·몬스터가 뚝뚝 끊기거나 순간이동하지 않게.

const TELEPORT := 520.0    # 두 기록 사이가 이보다 멀면 이어 그리지 않고 옮겨요 (포털·순간이동 스킬)
const EXTRA := 0.05        # 기록이 모자라면 이 시간까지만 이동 방향으로 미리 그려요 (길면 멈출 때 지나쳤다 돌아와 덜덜거려요)

var buf: Array = []        # [보낸 시각(초), 자리]


func push(t: float, p: Vector2) -> void:
	if not buf.is_empty() and t <= float(buf[-1][0]):
		return
	buf.append([t, p])
	if buf.size() > 14:
		buf.pop_front()


func empty() -> bool:
	return buf.is_empty()


func sample(rt: float) -> Vector2:
	var n := buf.size()
	if n == 0:
		return Vector2.ZERO
	if rt <= float(buf[0][0]):
		return buf[0][1]
	for i in range(n - 1, 0, -1):
		var a: Array = buf[i - 1]
		if rt >= float(a[0]):
			var b: Array = buf[i]
			var pa: Vector2 = a[1]
			if i == n - 1 and rt > float(b[0]):
				break
			var pb: Vector2 = b[1]
			var span := maxf(0.001, float(b[0]) - float(a[0]))
			var k := (rt - float(a[0])) / span
			if pa.distance_to(pb) > TELEPORT:
				return pa if k < 0.5 else pb
			return pa.lerp(pb, k)
	# 마지막 기록보다 늦은 시각: 잠깐만 이동 방향으로
	var l: Array = buf[n - 1]
	var lp: Vector2 = l[1]
	if n >= 2:
		var q: Array = buf[n - 2]
		var qp: Vector2 = q[1]
		var dt := float(l[0]) - float(q[0])
		if dt > 0.001 and dt < 0.4 and qp.distance_to(lp) < TELEPORT:
			return lp + (lp - qp) / dt * minf(rt - float(l[0]), EXTRA)
	return lp
