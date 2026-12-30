extends Node2D
## Split screen view and input. One key press moves both figures.

const Board = preload("res://board.gd")
const Puzzle = preload("res://puzzle.gd")

const MOVE_TIME := 0.17
const TRAIL := 14
const LEFT_CENTER := Vector2(330, 375)
const RIGHT_CENTER := Vector2(935, 375)
const DISK := 285.0

const BG := Color("10121b")
const SAVE := "user://progress.json"
const PANEL := Color("171a27")
const GRID := Color("262b3f")
const TEXT := Color("e8eaf2")
const MUTED := Color("949bb3")
const AMBER := Color("ffb454")
const TEAL := Color("4fd6c4")
const FLOOR_L := Color("4a4133")
const FLOOR_R := Color("2b4a50")
const DOOR := Color("e0607e")
const KEYS := {
	KEY_UP: 0, KEY_W: 0, KEY_RIGHT: 1, KEY_D: 1,
	KEY_DOWN: 2, KEY_S: 2, KEY_LEFT: 3, KEY_A: 3,
}

var font: Font = ThemeDB.fallback_font
var levels: Array
var index := 0
var level: Dictionary
var puzzle
var history: Array[Vector3i] = [] # includes the current state
var moves: Array[int] = []
var facing := 1

var anim := 1.0 # 1 = at rest
var anim_dir := 0
var anim_from := Vector3i.ZERO
var queued := -1

var outline := PackedVector2Array() # hyperbolic tile, a bit smaller than its cell
var cell := 62.0
var best := {} # level name -> fewest moves
var shot_dir := OS.get_environment("PUZZLE_SHOT") # set only for checking, see take_shots
var slowest_draw := 0 # microseconds, printed by the screenshot run


func _ready() -> void:
	levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	outline = tile_outline(0.93)
	if shot_dir:
		take_shots()
		return
	load_progress()
	var first := 0
	while first < levels.size() - 1 and best.has(levels[first].name):
		first += 1
	load_level(first)


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if data is Dictionary:
		best = data


func record_win() -> void:
	best[level.name] = mini(moves.size(), int(best.get(level.name, moves.size())))
	if shot_dir:
		return
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(best))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in levels.size():
			if level_box(i).has_point(event.position):
				load_level(i)


func load_level(i: int) -> void:
	index = i
	level = levels[i]
	puzzle = Puzzle.from_dict(level)
	cell = minf(116.0, 440.0 / maxf(level.w, level.h))
	restart()


func restart() -> void:
	history = [puzzle.start]
	moves.clear()
	anim = 1.0
	queued = -1
	queue_redraw()


func state() -> Vector3i:
	return history[-1]


func solved() -> bool:
	return anim >= 1.0 and puzzle.won(state())


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	var key: int = event.physical_keycode
	if event.keycode == KEY_Z or key == KEY_BACKSPACE: # Z by label, so it works on QWERTZ
		undo()
	elif event.echo:
		return
	elif KEYS.has(key):
		press(KEYS[key])
	elif key == KEY_R:
		restart()
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and solved():
		load_level((index + 1) % levels.size())
	elif key == KEY_PAGEDOWN:
		load_level((index + 1) % levels.size())
	elif key == KEY_PAGEUP:
		load_level(posmod(index - 1, levels.size()))
	elif key == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func undo() -> void:
	anim = 1.0
	queued = -1
	if history.size() > 1:
		history.pop_back()
		moves.pop_back()
	queue_redraw()


func press(d: int) -> void:
	if anim < 1.0:
		queued = d
		return
	if solved():
		return
	facing = d
	anim_from = state()
	anim_dir = d
	anim = 0.0
	var next: Vector3i = puzzle.step(anim_from, d)
	if next != anim_from: # a double bump is not a move
		history.append(next)
		moves.append(d)


