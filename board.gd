extends RefCounted
## A board of square tiles, either flat (4 per corner) or hyperbolic (5 per corner).
##
## Directions: 0 up, 1 right, 2 down, 3 left. adj[t * 4 + e] is the edge reached by
## leaving tile t through edge e, stored as t2 * 4 + back_edge, or -1.
## A figure has a tile and a turn k: moving in screen direction d leaves through
## edge (d + k) % 4. Only the hyperbolic board ever changes k.
##
## Hyperbolic isometries are [ar, ai, br, bi], meaning z -> (a z + b) / (b* z + a*)
## on the Poincare disk. Plain floats are used because Vector2 is only 32 bit.

var adj := PackedInt32Array()
var count := 0
var width := 0 # flat only
var height := 0
var frames: Array = [] # hyperbolic only
var depth := PackedInt32Array()
var centers := PackedVector2Array()

static var STEP: float = 2.0 * acosh(cos(PI / 5.0) / sin(PI / 4.0))
static var CORNER: float = tanh(0.5 * acosh(1.0 / tan(PI / 5.0)))


static func flat(w: int, h: int):
	var b = new()
	b.width = w
	b.height = h
	b.count = w * h
	for t in b.count:
		var x: int = t % w
		var y: int = t / w
		b.adj.append((t - w) * 4 + 2 if y > 0 else -1)
		b.adj.append((t + 1) * 4 + 3 if x < w - 1 else -1)
		b.adj.append((t + w) * 4 + 0 if y < h - 1 else -1)
		b.adj.append((t - 1) * 4 + 1 if x > 0 else -1)
	return b


static func hyperbolic(radius: int):
	var b = new()
	var cells := {}
	b.frames.append([1.0, 0.0, 0.0, 0.0])
	b.depth.append(0)
	cells[Vector2i.ZERO] = 0
	var t := 0
	while t < b.frames.size():
		for e in 4:
			var m := mul(b.frames[t], move(e, STEP))
			var c := center(m)
			var cell := Vector2i(roundi(c.x * 1e5), roundi(c.y * 1e5))
			var hit := -1
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					hit = maxi(hit, cells.get(cell + Vector2i(dx, dy), -1))
			if hit < 0:
				if b.depth[t] >= radius:
					b.adj.append(-1)
					continue
				hit = b.frames.size()
				cells[cell] = hit
				b.frames.append(m)
				b.depth.append(b.depth[t] + 1)
			var rel := mul(inv(b.frames[hit]), m)
			var quarter := roundi(2.0 * atan2(rel[1], rel[0]) / (PI / 2.0))
			b.adj.append(hit * 4 + posmod(e + 2 - quarter, 4))
		t += 1
	b.count = b.frames.size()
	for m in b.frames:
		b.centers.append(center(m))
	return b


## The tiles met when circling the corner between edges e and e + 1 of tile t.
func ring(t: int, e: int) -> PackedInt32Array:
	var out := PackedInt32Array([t])
	var edge := e
	while true:
		var n := adj[out[-1] * 4 + edge]
		if n < 0:
			return PackedInt32Array()
		if n / 4 == t:
			return out
		out.append(n / 4)
		edge = (n % 4 + 3) % 4
	return out


static func angle(d: int) -> float:
	return PI / 2.0 - d * PI / 2.0


static func rot(phi: float) -> Array:
	return [cos(phi / 2.0), sin(phi / 2.0), 0.0, 0.0]


static func move(d: int, dist: float) -> Array:
	var s := sinh(dist / 2.0)
	return [cosh(dist / 2.0), 0.0, s * cos(angle(d)), s * sin(angle(d))]


static func mul(p: Array, q: Array) -> Array:
	return [
		p[0] * q[0] - p[1] * q[1] + p[2] * q[2] + p[3] * q[3],
		p[0] * q[1] + p[1] * q[0] + p[3] * q[2] - p[2] * q[3],
		p[0] * q[2] - p[1] * q[3] + p[2] * q[0] + p[3] * q[1],
		p[0] * q[3] + p[1] * q[2] + p[3] * q[0] - p[2] * q[1],
	]


static func inv(p: Array) -> Array:
	return [p[0], -p[1], -p[2], -p[3]]


static func apply(m: Array, z: Vector2) -> Vector2:
	var nr: float = m[0] * z.x - m[1] * z.y + m[2]
	var ni: float = m[0] * z.y + m[1] * z.x + m[3]
	var dr: float = m[2] * z.x + m[3] * z.y + m[0]
	var di: float = m[2] * z.y - m[3] * z.x - m[1]
	var n := dr * dr + di * di
	return Vector2((nr * dr + ni * di) / n, (ni * dr - nr * di) / n)


static func center(m: Array) -> Vector2:
	return apply(m, Vector2.ZERO)
