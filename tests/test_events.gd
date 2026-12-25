extends "res://tests/test_case.gd"

const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA
const BANJIR := GameState.EventKind.BANJIR
const KONSER := GameState.EventKind.KONSER
const MUDIK := GameState.EventKind.MUDIK
const DEMO := GameState.EventKind.DEMO


static func _petak(x: int, y: int) -> int:
	return y * 32 + x


func _baru() -> GameState:
	var s := Game.create(7)
	s.cash = 1_000_000_000_000
	return s


func _buka(s: GameState, mode: int, halte: Array) -> GameState.Line:
	var alasan := Lines.open(s, mode, PackedInt32Array(halte))
	check(alasan == "", "trayek %s harus terbuka: %s" % [halte, alasan])
	return s.lines.back()


func _aktif(s: GameState, kind: int) -> Array:
	return s.events.filter(func(e: GameState.Event) -> bool:
		return e.kind == kind and e.start_day <= s.day and s.day < e.end_day)


func _rute(s: GameState) -> Array:
	return s.groups.map(func(g: GameState.Group) -> Array: return [g.motor_path, g.motor_cost])


func _lewat_banjir(s: GameState) -> int:
	var jumlah := 0
	for g: GameState.Group in s.groups:
		for tile: int in g.motor_path:
			if s.low[tile] == 1:
				jumlah += 1
				break
	return jumlah


## Perjalanan satu periode pagi dengan dan tanpa kejadian.
func _perjalanan(kind: int, zona: int = -1) -> Array[float]:
	var hasil: Array[float] = []
	for pakai: bool in [false, true]:
		var s := _baru()
		if pakai:
			Events.start(s, kind, zona)
		Demand.assign(s)
		hasil.append(s.trips_today)
	return hasil


func test_banjir() -> void:
	var s := _baru()
	var bulan := {}
	var mulai := 0
	for hari: int in 3600:
		s.day = hari
		Events.roll(s)
		for e: GameState.Event in _aktif(s, BANJIR):
			if e.start_day == hari:
				mulai += 1
				check(hari >= Balance.EVENT_GRACE_DAYS, "banjir terlalu dini: %d" % hari)
				check(e.end_day == hari + 3, "banjir harus 3 hari")
				bulan[(hari % 360) / 30 + 1] = true
		check(_aktif(s, BANJIR).size() <= 1, "paling banyak satu banjir")
		check(_aktif(s, KONSER).size() <= 1, "paling banyak satu konser")
		check(hari >= Balance.EVENT_GRACE_DAYS or s.events.is_empty(), "awal permainan harus tenang")
	check(mulai > 0, "harus ada banjir dalam 10 tahun")
	for b: int in bulan:
		check(b in [11, 12, 1, 2], "banjir di bulan %d" % b)


func test_banjir_menutup_lalu_membuka() -> void:
	var s := _baru()
	var sebelum := _rute(s)
	check(_lewat_banjir(s) > 0, "harus ada rute lewat dataran rendah")
	Events.start(s, BANJIR)
	for tile: int in s.road.size():
		check(Roads.is_closed(s, tile) == (s.road[tile] == 1 and s.low[tile] == 1),
				"hanya jalan rendah yang tutup: %d" % tile)
	check(_lewat_banjir(s) == 0, "rute motor harus langsung menghindari banjir")
	Events.start(s, BANJIR)
	check(s.events.size() == 1, "tidak boleh ganda")
	for i: int in 2:
		Game.end_day(s)
		check(not _aktif(s, BANJIR).is_empty() and _lewat_banjir(s) == 0, "masih banjir")
	Game.end_day(s)
	check(s.day == 3 and s.events.is_empty(), "banjir harus selesai")
	check(_rute(s) == sebelum, "rute motor harus kembali")