func _process(delta: float) -> void:
	if anim >= 1.0:
		return
	anim = minf(1.0, anim + delta / MOVE_TIME)
	if solved():
		record_win()
	if anim >= 1.0 and queued >= 0:
		var d := queued
		queued = -1
		press(d)
	queue_redraw()


## How far along the current step a figure is, in tiles. Bumps go out and back.
func progress(moved: bool) -> float:
	return smoothstep(0.0, 1.0, anim) if moved else sin(anim * PI) * 0.14


func _draw() -> void:
	draw_left()
	var began := Time.get_ticks_usec()
	draw_right()
	slowest_draw = maxi(slowest_draw, Time.get_ticks_usec() - began)
	draw_hud()


# --- flat world -------------------------------------------------------------

func flat_pos(t: int) -> Vector2:
	var w := int(level.w)
	return LEFT_CENTER + cell * Vector2(t % w - (w - 1) / 2.0, t / w - (level.h - 1) / 2.0)


func draw_left() -> void:
	draw_rect(Rect2(LEFT_CENTER - Vector2(DISK, DISK), Vector2(DISK, DISK) * 2.0), PANEL)
	var s := state()
	for t in puzzle.left.count:
		var p := flat_pos(t)
		var r := Rect2(p - Vector2.ONE * cell * 0.47, Vector2.ONE * cell * 0.94)
		if puzzle.floor_l.has(t):
			draw_rect(r, FLOOR_L)
		else:
			draw_rect(r, GRID, false, 1.5, true)
		var mark := func(v: Vector2) -> Vector2: return p + Vector2(v.x, -v.y) * cell
		draw_marks(mark, t, puzzle.exit_l, puzzle.button_l, puzzle.door_l, puzzle.open_l(s), s.x, AMBER)

	var states := trail_states()
	for i in range(1, states.size()):
		if states[i].x != states[i - 1].x:
			var fade := float(i) / states.size()
			draw_line(flat_pos(states[i - 1].x), flat_pos(states[i].x), Color(AMBER, 0.6 * fade), 4.0, true)

	var pos := flat_pos(s.x)
	if anim < 1.0:
		var v := Vector2.from_angle(-Board.angle(anim_dir)) * cell
		pos = flat_pos(anim_from.x) + v * progress(s.x != anim_from.x)
	else:
		for d in 4:
			var arrow := func(v: Vector2) -> Vector2: return pos + Vector2(v.x, -v.y) * cell
			draw_arrow(arrow, d, puzzle.can_l(s, d), AMBER)
	draw_figure(pos, AMBER, cell * 0.25)


# --- hyperbolic world -------------------------------------------------------

func to_screen(z: Vector2) -> Vector2:
	return RIGHT_CENTER + Vector2(z.x, -z.y) * DISK


## A point in tile units (a tile spans -0.5..0.5) to the disk around the tile's center.
## Straight lines in the Klein model are the straight lines of this world.
static func local(v: Vector2) -> Vector2:
	var k := v * 2.0 * klein_edge()
	return k / (1.0 + sqrt(1.0 - k.length_squared()))


static func klein_edge() -> float:
	return tanh(Board.STEP / 2.0)


static func tile_outline(size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]
	for i in 4:
		for j in 6:
			out.append(local(c[i].lerp(c[(i + 1) % 4], j / 6.0) * size))
	return out


func figure_frame(s: Vector3i) -> Array:
	return Board.mul(puzzle.right.frames[s.y], Board.rot(-s.z * PI / 2.0))


