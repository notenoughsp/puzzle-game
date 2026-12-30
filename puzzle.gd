extends RefCounted
## Rules of one level. No drawing here, so the solver and the game share it.
##
## State: Vector3i(left tile, right tile, right turn).
## A door is open while the figure in the OTHER world stands on its button.

const Board = preload("res://board.gd")
const WORLD_RADIUS := 7

static var _hyper # shared, the same for every level

var left
var right
var floor_l := {}
var floor_r := {}
var start := Vector3i.ZERO
var exit_l := -1
var exit_r := -1
var button_l := -1 # opens door_r
var button_r := -1 # opens door_l
var door_l := -1
var door_r := -1


static func hyper():
	if _hyper == null:
		_hyper = Board.hyperbolic(WORLD_RADIUS)
	return _hyper


static func from_dict(d: Dictionary):
	var p = new()
	p.left = Board.flat(int(d.w), int(d.h))
	p.right = hyper()
	for t in d.floor_l:
		p.floor_l[int(t)] = true
	for t in d.floor_r:
		p.floor_r[int(t)] = true
	p.start = Vector3i(int(d.start_l), 0, 0)
	for k in ["exit_l", "exit_r", "button_l", "button_r", "door_l", "door_r"]:
		p.set(k, int(d.get(k, -1)))
	return p


func open_l(s: Vector3i) -> bool:
	return button_r >= 0 and s.y == button_r


func open_r(s: Vector3i) -> bool:
	return button_l >= 0 and s.x == button_l


func can_l(s: Vector3i, d: int) -> bool:
	var n: int = left.adj[s.x * 4 + d]
	return n >= 0 and floor_l.has(n / 4) and (n / 4 != door_l or open_l(s))


func can_r(s: Vector3i, d: int) -> bool:
	var n: int = right.adj[s.y * 4 + (d + s.z) % 4]
	return n >= 0 and floor_r.has(n / 4) and (n / 4 != door_r or open_r(s))


func step(s: Vector3i, d: int) -> Vector3i:
	var out := s
	if can_l(s, d):
		out.x = left.adj[s.x * 4 + d] / 4
	if can_r(s, d):
		var n: int = right.adj[s.y * 4 + (d + s.z) % 4]
		out.y = n / 4
		out.z = posmod(n % 4 - d - 2, 4)
	return out


func won(s: Vector3i) -> bool:
	return s.x == exit_l and s.y == exit_r


## Breadth first over everything reachable: state -> [previous state, direction, distance].
func explore() -> Dictionary:
	var seen := {start: [start, -1, 0]}
	var queue: Array[Vector3i] = [start]
	var i := 0
	while i < queue.size():
		var s := queue[i]
		i += 1
		for d in 4:
			var n := step(s, d)
			if not seen.has(n):
				seen[n] = [s, d, seen[s][2] + 1]
				queue.append(n)
	return seen


static func path_to(seen: Dictionary, s: Vector3i) -> String:
	var out := ""
	while seen[s][1] >= 0:
		out = "URDL"[seen[s][1]] + out
		s = seen[s][0]
	return out


func solve() -> String:
	var seen := explore()
	for s in seen: # insertion order is distance order
		if won(s):
			return path_to(seen, s)
	return "-"
