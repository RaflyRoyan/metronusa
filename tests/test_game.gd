extends "res://tests/test_case.gd"

const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA


static func _petak(x: int, y: int) -> int:
	return y * 32 + x


func _akhiri(s: GameState, n: int) -> void:
	for i: int in n:
		Game.end_day(s)


func _riwayat(nilai: float) -> PackedFloat64Array:
	var data := PackedFloat64Array()
	data.resize(30)
	data.fill(nilai)
	return data


## Menjalankan satu hari tanpa perjalanan dengan porsi angkutan umum tertentu.
func _hari(s: GameState, porsi: float) -> void:
	s.trips_today = 100.0
	s.transit_trips_today = 100.0 * porsi
	Game.end_day(s)


func test_langkah() -> void:
	var s := Game.create(7)
	for i: int in 3:
		Game.step(s)
	check(s.day == 0 and s.period == 3 and s.share_history.is_empty(), "hari belum selesai")
	Game.step(s)
	check(s.day == 1 and s.period == 0 and s.share_history.size() == 1, "hari harus berganti")
	check(s.trips_today == 0.0 and s.speed_today == 0.0, "hitungan harian harus nol lagi")
	s.result = GameState.Result.MENANG
	var beban := s.road_load.duplicate()
	s.road_load.fill(0.0)
	Game.step(s)
	check(s.day == 1 and s.period == 0 and s.road_load != beban, "step harus diam setelah selesai")


func test_kas_harian() -> void:
	var s := Game.create(7)
	s.cash = 1_000_000_000_000
	ok(Lines.open(s, KERETA, PackedInt32Array([_petak(4, 14), _petak(14, 14)])))
	ok(Lines.open(s, ANGKOT, PackedInt32Array([_petak(4, 14), _petak(14, 14)])))
	var kereta := s.lines[0]
	var angkot := s.lines[1]
	ok(Lines.set_fleet(s, angkot.id, 3))
	angkot.riders_today = 50
	angkot.income_today = 200000
	var kas := s.cash
	Game.end_day(s)
	var biaya_kereta: int = Balance.VEHICLE_DAILY_COST[KERETA] \
			+ kereta.path.size() * Balance.RAIL_UPKEEP_PER_TILE
	var biaya_angkot: int = 3 * Balance.VEHICLE_DAILY_COST[ANGKOT]
	check(kereta.cost == biaya_kereta and angkot.cost == biaya_angkot, "biaya harian salah")
	check(angkot.riders == 50 and angkot.income == 200000, "angka hari terakhir salah")
	check(angkot.riders_today == 0 and angkot.income_today == 0, "hitungan harian harus nol")
	check(s.cash == kas + 200000 - biaya_kereta - biaya_angkot, "kas salah")


func test_bulanan() -> void:
	var s := Game.create(7)
	var ukuran: float = s.zones[0].size
	var perjalanan: float = s.groups[0].trips
	var kas := s.cash
	_akhiri(s, 29)
	check(s.cash == kas and s.zones[0].size == ukuran, "belum sebulan")
	_akhiri(s, 1)
	check(s.cash == kas + Balance.MONTHLY_SUBSIDY, "subsidi bulanan")
	check(s.zones[0].size > ukuran and s.groups[0].trips != perjalanan, "kota harus tumbuh")


func test_menang() -> void:
	for nilai: float in [0.6, 0.59]:
		var s := Game.create(7)
		for i: int in 29:
			_hari(s, nilai)
		check(s.result == GameState.Result.MAIN, "belum 30 hari")
		_hari(s, nilai)
		var harapan := GameState.Result.MENANG if nilai == 0.6 else GameState.Result.MAIN
		check(s.result == harapan and s.share_history.size() == 30, "porsi %f: %d" % [nilai, s.result])
		_hari(s, nilai)
		check(s.share_history.size() == 30, "riwayat paling banyak 30")


func test_menang_mengalahkan_kalah() -> void:
	var s := Game.create(7)
	s.share_history = _riwayat(0.6)
	s.cash = -1_000_000_000_000
	s.negative_days = 29
	_hari(s, 0.6)
	check(s.result == GameState.Result.MENANG, "menang didahulukan: %d" % s.result)


func test_kas_habis() -> void:
	var s := Game.create(7)
	s.cash = -1_000_000_000_000
	_akhiri(s, 29)
	check(s.result == GameState.Result.MAIN and s.negative_days == 29, "29 hari masih MAIN")
	s.cash = 1
	_akhiri(s, 1)
	check(s.negative_days == 0, "hari positif mengembalikan hitungan")
	s.cash = -1_000_000_000_000
	_akhiri(s, 29)
	check(s.result == GameState.Result.MAIN, "29 hari masih MAIN")
	_akhiri(s, 1)
	check(s.result == GameState.Result.KAS_HABIS, "hari ke-30 harus kalah")


