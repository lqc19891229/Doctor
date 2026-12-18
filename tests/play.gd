extends SceneTree

const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0


func check(ok, label):
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func mouse(screen, point, down, button = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.button_index = button
	e.position = point
	e.pressed = down
	screen._input(e)


func drag(screen, start, end):
	mouse(screen, start, true)
	var motion = InputEventMouseMotion.new()
	motion.position = end
	screen._input(motion)
	mouse(screen, end, false)


func _initialize():
	call_deferred("run")


func run():
	var g = Village.new()
	check(g.slots.size() == 20 and g.hand.size() == 4, "opening")
	g.act(3)
	g.unseal()
	check(g.turns == 0 and g.level == 0, "no negative resources")
	g.build(1)
	g.build(2)
	check(g.stock["木材"] == 0 and g.slots[2] == -2, "construction costs")
	g.move_unit(0, 2)
	check(g.hand.has(0), "no units on land")
	g.move_unit(0, 0)
	g.move_unit(1, 1)
	g.move_unit(0, 1)
	check(g.slots[0] == 1 and g.slots[1] == 0, "swap")
	g.act(0)
	check(g.stock["木材"] == 9, "worker bonus")
	g.move_unit(0, -1)
	g.move_unit(2, 0)
	check(1 in g.hand and 0 in g.hand and 2 not in g.hand, "replace")
	var ui = Main.new()
	root.add_child(ui)
	await process_frame
	drag(ui, ui.card(0).get_center(), ui.tile(0).get_center())
	check(ui.game.slots[0] == 0, "drag")
	mouse(ui, ui.tile(0).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(ui.game.hand.has(0), "recall")
	for i in 4:
		ui.click(ui.card(ui.game.hand.find(i)).get_center())
		ui.click(ui.tile(i * 5).get_center())
	check(ui.game.hand.is_empty(), "click to assign")
	ui.click(ui.tile(6).get_center())
	check(ui.game.slots[6] == -1, "build via board")
	for i in 17:
		for r in [1, 2, 3]:
			var expected = ui.game.simulate(r)[0]
			ui.click(ui.row_button(r).get_center())
			check(expected == ui.game.stock, "preview")
		if not ui.game.won() and ui.game.stock["灵力"] >= Village.COSTS[ui.game.level]:
			ui.click(ui.SEAL.get_center())
		if ui.game.won():
			break
	await process_frame
	check(ui.game.won() and ui.game.hand.size() == 4, "win without cheats")
	check(ui.game.stock["灵力"] == 2 and ui.game.turns == 51, "carry and consume all five costs")
	var old = ui.game.turns
	ui.click(ui.row_button(0).get_center())
	check(old == ui.game.turns, "win lock")
	ui.click(ui.RESET.get_center())
	await process_frame
	ui.click(ui.CANCEL.get_center())
	check(ui.game.won(), "cancel restart")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(ui.game.turns == 0 and ui.game.level == 0, "restart")
	print("Village smoke test failures: ", failures)
	quit(failures)