func draw_right() -> void:
	draw_circle(RIGHT_CENTER, DISK, PANEL, true, -1.0, true)
	var s := state()
	var me := figure_frame(s)
	if anim < 1.0:
		var dist: float = Board.STEP * progress(s.y != anim_from.y)
		me = Board.mul(figure_frame(anim_from), Board.move(anim_dir, dist))
	var view := Board.inv(me)

	for t in puzzle.right.count:
		var is_floor: bool = puzzle.floor_r.has(t)
		var away := Board.apply(view, puzzle.right.centers[t]).length()
		if away > (0.99 if is_floor else 0.965):
			continue
		var m: Array = Board.mul(view, puzzle.right.frames[t])
		var pts := PackedVector2Array()
		for i in range(0, outline.size(), 3 if away > 0.8 else 1): # tiny tiles need fewer points
			pts.append(to_screen(Board.apply(m, outline[i])))
		if is_floor:
			draw_colored_polygon(pts, FLOOR_R)
			pts.append(pts[0])
			draw_polyline(pts, FLOOR_R, 1.5, true)
			var mark := func(v: Vector2) -> Vector2: return to_screen(Board.apply(m, local(v)))
			draw_marks(mark, t, puzzle.exit_r, puzzle.button_r, puzzle.door_r, puzzle.open_r(s), s.y, TEAL)
		else:
			pts.append(pts[0])
			draw_polyline(pts, GRID, 1.0, true)

	var states := trail_states()
	for i in range(1, states.size()):
		if states[i].y != states[i - 1].y:
			var a := Board.center(Board.mul(view, puzzle.right.frames[states[i - 1].y]))
			var b := Board.center(Board.mul(view, puzzle.right.frames[states[i].y]))
			var fade := float(i) / states.size()
			draw_polyline(geodesic(a, b), Color(TEAL, 0.6 * fade), 4.0, true)

	if anim >= 1.0:
		for d in 4:
			var arrow := func(v: Vector2) -> Vector2: return to_screen(far_local(v))
			draw_arrow(arrow, d, puzzle.can_r(s, d), TEAL)
	draw_arc(RIGHT_CENTER, DISK, 0, TAU, 128, GRID, 2.0, true)
	draw_figure(RIGHT_CENTER, TEAL, DISK * 0.11)


## Like local(), but by true distance, so it also works beyond the tile.
static func far_local(v: Vector2) -> Vector2:
	return v.normalized() * tanh(v.length() * Board.STEP / 2.0)