func test_macet_total() -> void:
	var s := Game.create(7)
	s.avg_speed = 0.1
	_akhiri(s, 29)
	check(s.result == GameState.Result.MAIN and s.jam_days == 29, "29 hari masih MAIN")
	s.avg_speed = 0.15
	_akhiri(s, 1)
	check(s.jam_days == 0, "hari lancar mengembalikan hitungan")
	s.avg_speed = 0.1
	_akhiri(s, 30)
	check(s.result == GameState.Result.MACET_TOTAL, "hari ke-30 harus kalah")


func test_macet_memakai_rata_rata_harian() -> void:
	var s := Game.create(7)
	s.avg_speed = 0.1
	s.speed_today = 0.1 + 0.9 + 0.1 + 0.9
	Game.end_day(s)
	check(s.jam_days == 0, "jam sibuk saja tidak dihitung macet")


func test_waktu_habis() -> void:
	var s := Game.create(7)
	s.day = 3598
	_akhiri(s, 1)
	check(s.result == GameState.Result.MAIN, "hari 3599 masih MAIN")
	_akhiri(s, 1)
	check(s.day == 3600 and s.result == GameState.Result.WAKTU_HABIS, "hari ke-3600 harus selesai")
	_akhiri(s, 1)
	check(s.day == 3600, "tidak boleh lanjut setelah selesai")


## Seluruh state, untuk membandingkan dua permainan.
func _cuplik(s: GameState) -> Array:
	return [s.rng, s.day, s.period, s.cash, s.next_line_id, s.result, s.road, s.low, s.bus_lane,
		s.road_load, s.share_history, s.avg_speed, s.negative_days, s.jam_days,
		s.transit_trips_today, s.trips_today, s.speed_today, s.events.size(),
		s.zones.map(func(z: GameState.Zone) -> Array: return [z.id, z.tile, z.kind, z.size]),
		s.lines.map(func(l: GameState.Line) -> Array:
			return [l.id, l.mode, l.stops, l.path, l.fleet, l.fare, l.opened_day, l.riders,
				l.income, l.cost, l.riders_today, l.income_today]),
		s.groups.map(func(g: GameState.Group) -> Array:
			return [g.from, g.to, g.trips, g.share, g.motor_cost, g.transit_cost, g.fare, g.lines,
				g.motor_path])]


func test_bisa_diulang() -> void:
	var hasil: Array = []
	for i: int in 2:
		var s := Game.create(7)
		ok(Lines.open(s, ANGKOT, PackedInt32Array([_petak(4, 9), _petak(14, 9), _petak(14, 14)])))
		ok(Lines.open(s, BUS, PackedInt32Array([_petak(9, 3), _petak(9, 24)])))
		ok(Lines.set_fleet(s, 1, 8))
		for langkah: int in 400:
			if langkah == 150:
				ok(Lines.set_stops(s, 1, PackedInt32Array([_petak(4, 9), _petak(19, 9)])))
				ok(Lines.set_bus_lane(s, PackedInt32Array([_petak(9, 10)]), true))
			Game.step(s)
		check(s.day == 100 and s.lines[0].riders > 0, "permainan harus berjalan")
		hasil.append(_cuplik(s))
	check(hasil[0] == hasil[1], "dua permainan harus sama")


## Waktu satu langkah dengan 15 trayek berisi 6 halte. Angkanya dicetak untuk dipantau.
func test_kecepatan_langkah() -> void:
	var s := Game.create(7)
	s.cash = 10_000_000_000_000
	var jalan: Array[int] = []
	for tile: int in s.road.size():
		if s.road[tile] == 1:
			jalan.append(tile)
	for i: int in 15:
		var halte := PackedInt32Array()
		for h: int in 6:
			halte.append(jalan[(i * 17 + h * 41) % jalan.size()])
		var alasan := Lines.open(s, i % 3, halte)
		check(alasan == "", alasan)
		if alasan == "":
			ok(Lines.set_fleet(s, s.lines.back().id, 5))
	var mulai := Time.get_ticks_usec()
	for i: int in 200:
		Game.step(s)
	var rata := (Time.get_ticks_usec() - mulai) / 200000.0
	print("Game.step rata-rata %.2f ms" % rata)
	check(rata < 50.0, "langkah terlalu lambat: %.2f ms" % rata)
