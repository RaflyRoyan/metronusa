extends "res://tests/test_case.gd"

const L := Balance.MAP_SIZE


func _petak(x: int, y: int) -> int:
	return y * L + x


func _alat(mode: int) -> LineTool:
	var alat := LineTool.new()
	alat.start(mode)
	return alat


func test_ketukan_menempel() -> void:
	var s: GameState = Game.create(1)
	var alat: LineTool = _alat(GameState.Mode.BUS)
	# Jalan terdekat dari (7, 12) ada di (9, 12) dan (7, 14), keduanya 2 petak.
	check(alat.tap(s, _petak(7, 12)), "2 petak dari jalan harus menempel")
	check(alat.stops.size() == 1 and s.road[alat.stops[0]] == 1, "halte harus di jalan")
	check(Transit.distance(alat.stops[0], _petak(7, 12)) == 2, "harus jalan terdekat")
	alat.cancel()
	alat.start(GameState.Mode.BUS)
	# Jalan terdekat dari (6, 0) ada di (6, 3).
	check(not alat.tap(s, _petak(6, 0)), "3 petak dari jalan harus ditolak")
	check(alat.stops.is_empty() and alat.reason != "", "penolakan harus beralasan")


func test_kereta_tanpa_jalan() -> void:
	var s: GameState = Game.create(1)
	var alat: LineTool = _alat(GameState.Mode.KERETA)
	check(alat.tap(s, _petak(6, 0)) and alat.stops[0] == _petak(6, 0), "stasiun tetap di petaknya")
	check(not alat.tap(s, _petak(6, 0)), "stasiun yang sama dua kali harus ditolak")
	check(not alat.tap(s, -1), "ketukan di luar peta harus ditolak")


func test_menghindari_banjir() -> void:
	var s: GameState = Game.create(1)
	Events.start(s, GameState.EventKind.BANJIR)
	var alat: LineTool = _alat(GameState.Mode.BUS)
	check(alat.tap(s, _petak(9, 20)), "masih ada jalan kering di dekatnya")
	check(not Roads.is_closed(s, alat.stops[0]), "halte tidak boleh di petak banjir")


func test_urungkan() -> void:
	var s: GameState = Game.create(1)
	var alat: LineTool = _alat(GameState.Mode.ANGKOT)
	alat.undo()
	check(alat.stops.is_empty(), "urungkan saat kosong harus aman")
	alat.tap(s, _petak(9, 9))
	alat.tap(s, _petak(14, 9))
	check(alat.cost == Lines.quote(s, GameState.Mode.ANGKOT, alat.stops), "biaya harus dari quote")
	alat.undo()
	check(alat.stops == PackedInt32Array([_petak(9, 9)]), "halte terakhir harus terhapus")
	check(alat.path == PackedInt32Array([_petak(9, 9)]) and alat.cost == 0, "jalur ikut mundur")


func test_buka_trayek() -> void:
	var s: GameState = Game.create(1)
	var alat: LineTool = _alat(GameState.Mode.ANGKOT)
	alat.tap(s, _petak(9, 9))
	check(alat.confirm(s) != "" and alat.stops.size() == 1, "satu halte harus ditolak")
	alat.tap(s, _petak(14, 9))
	check(alat.confirm(s) == "" and s.lines.size() == 1, "trayek harus terbuka")
	check(alat.mode == LineTool.NONE and alat.stops.is_empty(), "alat harus selesai")


func test_ubah_halte() -> void:
	var s: GameState = Game.create(1)
	ok(Lines.open(s, GameState.Mode.BUS, PackedInt32Array([_petak(9, 9), _petak(14, 9)])))
	var alat := LineTool.new()
	alat.edit(s, s.lines[0])
	check(alat.stops == s.lines[0].stops and alat.cost == 0, "halte lama tanpa biaya")
	alat.tap(s, _petak(19, 9))
	check(alat.cost == Balance.STOP_PRICE[GameState.Mode.BUS], "hanya halte baru yang dibayar")
	var kas: int = s.cash
	var biaya: int = alat.cost
	check(alat.confirm(s) == "" and s.lines[0].stops.size() == 3, "halte harus berubah")
	check(kas - s.cash == biaya, "biaya yang ditampilkan harus sama dengan yang dibayar")


func test_jalur_khusus() -> void:
	var s: GameState = Game.create(1)
	var alat: LineTool = _alat(LineTool.JALUR)
	alat.tap(s, _petak(9, 14))
	alat.tap(s, _petak(12, 14))
	check(alat.cost == 4 * Balance.BUS_LANE_PRICE and not alat.removing, "biaya 4 petak")
	check(alat.confirm(s) == "" and s.bus_lane[_petak(10, 14)] == 1, "jalur harus terpasang")
	alat.start(LineTool.JALUR)
	alat.tap(s, _petak(9, 14))
	alat.tap(s, _petak(12, 14))
	check(alat.removing and alat.cost == 0, "jalur yang sudah ada berarti dicabut")
	check(alat.confirm(s) == "" and s.bus_lane[_petak(10, 14)] == 0, "jalur harus tercabut")


## Rute tiap ketukan dihitung ulang dengan lalu lintas saat itu, jadi mundur harus kembali ke
## rute lama, bukan memotong rute baru.
func test_urungkan_jalur_saat_waktu_berjalan() -> void:
	var s: GameState = Game.create(5)
	var jalan: Array[int] = []
	for tile: int in s.road.size():
		if s.road[tile] == 1:
			jalan.append(tile)
	for i: int in 20:
		Game.step(s)
	var acak := RandomNumberGenerator.new()
	acak.seed = 7
	var beda: int = 0
	for i: int in 60:
		var alat := LineTool.new()
		alat.start(LineTool.JALUR)
		var jalur: PackedInt32Array
		var biaya: int
		for ketukan: int in 3:
			while not alat.tap(s, jalan[acak.randi() % jalan.size()]):
				pass
			if ketukan == 1:
				jalur = alat.path.duplicate()
				biaya = alat.cost
			Game.step(s)
		if alat.path.slice(0, jalur.size()) != jalur:
			beda += 1
		alat.undo()
		check(alat.path == jalur and alat.cost == biaya, "percobaan %d: jalur harus sama seperti setelah ketukan kedua" % i)
	check(beda > 0, "lalu lintas harus mengubah rute di sebagian percobaan")
