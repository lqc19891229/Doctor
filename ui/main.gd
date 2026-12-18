extends "res://ui/art.gd"

const HAND = Rect2(32, 718, 1536, 156)
const SEAL = Rect2(1232, 547, 310, 66)
const RESET = Rect2(1446, 36, 119, 47)
const CONFIRM = Rect2(810, 479, 154, 52)
const CANCEL = Rect2(636, 479, 154, 52)
var game = Village.new()
var selected = -1
var pressed = -1
var origin = Vector2.ZERO
var pointer = Vector2(-100, -100)
var dragging = false
var confirming = false
var flash = 0.0


func _ready():
	setup_fonts()
	queue_redraw()


func _process(delta):
	if flash > 0.0:
		flash = maxf(0, flash - delta)
		queue_redraw()


func row_button(row):
	return Rect2(32, 135 + row * 130, 182, 118)


func tile(i):
	return Rect2(226 + (i % 5) * 195, 135 + (i / 5) * 130, 185, 118)


func card(i):
	return Rect2(44 + i * 190, 732, 181, 128)


func unit_at(p):
	for i in game.hand.size():
		if card(i).has_point(p):
			return game.hand[i]
	for i in game.slots.size():
		if tile(i).has_point(p) and game.slots[i] >= 0:
			return game.slots[i]
	return -1


func _input(event):
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		confirming = false
		clear_selection()
	if event is InputEventMouseMotion:
		pointer = event.position
		if pressed >= 0 and origin.distance_to(pointer) > 8:
			dragging = true
		queue_redraw()
	if event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not confirming and not game.won():
				var id = unit_at(pointer)
				if id >= 0 and id in game.slots:
					game.move_unit(id, -1)
			confirming = false
			clear_selection()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin = pointer
				if not confirming and not game.won():
					pressed = unit_at(pointer)
			else:
				if dragging:
					drop(pressed, pointer)
				elif origin.distance_to(pointer) < 9:
					click(pointer)
				pressed = -1
				dragging = false
				queue_redraw()


func clear_selection():
	selected = -1
	pressed = -1
	dragging = false
	queue_redraw()


func drop(id, p):
	for i in game.slots.size():
		if tile(i).has_point(p):
			game.move_unit(id, i)
			break
	if HAND.has_point(p):
		game.move_unit(id, -1)
	clear_selection()


func click(p):
	if confirming:
		if CONFIRM.has_point(p):
			game = Village.new()
			flash = 0
			confirming = false
		elif CANCEL.has_point(p):
			confirming = false
		return
	if RESET.has_point(p) or (game.won() and SEAL.has_point(p)):
		clear_selection()
		confirming = true
		return
	if game.won():
		return
	if SEAL.has_point(p):
		game.unseal()
		selected = -1
		return
	for row in Village.ROWS.size():
		if row_button(row).has_point(p):
			var before = game.turns
			game.act(row)
			flash = 0.65 if before != game.turns else 0.0
			selected = -1
			return
	for i in game.slots.size():
		if tile(i).has_point(p):
			if game.slots[i] == -2:
				game.build(i)
			elif selected >= 0 and selected != game.slots[i]:
				drop(selected, p)
			elif game.slots[i] >= 0:
				selected = game.slots[i] if selected < 0 else -1
			else:
				game.message = "请先选中一张小妖牌，再点这座空房。"
			return
	var id = unit_at(p)
	if id >= 0:
		selected = id if selected != id else -1
	elif selected >= 0 and HAND.has_point(p):
		drop(selected, p)
	else:
		selected = -1


func hovered(r):
	return not confirming and r.has_point(pointer)


func _draw():
	draw_rect(Rect2(0, 0, 1600, 900), Color("10272c"))
	box(Rect2(0, 0, 1600, 106), "18373a", 0)
	line(0, 105, 1600, 105, "44615a")
	txt(35, 47, 275, "大王，等我！", 37, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	txt(38, 82, 270, "万 妖 谷    /    村 庄 经 营", 15, MUTE)
	var k = 0
	for key in game.stock:
		var x = 318 + k * 208
		box(Rect2(x, 23, 192, 62), "102c30", 12, "385753")
		symbol(x + 29, 54, k)
		txt(x + 55, 54, 54, key, 20, MUTE)
		txt(x + 111, 54, 66, game.stock[key], 28, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, true)
		k += 1
	mid(1170, 56, 248, "已行动  %d  次" % game.turns, 21, MUTE)
	box(RESET, "426059" if hovered(RESET) else "1e4042", 10, "62817a")
	mid(RESET.position.x, 59, 119, "重新开始", 18)
	for row in Village.ROWS.size():
		draw_row(row)
	draw_seals()
	draw_hand()
	if dragging:
		portrait(pointer.x, pointer.y, pressed, 34)
	if confirming:
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(542, 325, 516, 250), "214244", 20, GOLD)
		mid(555, 380, 490, "重新开始？", 32, GOLD, true)
		mid(555, 430, 490, "当前村庄和解封进度将被清空。", 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "继续游戏")
		mid(810, 505, 154, "重新开始", 20, INK)


