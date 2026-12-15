extends RefCounted
const W = 26
const H = 19
const DIRECTIONS = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
var tiles = {}
var units = []
var cities = []
var turn = 1
var gold = [50,50]
var science = [0,0]
var winner = -1
var serial = 0
var notice = "Found a city with your settler, then explore."

func setup():
	var noise = FastNoiseLite.new()
	noise.seed = 2184
	noise.frequency = 0.12
	for z in range(H):
		for x in range(W):
			var p = Vector2i(x,z)
			var coast = 3.0 + sin(z * 0.53) * 1.7 + sin(z * 0.21) * 1.3
			var v = noise.get_noise_2d(x,z)
			var ridge = exp(-pow((x-19.0)/3.0,2.0)) * (0.5 + 0.5*sin(z * 0.53 + 1.0))
			var kind = "grass"
			if x < coast or (z > 15 and x < 11): kind = "water"
			elif ridge > 0.64 and x < 24: kind = "mountain"
			elif v > 0.12 or ridge > 0.33: kind = "hill"
			elif v < -0.12: kind = "forest"
			tiles[p] = kind
	for p in [Vector2i(7,8),Vector2i(8,8),Vector2i(20,12),Vector2i(19,12),Vector2i(20,11)]: tiles[p] = "grass"
	add_unit(0,"Settler",Vector2i(7,8))
	add_unit(0,"Legion",Vector2i(8,8))
	add_city(1,Vector2i(20,12),"Persepolis")
	add_unit(1,"Legion",Vector2i(19,12))

func add_unit(owner,kind,p):
	serial += 1
	var u = {"id":serial,"owner":owner,"kind":kind,"p":p,"moves":2,"hp":3,"size":1}
	units.append(u)
	return u

func add_city(owner,p,title):
	var c = {"owner":owner,"p":p,"name":title,"pop":1,"growth":0}
	cities.append(c)
	return c

func unit_at(p):
	for u in units:
		if u.p == p: return u
	return {}

func city_at(p):
	for c in cities:
		if c.p == p: return c
	return {}

func passable(p):
	return tiles.has(p) and tiles[p] not in ["water","mountain"]

func distance(a,b):
	return absi(a.x-b.x)+absi(a.y-b.y)

func route(start,goal):
	if not passable(goal): return []
	var queue = [start]
	var prev = {}
	prev[start] = start
	while not queue.is_empty():
		var p = queue.pop_front()
		if p == goal:
			var path = []
			while p != start:
				path.push_front(p)
				p = prev[p]
			return path
		for d in DIRECTIONS:
			var n = p+d
			if not passable(n) or prev.has(n): continue
			if n != goal and not unit_at(n).is_empty(): continue
			prev[n] = p
			queue.append(n)
	return []

func move(u,goal):
	if u.is_empty() or u not in units or u.moves <= 0 or winner != -1: return false
	var path = route(u.p,goal)
	if path.is_empty(): return false
	for p in path:
		if u.moves <= 0: break
		var other = unit_at(p)
		var c = city_at(p)
		if not other.is_empty():
			if other.owner == u.owner or u.kind == "Settler": break
			u.moves = 0
			if u.size >= other.size or other.kind == "Settler":
				other.hp -= 2 * u.size
				if other.hp <= 0: units.erase(other)
				else: u.hp -= 1
			else: u.hp -= 2
			if u.hp <= 0: units.erase(u)
			if u in units and other not in units:
				u.p = p
				capture(u,c)
			notice = "Battle resolved."
			return true
		if not c.is_empty() and c.owner != u.owner and u.kind == "Settler": break
		u.p = p
		u.moves -= 1
		capture(u,c)
		if winner != -1: break
	return true

func capture(u,c):
	if c.is_empty() or c.owner == u.owner: return
	c.owner = u.owner
	notice = c.name + " captured!"
	var rival = 1-u.owner
	for city in cities:
		if city.owner == rival: return
	winner = u.owner

func found(u):
	if u.is_empty() or u not in units or u.kind != "Settler" or not city_at(u.p).is_empty() or winner != -1: return false
	for c in cities:
		if distance(c.p,u.p) < 3: return false
	var names = ["Aurelia","Antium","Valeria","Ostia","Concordia"]
	add_city(u.owner,u.p,names[(cities.size()-1)%names.size()] if u.owner == 0 else "Susa")
	units.erase(u)
	notice = "New city founded. Recruit troops and expand."
	return true

func recruit(c,kind):
	if c.is_empty() or winner != -1: return false
	var owner = c.owner
	var price = 25 if kind == "Legion" else 35
	if gold[owner] < price: return false
	for d in DIRECTIONS:
		var p = c.p+d
		if passable(p) and unit_at(p).is_empty() and city_at(p).is_empty():
			gold[owner] -= price
			var u = add_unit(owner,kind,p)
			u.moves = 0
			notice = kind + " recruited."
			return true
	return false

func merge(u):
	if u.is_empty() or u.kind != "Legion" or u.size >= 3 or u.moves <= 0: return false
	for d in DIRECTIONS:
		var v = unit_at(u.p+d)
		if not v.is_empty() and v.owner == u.owner and v.kind == "Legion" and v.moves > 0 and u.size + v.size <= 3:
			u.size += v.size
			u.hp += v.hp
			u.moves = 0
			units.erase(v)
			notice = "Army combined: %s legions." % u.size
			return true
	return false

func next_turn():
	if winner != -1: return
	turn += 1
	for c in cities:
		gold[c.owner] += 8 + c.pop * 2
		science[c.owner] += c.pop
		c.growth += 1
		if c.growth >= 4:
			c.pop += 1
			c.growth = 0
	for u in units: u.moves = 2
	for c in cities.duplicate():
		if c.owner == 1 and turn % 4 == 0 and units.size() < 20: recruit(c,"Legion")
	for u in units.duplicate():
		if u.owner != 1 or u.moves == 0 or u not in units: continue
		var target = Vector2i(8,8)
		var best = 999
		for c in cities:
			if c.owner == 0 and distance(c.p,u.p) < best:
				best = distance(c.p,u.p)
				target = c.p
		if distance(u.p,target) < 15: move(u,target)
	for u in units:
		if u.owner == 0: u.moves = 2
	if winner == -1: notice = "Turn %d • your armies are ready." % turn
