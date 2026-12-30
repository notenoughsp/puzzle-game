extends SceneTree
## godot --headless --path . -s tools/test.gd

const Board = preload("res://board.gd")
const Puzzle = preload("res://puzzle.gd")

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ", what)


func _init() -> void:
	var h = Puzzle.hyper()
	var f = Board.flat(4, 4)
	print("hyperbolic tiles ", h.count)
	check(f.ring(5, 0).size() == 4, "flat corner has 4 tiles")
	for t in h.count:
		if h.depth[t] <= 2:
			for e in 4:
				check(h.ring(t, e).size() == 5, "corner of tile %d has 5 tiles" % t)
		for e in 4:
			var n: int = h.adj[t * 4 + e]
			if n >= 0:
				check(h.adj[n] == t * 4 + e, "edge %d/%d is symmetric" % [t, e])
				# Tile, turn and the drawn position must agree after every step.
				var k := posmod(n % 4 - e - 2, 4)
				var want: Array = Board.mul(h.frames[t], Board.move(e, Board.STEP))
				var have: Array = Board.mul(h.frames[n / 4], Board.rot(-k * PI / 2.0))
				for z in [Vector2.ZERO, Vector2(0.3, 0.1)]:
					check(Board.apply(want, z).distance_to(Board.apply(have, z)) < 1e-5, "frame %d/%d" % [t, e])
	var levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	check(levels.size() == 12, "twelve levels")
	for l in levels:
		var p = Puzzle.from_dict(l)
		var s: Vector3i = p.start
		check(not p.won(s), l.name + " is not solved at the start")
		for c in l.solution:
			s = p.step(s, "URDL".find(c))
		check(p.won(s), l.name + " stored solution works")
		check(p.solve().length() == l.solution.length(), l.name + " solution is shortest")
		print(l.name, ": ", l.solution)
	print("FAILED %d" % failed if failed else "ALL OK")
	quit(1 if failed else 0)