func draw_row(row):
	var data = Village.ROWS[row]
	var r = row_button(row)
	var y = r.position.y
	var tone = TONES[row]
	var preview = game.simulate(row)
	box(r, tone if hovered(r) else "274744", 13, tone, 2)
	var ink = INK if hovered(r) else PAPER
	mid(34, y + 31, 178, data[0] + " · " + data[1], 24, ink, true)
	mid(40, y + 66, 166, preview[2], 17, ink)
	mid(40, y + 94, 166, "点击开工  ›" if preview[1] else "原料不足", 16, INK if hovered(r) else tone)
	var first_plot = true
	for col in Village.COLS:
		var i = row * Village.COLS + col
		var t = tile(i)
		var x = t.position.x
		var id = game.slots[i]
		var glow = game.last_row == row and flash > 0 and col in game.active
		var focus = hovered(t) or (selected >= 0 and selected == id)
		if id == -2:
			box(t, "274747" if focus else "173238", 12, GOLD if focus else "315052")
			if focus or first_plot:
				mid(x, y + 32, 185, "＋", 26, GOLD if focus else "76968b")
				mid(x, y + 64, 185, "建" + data[2], 18, MUTE)
				mid(
					x,
					y + 92,
					185,
					"木材 × %d" % Village.BUILD_COST,
					16,
					GOLD if game.stock["木材"] >= Village.BUILD_COST else "87a299"
				)
			else:
				mid(x, y + 55, 185, "＋", 32, "597c73")
				for j in 4:
					var px = x + 15 + (i * 27 + j * 41) % 151
					var py = y + 93 + (i * 11 + j * 7) % 14
					line(px, py, px - 4, py - 6, "305251")
					line(px, py, px + 4, py - 9, "305251")
			first_plot = false
			continue
		box(
			t,
			"426158" if glow else "244346",
			12,
			GOLD if focus or glow else tone,
			3 if focus or glow else 1
		)
		if id == -1:
			hut(x + 40, y + 41, row)
		else:
			portrait(x + 40, y + 42, id, 28)
		txt(x + 81, y + 26, 100, data[2], 20, PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		txt(
			x + 81,
			y + 56,
			100,
			"待入驻" if id == -1 else Village.YAO[id],
			18,
			MUTE if id == -1 else tone
		)
		var recipe = data[4]
		var bonus = int(id >= 0 and id % 4 == row)
		var label = (
			("%d%s → " % [recipe[1], recipe[0]] if recipe[1] else "")
			+ "%d%s" % [recipe[3] + bonus, recipe[2]]
		)
		box(Rect2(x + 9, y + 79, 167, 31), "163236", 7)
		mid(x + 9, y + 94, 167, label, 16, GOLD if bonus else MUTE)


func draw_seals():
	var x = 1210
	var level = game.level
	box(Rect2(x, 135, 354, 508), "1e4142", 16, "816f4d")
	tower(x, 135, level)
	mid(x, 391, 354, "锁妖塔   ·   %d / 5" % level, 26, GOLD, true)
	for j in 5:
		var dx = x + 28 + j * 62
		var on = level == j
		box(Rect2(dx, 421, 51, 36), GOLD if level > j else INK, 8, GOLD if on else "47635c")
		mid(dx, 439, 51, Village.SEALS[j], 17, INK if level > j else PAPER if on else MUTE)
	if game.won():
		mid(x, 501, 354, "大王重获自由！", 30, GOLD, true)
		box(SEAL, GOLD)
		mid(x, 580, 354, "再建一座村庄", 23, INK, true)
		return
	var cost = Village.COSTS[level]
	var got = game.stock["灵力"]
	mid(x, 489, 354, "灵力   %d / %d" % [got, cost], 21)
	box(Rect2(x + 24, 515, 306, 10), INK, 5)
	if got > 0:
		box(Rect2(x + 24, 515, 306 * minf(float(got) / cost, 1), 10), "7cdbcb", 5)
	var ready = got >= cost
	box(SEAL, GOLD if ready else "315557", 12, PAPER if hovered(SEAL) else "52716b")
	mid(x, 570, 354, "解开「%s」" % Village.SEALS[level], 22, INK if ready else MUTE, true)
	mid(x, 596, 354, "迎来一只新小妖" if level < 4 else "迎大王回家", 15, INK if ready else MUTE)


func draw_hand():
	var info = game.message
	if selected >= 0:
		info = Village.YAO[selected] + "  ·  点房屋入驻或换位，点手牌区空白处召回。"
	txt(35, 685, 1120, info, 21, GOLD)
	txt(1155, 685, 410, "拖动或点选派遣   /   右键召回", 17, MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	box(HAND, "19383c", 15, "355351")
	if game.hand.is_empty():
		mid(32, 777, 1536, "小妖全部在岗", 25, MUTE, true)
		mid(32, 817, 1536, "右键召回，或拖动小妖交换岗位。", 18, MUTE)
	for i in game.hand.size():
		var r = card(i)
		var id = game.hand[i]
		var x = r.position.x
		var tone = TONES[id % 4]
		var focus = hovered(r) or selected == id
		box(r, "fff1d1" if focus else "ead9b6", 12, GOLD if focus else "94794d", 3 if focus else 1)
		portrait(x + 44, 780, id, 32)
		txt(x + 85, 778, 90, Village.YAO[id], 22, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
		box(Rect2(x + 9, 815, 163, 34), INK, 8)
		mid(x + 9, 832, 163, game.specialty(id), 17, tone)
	if game.hand.size() in [1, 2, 3, 4, 5]:
		txt(1198, 771, 343, "村落采果  →  工坊制香  →  灵境聚灵", 18, PAPER)
		txt(1198, 812, 343, "左侧显示本次收益。空屋不生产。", 17, MUTE)