func test_kota_terputus() -> void:
	var s := _baru()
	var rumah: GameState.Zone = s.zones[0]
	var e := GameState.Event.new()
	e.kind = BANJIR
	e.end_day = 1000
	for tile: int in s.road.size():
		if s.road[tile] == 1 and Transit.distance(tile, rumah.tile) <= 2:
			e.tiles.append(tile)
	check(not e.tiles.is_empty(), "harus ada jalan di sekitar zona")
	s.events.append(e)
	for i: int in 40:
		Game.step(s)
	check(not is_nan(s.avg_speed), "avg_speed NAN")
	for beban: float in s.road_load:
		check(not is_nan(beban), "road_load NAN")
	var putus := s.groups.filter(func(g: GameState.Group) -> bool: return g.from == rumah.id)
	check(not putus.is_empty(), "harus ada kelompok dari zona itu")
	for g: GameState.Group in putus:
		check(g.motor_cost == -1.0, "kelompok terputus: %f" % g.motor_cost)


func test_konser() -> void:
	var s := _baru()
	Events.start(s, KONSER)
	var e: GameState.Event = s.events[0]
	check(s.zones[e.zone].kind != GameState.ZoneKind.RUMAH, "konser di zona tujuan")
	check(e.end_day == 1, "konser 1 hari")
	for g: GameState.Group in s.groups:
		check(Events.trip_factor(s, g) == (4.0 if g.to == e.zone else 1.0), "faktor konser")
	var ke_zona := 0.0
	for g: GameState.Group in s.groups:
		if g.to == e.zone:
			ke_zona += g.trips
	var p := _perjalanan(KONSER, e.zone)
	check(is_equal_approx(p[1] - p[0], 3.0 * ke_zona * Balance.PERIOD_SHARE[0]),
			"perjalanan konser: %s" % [p])
	Game.end_day(s)
	check(s.events.is_empty(), "konser selesai")


func test_mudik() -> void:
	for tahun: int in 2:
		var s := _baru()
		s.day = tahun * 360 + 89
		Events.roll(s)
		check(_aktif(s, MUDIK).is_empty(), "belum mudik")
		Game.end_day(s)
		check(_aktif(s, MUDIK).size() == 1, "mudik mulai di bulan 4, tahun %d" % tahun)
		for g: GameState.Group in s.groups:
			var harapan := 2.0 if s.zones[g.to].kind == GameState.ZoneKind.PASAR else 0.3
			check(is_equal_approx(Events.trip_factor(s, g), harapan), "faktor mudik")
		for i: int in 6:
			Game.end_day(s)
		check(_aktif(s, MUDIK).size() == 1, "hari ke-7 masih mudik")
		Game.end_day(s)
		check(_aktif(s, MUDIK).is_empty(), "mudik 7 hari")
	var s := _baru()
	var total := 0.0
	for g: GameState.Group in s.groups:
		var faktor := 2.0 if s.zones[g.to].kind == GameState.ZoneKind.PASAR else 0.3
		total += faktor * g.trips * Balance.PERIOD_SHARE[0]
	var p := _perjalanan(MUDIK)
	check(is_equal_approx(p[1], total), "perjalanan mudik: %s, harapan %f" % [p, total])


func test_faktor_dikalikan() -> void:
	var s := _baru()
	var g: GameState.Group = null
	for k: GameState.Group in s.groups:
		if s.zones[k.to].kind == GameState.ZoneKind.PASAR:
			g = k
	Events.start(s, KONSER, g.to)
	Events.start(s, MUDIK)
	check(is_equal_approx(Events.trip_factor(s, g), 8.0), "4 x 2")


