extends SceneTree
## Searches random boards and keeps the best level per slot. Writes res://levels.json.
## godot --headless --path . -s tools/make_levels.gd -- N    searches part N (0 to 7)
## godot --headless --path . -s tools/make_levels.gd         joins the parts
## Parts do not depend on each other, so they can run at the same time. Part 0 holds
## levels 1 to 5, every later part one level. Each part has its own seed.

const PARTS := 8

const Puzzle = preload("res://puzzle.gd")

const SLOTS = [
	{name = "Drift apart", w = 3, h = 3, holes = 2, rings = 2, buttons = 0, len = [6, 7], tries = 300,
		hint = "A wall stops only the figure that hits it. Use that to shift them against each other."},
	{name = "The long way round", w = 4, h = 3, holes = 3, rings = 3, buttons = 0, len = [10, 12], tries = 500,
		hint = "Circling a corner turns the right world. The same key then leads somewhere new."},
	{name = "Hold the door", w = 4, h = 3, holes = 2, rings = 3, buttons = 1, len = [9, 12], tries = 700,
		hint = "A door is open only while the other figure stands on the button."},
	{name = "Hand in hand", w = 4, h = 4, holes = 4, rings = 4, buttons = 2, len = [14, 20], tries = 1200,
		hint = "Each world now holds a door for the other."},
	{name = "Side streets", w = 5, h = 3, holes = 4, rings = 3, buttons = 0, len = [12, 14], tries = 500,
		hint = "No doors here. Watch where the right world has turned to."},
	{name = "Other hand", w = 4, h = 4, holes = 5, rings = 3, buttons = 1, mirror = true, len = [12, 15], tries = 700,
		hint = "This time the right figure holds the door."},
	{name = "Detour", w = 4, h = 4, holes = 5, rings = 5, buttons = 0, len = [12, 18], tries = 400,
		hint = "The nearest way is rarely the one that suits both."},
	{name = "Doorstep", w = 5, h = 4, holes = 6, rings = 4, buttons = 1, len = [14, 19], tries = 400,
		hint = "A figure may stay in a doorway after the door has closed."},
	{name = "Two keys", w = 4, h = 4, holes = 4, rings = 5, buttons = 2, len = [15, 23], tries = 2500,
		hint = "Two doors again. Which one has to open first?"},
	{name = "Far corner", w = 5, h = 4, holes = 7, rings = 5, buttons = 1, mirror = true, len = [16, 25], tries = 400,
		hint = "Tiles near the rim look tiny, but they are as large as all the others."},
	{name = "In step", w = 5, h = 4, holes = 6, rings = 6, buttons = 2, len = [17, 32], tries = 2500,
		hint = "The last one. Everything at once."},
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		join()
		return
	var part := int(args[0])
	seed(4545 + part)
	var hyper = Puzzle.hyper()
	var levels := []
	if part == 0:
		var ring: PackedInt32Array = hyper.ring(0, 0)
		var first := {
			name = "Once around", w = 2, h = 2, floor_l = [0, 1, 2, 3],
			floor_r = Array(ring), start_l = 2, exit_l = 2, exit_r = ring[-1],
			hint = "Left, 4 tiles meet at a corner. Right, it is 5. Bring both figures to their rings.",
		}
		first.solution = Puzzle.from_dict(first).solve()
		levels.append(first)
	for slot in (SLOTS.slice(0, 4) if part == 0 else [SLOTS[part + 3]]):
		var best := {}
		var best_score := -INF
		for i in slot.tries:
			var c := candidate(slot, hyper)
			if not c.is_empty() and c.score > best_score:
				best_score = c.score
				best = c
		if best.is_empty():
			print("NO LEVEL for ", slot.name)
			quit(1)
			return
		best.erase("score")
		best.name = slot.name
		best.hint = slot.hint
		levels.append(best)
		print(slot.name, " ", best.solution, " len ", best.solution.length(), " score ", best_score)
	FileAccess.open("res://build/part_%d.json" % part, FileAccess.WRITE).store_string(JSON.stringify(levels))
	quit()


func join() -> void:
	var levels := []
	for i in PARTS:
		levels.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://build/part_%d.json" % i)))
	FileAccess.open("res://levels.json", FileAccess.WRITE).store_string(JSON.stringify(levels, "\t"))
	print(levels.size(), " levels")
	quit()


func candidate(slot: Dictionary, hyper) -> Dictionary:
	var floor_l := range(slot.w * slot.h)
	for i in slot.holes:
		floor_l.remove_at(randi() % floor_l.size())
	var set_r := {}
	for t in hyper.ring(0, randi() % 4):
		set_r[t] = true
	var guard := 0
	var rings := 1
	while rings < slot.rings and guard < 50:
		guard += 1
		var t: int = set_r.keys().pick_random()
		if hyper.depth[t] > 2:
			continue
		var before := set_r.size()
		for r in hyper.ring(t, randi() % 4):
			set_r[r] = true
		if set_r.size() > before:
			rings += 1
	var floor_r := set_r.keys()
	floor_r.sort()
	var d := {w = slot.w, h = slot.h, floor_l = floor_l, floor_r = floor_r,
		start_l = floor_l.pick_random(), exit_l = -1, exit_r = -1}
	var taken_l := [d.start_l]
	var taken_r := [0]
	var mirror: bool = slot.get("mirror", false) # a single door goes to the left world
	if slot.buttons >= 2 or (slot.buttons == 1 and not mirror):
		d.button_l = take(floor_l, taken_l)
		d.door_r = take(floor_r, taken_r)
	if slot.buttons >= 2 or mirror:
		d.button_r = take(floor_r, taken_r)
		d.door_l = take(floor_l, taken_l)
	var p = Puzzle.from_dict(d)
	var seen: Dictionary = p.explore()

	# Every tile of the board should be reachable, otherwise it is dead decoration.
	var got_l := {}
	var got_r := {}
	var first := {} # exit pair -> nearest state
	for s in seen:
		got_l[s.x] = true
		got_r[s.y] = true
		var pair := Vector2i(s.x, s.y)
		if not first.has(pair):
			first[pair] = s
	if got_l.size() < floor_l.size() or got_r.size() < floor_r.size():
		return {}

	# Pairs that can be reached without each door: such exits would ignore the button.
	var skip := []
	for button in ["button_l", "button_r"]:
		if d.has(button):
			p.set(button, -1)
			var pairs := {}
			for s in p.explore():
				pairs[Vector2i(s.x, s.y)] = true
			skip.append(pairs)
			p.set(button, d[button])

	var best := Vector2i(-1, -1)
	var best_score := -INF
	var best_path := ""
	for pair in first:
		var length: int = seen[first[pair]][2]
		if length < slot.len[0] or length > slot.len[1]:
			continue
		if pair.x in taken_l.slice(1) or pair.y in taken_r.slice(1):
			continue
		if skip.any(func(x): return x.has(pair)):
			continue
		var path: String = Puzzle.path_to(seen, first[pair])
		var score := rate(p, path)
		if score > best_score:
			best_score = score
			best = pair
			best_path = path
	if best.x < 0:
		return {}
	d.exit_l = best.x
	d.exit_r = best.y
	d.solution = best_path
	d.score = best_score
	return d


func take(tiles: Array, taken: Array) -> int:
	while true:
		var t: int = tiles.pick_random()
		if t not in taken:
			taken.append(t)
			return t
	return -1


## Reward one-sided bumps, turns of the right world and varied keys; dislike repeats.
func rate(p, path: String) -> float:
	var s: Vector3i = p.start
	var score := path.length() * 0.5
	var bumps := 0
	var turns := 0
	for i in path.length():
		var d := "URDL".find(path[i])
		if p.can_l(s, d) != p.can_r(s, d):
			bumps += 1
		var n: Vector3i = p.step(s, d)
		if n.z != s.z:
			turns += 1
		if i > 0 and path[i] == path[i - 1]:
			score -= 0.4
		s = n
	return score + mini(bumps, 5) + 1.5 * mini(turns, 4)
