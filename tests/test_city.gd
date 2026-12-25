extends "res://tests/test_case.gd"


func _kota() -> GameState:
	var s := GameState.new()
	CityMap.create(s)
	return s


func _tetangga(tile: int) -> Array[int]:
	var x := tile % 32
	var y := tile >> 5
	var hasil: Array[int] = []
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if x + d.x >= 0 and x + d.x < 32 and y + d.y >= 0 and y + d.y < 32:
			hasil.append((y + d.y) * 32 + x + d.x)
	return hasil


func _banjir(tiles: PackedInt32Array, start_day: int, end_day: int) -> GameState.Event:
	var e := GameState.Event.new()
	e.kind = GameState.EventKind.BANJIR
	e.start_day = start_day
	e.end_day = end_day
	e.tiles = tiles
	return e


func test_kota_valid() -> void:
	var s := _kota()
	check(s.road.size() == 1024, "road harus 1024 petak")
	check(s.low.size() == 1024, "low harus 1024 petak")
	check(s.bus_lane.size() == 1024, "bus_lane harus 1024 petak")
	check(s.road_load.size() == 1024, "road_load harus 1024 petak")
	check(s.bus_lane.count(1) == 0, "awal tanpa jalur khusus")
	check(s.zones.size() >= 18 and s.zones.size() <= 28, "jumlah zona 18-28, dapat %d" % s.zones.size())
	var jenis := {}
	var terpakai := {}
	for i: int in s.zones.size():
		var z := s.zones[i]
		jenis[z.kind] = true
		terpakai[z.tile] = true
		check(z.id == i, "id zona harus sama dengan urutannya")
		check(z.size > 0.0, "zona %d kosong" % i)
		check(s.road[z.tile] == 0, "zona %d berada di jalan" % i)
		check(_tetangga(z.tile).any(func(t: int) -> bool: return s.road[t] == 1), "zona %d jauh dari jalan" % i)
	check(jenis.size() == 4, "keempat jenis zona harus ada")
	check(terpakai.size() == s.zones.size(), "zona tidak boleh bertumpuk")
	var awal := s.road.find(1)
	var antre: Array[int] = [awal]
	var dilihat := {awal: true}
	while not antre.is_empty():
		for t: int in _tetangga(antre.pop_back()):
			if s.road[t] == 1 and not dilihat.has(t):
				dilihat[t] = true
				antre.append(t)
	check(dilihat.size() == s.road.count(1), "semua jalan harus tersambung")
	var rendah := 0
	for t: int in 1024:
		if s.road[t] == 1 and s.low[t] == 1:
			rendah += 1
	check(rendah > 0, "harus ada jalan di dataran rendah")


func test_banjir_tidak_memutus_semua_zona() -> void:
	var s := _kota()
	var rendah := PackedInt32Array()
	for t: int in 1024:
		if s.low[t] == 1:
			rendah.append(t)
	s.events.append(_banjir(rendah, 0, 1))
	var kering := {}
	for t: int in 1024:
		if s.road[t] == 1 and s.low[t] == 0:
			kering[t] = true
	var awal: int = kering.keys()[0]
	var antre: Array[int] = [awal]
	var jaringan := {awal: true}
	while not antre.is_empty():
		for t: int in _tetangga(antre.pop_back()):
			if kering.has(t) and not jaringan.has(t):
				jaringan[t] = true
				antre.append(t)
	check(jaringan.size() == kering.size(),
			"ada %d petak jalan kering yang terpisah" % (kering.size() - jaringan.size()))
	for z: GameState.Zone in s.zones:
		check(_tetangga(z.tile).any(func(t: int) -> bool: return jaringan.has(t)),
				"zona %d tidak menyentuh jaringan jalan kering" % z.id)


func test_tanpa_blok_jalan() -> void:
	var s := _kota()
	for t: int in 1024 - 32:
		if t % 32 < 31:
			check(s.road[t] + s.road[t + 1] + s.road[t + 32] + s.road[t + 33] < 4,
					"blok jalan 2x2 di petak %d" % t)


func test_peta_tidak_bergantung_acak() -> void:
	var a := GameState.new()
	a.rng = 1
	var b := GameState.new()
	b.rng = 999
	CityMap.create(a)
	CityMap.create(b)
	check(a.road == b.road and a.low == b.low, "peta harus selalu sama")
	check(a.zones.map(func(z: GameState.Zone) -> Array: return [z.tile, z.kind, z.size])
			== b.zones.map(func(z: GameState.Zone) -> Array: return [z.tile, z.kind, z.size]), "zona harus selalu sama")
	check(a.rng == 1, "create tidak boleh memakai pengacak")


func test_jalan_di_sebelah() -> void:
	var s := GameState.new()
	CityMap.create(s)
	s.road.fill(0)
	var tile := 5 * 32 + 5
	for t: int in [tile - 32, tile - 1, tile + 1, tile + 32]:
		s.road[t] = 1
	check(CityMap.road_next_to(s, tile) == tile - 32, "pilih petak jalan bernomor terkecil")
	s.events.append(_banjir(PackedInt32Array([tile - 32, tile - 1]), 2, 5))
	s.day = 1
	check(CityMap.road_next_to(s, tile) == tile - 32, "banjir belum mulai")
	s.day = 2
	check(CityMap.road_next_to(s, tile) == tile + 1, "lewati petak yang kebanjiran")
	s.day = 5
	check(CityMap.road_next_to(s, tile) == tile - 32, "banjir sudah selesai")
	s.day = 3
	s.events.append(_banjir(PackedInt32Array([tile + 1, tile + 32]), 0, 9))
	check(CityMap.road_next_to(s, tile) == -1, "semua jalan tertutup")
	s.road.fill(0)
	s.road[31] = 1
	check(CityMap.road_next_to(s, 32) == -1, "tepi peta tidak boleh menyambung ke baris lain")


func test_acak_bisa_diulang() -> void:
	var a := GameState.new()
	a.rng = 7
	var b := GameState.new()
	b.rng = 7
	for i: int in 5:
		var x := Rng.next(a)
		check(x == Rng.next(b), "nilai ke-%d berbeda" % i)
		check(x >= 0.0 and x < 1.0, "nilai di luar [0,1): %f" % x)
		check(a.rng >= 0 and a.rng <= 0xFFFFFFFF, "state harus 32 bit")


func test_acak_mulberry32() -> void:
	# Nilai acuan dari implementasi mulberry32 asli (JavaScript).
	var s := GameState.new()
	s.rng = 7
	for acuan: int in [50271532, 266108690, 4195786334, 3002305430, 2239590375]:
		var nilai := int(Rng.next(s) * 4294967296.0)
		check(nilai == acuan, "harap %d, dapat %d" % [acuan, nilai])


func test_kota_tumbuh() -> void:
	var s := _kota()
	s.rng = 7
	var total := func() -> float:
		return s.zones.reduce(func(n: float, z: GameState.Zone) -> float: return n + z.size, 0.0)
	var awal: float = total.call()
	CityMap.grow(s)
	check(total.call() > awal, "total size harus naik")