func geodesic(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ka := a * 2.0 / (1.0 + a.length_squared())
	var kb := b * 2.0 / (1.0 + b.length_squared())
	var out := PackedVector2Array()
	for i in 9:
		var k := ka.lerp(kb, i / 8.0)
		out.append(to_screen(k / (1.0 + sqrt(maxf(0.0, 1.0 - k.length_squared())))))
	return out


# --- shared pieces ----------------------------------------------------------

func trail_states() -> Array[Vector3i]:
	# While moving, the newest state is not reached yet.
	var end := history.size()
	if anim < 1.0 and state() != anim_from:
		end -= 1
	return history.slice(maxi(0, end - TRAIL), end)


func circle_points(to: Callable, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 33:
		out.append(to.call(Vector2.from_angle(TAU * i / 32.0) * radius))
	return out


func box_points(to: Callable, r: float) -> PackedVector2Array:
	return PackedVector2Array([to.call(Vector2(-r, r)), to.call(Vector2(r, r)),
		to.call(Vector2(r, -r)), to.call(Vector2(-r, -r)), to.call(Vector2(-r, r))])


## Exit = ring, button = square in a square, door = bars. "to" maps tile units to the screen.
func draw_marks(to: Callable, t: int, exit: int, button: int, door: int, is_open: bool, figure: int, color: Color) -> void:
	var size: float = (to.call(Vector2(0.4, 0)) - to.call(Vector2(-0.4, 0))).length()
	var line := maxf(1.0, size * 0.06)
	if t == exit:
		draw_polyline(circle_points(to, 0.36), color, line, true)
		if figure == t and anim >= 1.0:
			draw_polyline(circle_points(to, 0.42), Color.WHITE, line * 0.6, true)
	if t == button:
		draw_polyline(box_points(to, 0.34), DOOR, line, true)
		if size > 12.0:
			draw_colored_polygon(box_points(to, 0.2).slice(0, 4), DOOR)
	if t == door:
		draw_polyline(box_points(to, 0.42), DOOR, line, true)
		if not is_open:
			for x in [-0.22, 0.0, 0.22]:
				draw_line(to.call(Vector2(x, -0.42)), to.call(Vector2(x, 0.42)), DOOR, line, true)


## Preview of the next step: an arrow where the figure can go, a bar where it bumps.
func draw_arrow(to: Callable, d: int, free: bool, color: Color) -> void:
	var a := Board.angle(d)
	var at := func(x: float, y: float) -> Vector2: return to.call(Vector2(x, y).rotated(a))
	if free:
		draw_polyline(PackedVector2Array([at.call(0.54, 0.09), at.call(0.64, 0.0), at.call(0.54, -0.09)]), color, 4.0, true)
	else:
		draw_line(at.call(0.43, 0.13), at.call(0.43, -0.13), Color(MUTED, 0.9), 4.0, true)


func draw_figure(pos: Vector2, color: Color, r: float) -> void:
	draw_circle(pos, r + 3.0, BG, true, -1.0, true)
	draw_circle(pos, r, color, true, -1.0, true)
	var look := Vector2.from_angle(-Board.angle(facing))
	var side := Vector2(r * 0.34, 0)
	for e in [-1.0, 1.0]:
		draw_circle(pos + look * r * 0.32 + side * e, r * 0.16, BG, true, -1.0, true)


func text(pos: Vector2, s: String, size: int, color: Color, center := false) -> void:
	if center:
		pos.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func draw_hud() -> void:
	text(Vector2(45, 42), "%d. %s" % [index + 1, level.name], 26, TEXT)
	text(Vector2(45, 70), level.hint, 17, MUTED)
	var count := "Moves %d   Best %d" % [moves.size(), level.solution.length()]
	text(Vector2(1235 - font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, 42), count, 20, TEXT)
	for i in levels.size():
		draw_level_box(i)
	if solved():
		var last := index == levels.size() - 1
		var box := Rect2(45, 670, 600, 40)
		draw_rect(box, TEXT)
		var line := "Last level solved!  Enter: back to level 1" if last else "Both home!  Enter: next level"
		text(Vector2(box.get_center().x, 697), line, 20, BG, true)
	else:
		text(Vector2(45, 697), "Arrows or WASD: move both    Z: undo    R: restart    F11: fullscreen", 17, MUTED)


func level_box(i: int) -> Rect2:
	return Rect2(1235 - (levels.size() - i) * 45 + 7, 670, 38, 40)


## Current level = filled, solved level = bar at the bottom.
func draw_level_box(i: int) -> void:
	var box := level_box(i)
	var done: bool = best.has(levels[i].name)
	draw_rect(box, TEXT if i == index else PANEL)
	draw_rect(box, GRID, false, 1.5)
	text(Vector2(box.get_center().x, 695), str(i + 1), 17, BG if i == index else TEXT, true)
	if done:
		draw_rect(Rect2(box.position + Vector2(8, 32), Vector2(22, 4)), BG if i == index else TEAL)


# --- screenshots for checking -----------------------------------------------

## PUZZLE_SHOT=<folder>: replays every stored solution through the real input path and
## saves images there. Does not touch the player's progress.
func take_shots() -> void:
	for i in levels.size():
		load_level(i)
		await shot("%d_start" % (i + 1))
		var solution: String = level.solution
		for j in solution.length():
			var event := InputEventKey.new()
			event.physical_keycode = [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT]["URDL".find(solution[j])]
			event.pressed = true
			Input.parse_input_event(event)
			await get_tree().process_frame
			await get_tree().process_frame
			while anim < 1.0:
				await get_tree().process_frame
			if j == solution.length() * 2 / 3:
				await shot("%d_mid" % (i + 1))
		await shot("%d_end" % (i + 1))
		print("level %d solved in game: %s" % [i + 1, solved()])
	print("slowest right world draw: %.1f ms" % (slowest_draw / 1000.0))
	get_tree().quit()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join(file + ".png"))