func test_demo() -> void:
	var s := _baru()
	var angkot := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var lain := _buka(s, ANGKOT, [_petak(4, 9), _petak(14, 9)])
	check(s.events.is_empty(), "membuka angkot tidak memicu demo")
	ok(Lines.remove(s, lain.id))
	check(_aktif(s, DEMO).size() == 1 and s.events[0].end_day == 3, "hapus angkot: demo 3 hari")
	check(not Transit.is_running(s, angkot), "angkot berhenti")
	var bus := _buka(s, BUS, [_petak(4, 29), _petak(14, 29)])
	check(Transit.is_running(s, bus), "bus tetap jalan")
	for i: int in 2:
		Game.end_day(s)
		check(not Transit.is_running(s, angkot), "masih demo")
	Game.end_day(s)
	check(Transit.is_running(s, angkot) and s.events.is_empty(), "demo selesai")


func test_demo_halte_terlayani() -> void:
	for mode: int in [BUS, KERETA]:
		var s := _baru()
		_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14), _petak(24, 14)])
		# Satu dari tiga halte: di bawah 50%.
		var sedikit := PackedInt32Array([_petak(4, 14), _petak(4, 29)])
		check(not Events.triggers_demo(s, mode, sedikit), "33% tidak memicu")
		_buka(s, mode, Array(sedikit))
		check(s.events.is_empty(), "33% tidak memicu demo")
		# Dua dari tiga halte, tepat berjarak 2 petak.
		var banyak := PackedInt32Array([_petak(4, 12), _petak(14, 12)])
		check(Events.triggers_demo(s, mode, banyak), "67% memicu")
		check(not Events.triggers_demo(s, ANGKOT, banyak), "angkot tidak memicu")
		_buka(s, mode, Array(banyak))
		check(_aktif(s, DEMO).size() == 1, "memicu demo, moda %d" % mode)
	var t := _baru()
	_buka(t, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	check(Events.triggers_demo(t, BUS, PackedInt32Array([_petak(4, 14), _petak(4, 29)])),
			"tepat 50% memicu")
	check(not Events.triggers_demo(t, KERETA, PackedInt32Array([_petak(4, 11), _petak(14, 11)])),
			"jarak 3 tidak terlayani")


func test_demo_ubah_halte_dan_perintah_ditolak() -> void:
	var s := _baru()
	_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var bus := _buka(s, BUS, [_petak(4, 29), _petak(14, 29)])
	var dekat := PackedInt32Array([_petak(4, 14), _petak(14, 14)])
	s.cash = 0
	check(Lines.open(s, BUS, dekat) != "", "harus ditolak")
	check(Lines.set_stops(s, bus.id, PackedInt32Array([_petak(4, 14), 0])) != "", "harus ditolak")
	check(Lines.remove(s, 999) != "", "harus ditolak")
	check(s.events.is_empty(), "perintah ditolak tidak memicu demo")
	s.cash = 1_000_000_000_000
	check(Lines.set_stops(s, bus.id, dekat) == "", "ubah halte")
	check(_aktif(s, DEMO).size() == 1, "ubah halte memicu demo")


func test_hapus_melunasi_hari_berjalan() -> void:
	for mode: int in [ANGKOT, KERETA]:
		var s := _baru()
		var line := _buka(s, mode, [_petak(4, 14), _petak(14, 14)])
		ok(Lines.set_fleet(s, line.id, 3))
		line.income_today = 200_000
		var biaya: int = 3 * Balance.VEHICLE_DAILY_COST[mode]
		if mode == KERETA:
			biaya += line.path.size() * Balance.RAIL_UPKEEP_PER_TILE
		var kas := s.cash
		ok(Lines.remove(s, line.id))
		check(s.cash == kas + 3 * Balance.VEHICLE_PRICE[mode] / 2 + 200_000 - biaya,
				"pelunasan moda %d: %d" % [mode, s.cash - kas])


func test_bisa_diulang() -> void:
	var hasil: Array = []
	for i: int in 2:
		var s := _baru()
		for hari: int in 400:
			Game.end_day(s)
		hasil.append([s.rng, s.events.map(func(e: GameState.Event) -> Array:
			return [e.kind, e.start_day, e.end_day, e.zone, e.tiles])])
	check(hasil[0] == hasil[1], "kejadian harus sama")
