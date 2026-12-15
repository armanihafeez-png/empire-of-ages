extends SceneTree
const Rules = preload("res://rules.gd")
var failures = 0
func check(condition,message):
	if not condition:
		push_error(message)
		failures += 1
func _initialize():
	var g = Rules.new()
	g.setup()
	check(g.tiles.size() == Rules.W*Rules.H,"Map dimensions")
	check(g.units.size() == 3,"Initial units")
	var start = g.unit_at(Vector2i(7,8))
	check(g.found(start),"City founding")
	check(g.cities.size() == 2,"City added")
	var c = g.city_at(Vector2i(7,8))
	check(g.recruit(c,"Legion"),"Recruitment")
	check(g.gold[0] == 25,"Recruitment cost")
	g.next_turn()
	check(g.turn == 2,"Advance turn")
	check(g.gold[0] == 35,"Gold income")
	var u = g.unit_at(Vector2i(8,8))
	var target = Vector2i(8,7)
	g.tiles[target] = "grass"
	check(g.move(u,target),"Unit movement")
	check(u.p == target,"Unit arrives")
	var enemy = g.add_unit(1,"Legion",Vector2i(9,7))
	g.tiles[enemy.p] = "grass"
	u.size=3
	check(g.move(u,enemy.p),"Combat")
	check(enemy not in g.units,"Defender defeated")
	for i in range(40): g.next_turn()
	check(g.turn >= 2,"Simulation completes")
	print("RULES_TESTS_OK" if failures==0 else "RULES_TESTS_FAILED")
	quit(0 if failures==0 else 1)
