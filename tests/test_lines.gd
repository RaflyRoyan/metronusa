extends "res://tests/test_case.gd"

## Petak di ruas jalan lurus y = 14 (x 2 sampai 29).
const A := 14 * 32 + 4
const B := 14 * 32 + 9
const C := 14 * 32 + 14
## Petak bukan jalan.
const SAWAH := 0
const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA


func _baru() -> GameState:
	return Game.create(7)


## Permainan dengan satu trayek angkot A-B.
func _dengan_trayek() -> GameState:
	var s := _baru()
	ok(Lines.open(s, ANGKOT, PackedInt32Array([A, B])))
	return s


## Cuplikan seluruh bagian state yang boleh diubah perintah.
func _cuplik(s: GameState) -> Array:
	return [s.cash, s.next_line_id, s.bus_lane.duplicate(), s.lines.map(func(l: GameState.Line) -> Array:
		return [l.id, l.mode, l.stops.duplicate(), l.path.duplicate(), l.fleet, l.fare, l.opened_day]),
		s.groups.map(func(g: GameState.Group) -> Array: return [g.lines.duplicate(), g.transit_cost, g.fare])]


## Perintah harus ditolak dengan alasan dan tanpa mengubah state.
func _tolak(s: GameState, perintah: Callable, nama: String) -> void:
	var sebelum := _cuplik(s)
	var alasan: String = perintah.call()
	check(alasan != "", "%s harus ditolak" % nama)
	check(_cuplik(s) == sebelum, "%s tidak boleh mengubah state" % nama)


func _banjir(s: GameState, tiles: PackedInt32Array) -> void:
	var e := GameState.Event.new()
	e.kind = GameState.EventKind.BANJIR
	e.start_day = 0
	e.end_day = 3
	e.tiles = tiles
	s.events.append(e)


func _kelompok(s: GameState, lines: PackedInt32Array) -> GameState.Group:
	var g := GameState.Group.new()
	g.lines = lines
	g.transit_cost = 20.0
	s.groups.append(g)
	return g


func test_permainan_baru() -> void:
	var s := _baru()
	check(s.rng == 7, "rng harus dari seed")
	check(s.cash == Balance.START_CASH, "kas awal salah")
	check(s.day == 0 and s.period == 0, "mulai hari 0 periode 0")
	check(s.avg_speed == 1.0, "kecepatan awal 1,0")
	check(s.result == GameState.Result.MAIN, "status harus MAIN")
	check(s.lines.is_empty() and s.events.is_empty(), "belum ada trayek, kejadian")
	check(not s.groups.is_empty(), "kelompok warga harus sudah dibentuk")
	check(s.road.size() == 1024 and not s.zones.is_empty(), "kota harus terisi")


func test_harga_moda() -> void:
	for harga: Array[int] in [Balance.STOP_PRICE, Balance.VEHICLE_PRICE]:
		check(harga[ANGKOT] < harga[BUS] and harga[BUS] * 10 <= harga[KERETA],
				"angkot termurah, kereta jauh termahal")


func test_buka_trayek() -> void:
	var s := _baru()
	s.day = 12
	var halte := PackedInt32Array([A, B, C])
	var biaya := Lines.quote(s, ANGKOT, halte)
	check(biaya == 3 * Balance.STOP_PRICE[ANGKOT] + Balance.VEHICLE_PRICE[ANGKOT], "quote angkot salah: %d" % biaya)
	check(Lines.open(s, ANGKOT, halte) == "", "harus berhasil")
	check(s.cash == Balance.START_CASH - biaya, "kas harus berkurang sebesar quote")
	check(s.lines.size() == 1, "harus ada satu trayek")
	var t := s.lines[0]
	check(t.mode == ANGKOT and t.fleet == 1 and t.opened_day == 12, "data trayek salah")
	check(t.fare == Balance.DEFAULT_FARE[ANGKOT], "tarif bawaan salah")
	check(t.stops == PackedInt32Array([A, B, C]), "halte salah")
	check(t.path == PackedInt32Array(range(A, C + 1)), "path harus lurus tanpa petak ganda di sambungan")
	check(Lines.find(s, t.id) == t, "find harus menemukan trayek")
	check(Lines.find(s, t.id + 1) == null, "id asing harus null")
	halte[0] = SAWAH
	check(t.stops[0] == A, "halte trayek tidak boleh ikut berubah dengan array pemanggil")
	check(Lines.open(s, BUS, PackedInt32Array([A, B])) == "", "bus harus berhasil")
	check(s.lines[1].id != t.id, "id harus unik")
	check(s.lines[1].fare == Balance.DEFAULT_FARE[BUS], "tarif bawaan bus salah")


func test_halte_tidak_valid() -> void:
	var s := _baru()
	var kasus: Array[PackedInt32Array] = [
		PackedInt32Array(), PackedInt32Array([A]), PackedInt32Array([A, A]),
		PackedInt32Array([A, B, B]), PackedInt32Array([A, SAWAH]),
		PackedInt32Array([A, -1]), PackedInt32Array([A, 1024]),
	]
	for halte: PackedInt32Array in kasus:
		for mode: int in [ANGKOT, BUS]:
			_tolak(s, Lines.open.bind(s, mode, halte), "halte %s moda %d" % [halte, mode])
			check(Lines.quote(s, mode, halte) == 0, "quote %s harus 0" % halte)
	for halte: PackedInt32Array in [PackedInt32Array([A]), PackedInt32Array([A, A]), PackedInt32Array([A, 1024])]:
		_tolak(s, Lines.open.bind(s, KERETA, halte), "kereta %s" % halte)
		check(Lines.quote(s, KERETA, halte) == 0, "quote kereta %s harus 0" % halte)
	for mode: int in [-1, 3]:
		_tolak(s, Lines.open.bind(s, mode, PackedInt32Array([A, B])), "moda %d" % mode)
		check(Lines.quote(s, mode, PackedInt32Array([A, B])) == 0, "quote moda %d harus 0" % mode)


func test_halte_banjir_dan_jalan_terputus() -> void:
	var s := _baru()
	_banjir(s, PackedInt32Array([B]))
	_tolak(s, Lines.open.bind(s, ANGKOT, PackedInt32Array([A, B])), "halte kebanjiran")
	s = _baru()
	s.road.fill(0)
	for t: int in [A, A + 1, C]:
		s.road[t] = 1
	_tolak(s, Lines.open.bind(s, BUS, PackedInt32Array([A, A + 1, C])), "ruas kedua tanpa rute")


func test_kas_kurang() -> void:
	var s := _baru()
	var halte := PackedInt32Array([A, B])
	s.cash = Lines.quote(s, ANGKOT, halte) - 1
	var sebelum := _cuplik(s)
	check(Lines.open(s, ANGKOT, halte) == "Kas tidak cukup", "alasan salah")
	check(_cuplik(s) == sebelum, "state tidak boleh berubah")
	s.cash += 1
	check(Lines.open(s, ANGKOT, halte) == "" and s.cash == 0, "kas pas harus cukup")
	var id := s.lines[0].id
	check(Lines.set_fleet(s, id, 2) == "Kas tidak cukup", "tambah armada tanpa kas")
	check(Lines.set_stops(s, id, PackedInt32Array([A, B, C])) == "Kas tidak cukup", "tambah halte tanpa kas")
	check(Lines.set_bus_lane(s, PackedInt32Array([A]), true) == "Kas tidak cukup", "jalur khusus tanpa kas")
	check(s.lines[0].fleet == 1 and s.lines[0].stops == halte and s.bus_lane[A] == 0, "state tidak boleh berubah")
	s.cash = -100
	check(Lines.set_stops(s, id, PackedInt32Array([B, A])) == "", "perintah gratis boleh saat kas minus")
	check(Lines.set_fleet(s, id, 0) == "", "kurangi armada boleh saat kas minus")


func test_rel_sendiri() -> void:
	var s := _baru()
	var halte := PackedInt32Array([0, 2 * 32 + 3, 32 + 1])
	var rel := PackedInt32Array([0, 1, 2, 3, 35, 67, 66, 65, 33])
	var biaya := Lines.quote(s, KERETA, halte)
	check(biaya == 3 * Balance.STOP_PRICE[KERETA] + rel.size() * Balance.RAIL_PRICE_PER_TILE
			+ Balance.VEHICLE_PRICE[KERETA], "quote kereta salah: %d" % biaya)
	var pendek := Lines.quote(s, KERETA, PackedInt32Array([0, 3]))
	var panjang := Lines.quote(s, KERETA, PackedInt32Array([0, 8]))
	check(panjang - pendek == 5 * Balance.RAIL_PRICE_PER_TILE, "biaya harus sebanding panjang rel")
	s.cash = biaya
	_banjir(s, PackedInt32Array([1]))
	check(Lines.open(s, KERETA, halte) == "", "kereta harus berhasil")
	check(s.lines[0].path == rel, "rel mendatar lalu tegak: %s" % s.lines[0].path)
	check(s.cash == 0, "kas salah")


func test_armada() -> void:
	var s := _dengan_trayek()
	var id := s.lines[0].id
	var harga := Balance.VEHICLE_PRICE[ANGKOT]
	var kas := s.cash
	check(Lines.set_fleet(s, id, 5) == "", "tambah armada")
	check(s.lines[0].fleet == 5 and s.cash == kas - 4 * harga, "harga tambah armada salah")
	check(Lines.set_fleet(s, id, 2) == "", "kurangi armada")
	check(s.lines[0].fleet == 2 and s.cash == kas - 4 * harga + 3 * harga / 2, "pengembalian 50% salah")


func test_batas() -> void:
	var s := _dengan_trayek()
	var id := s.lines[0].id
	for n: int in [-1, Balance.MAX_FLEET + 1]:
		_tolak(s, Lines.set_fleet.bind(s, id, n), "armada %d" % n)
	for rupiah: int in [-1, Balance.MAX_FARE + 1]:
		_tolak(s, Lines.set_fare.bind(s, id, rupiah), "tarif %d" % rupiah)
	for rupiah: int in [0, Balance.MAX_FARE]:
		check(Lines.set_fare(s, id, rupiah) == "" and s.lines[0].fare == rupiah, "tarif %d harus boleh" % rupiah)
	for n: int in [Balance.MAX_FLEET, 0]:
		check(Lines.set_fleet(s, id, n) == "" and s.lines[0].fleet == n, "armada %d harus boleh" % n)


func test_id_asing() -> void:
	var s := _dengan_trayek()
	var id := s.lines[0].id + 1
	_tolak(s, Lines.set_stops.bind(s, id, PackedInt32Array([A, C])), "set_stops")
	_tolak(s, Lines.set_fleet.bind(s, id, 2), "set_fleet")
	_tolak(s, Lines.set_fare.bind(s, id, 1000), "set_fare")
	_tolak(s, Lines.remove.bind(s, id), "remove")


func test_ubah_halte() -> void:
	var s := _dengan_trayek()
	var t := s.lines[0]
	ok(Lines.set_fleet(s, t.id, 3))
	ok(Lines.set_fare(s, t.id, 1234))
	s.day = 9
	var kas := s.cash
	check(Lines.set_stops(s, t.id, PackedInt32Array([A, B, C])) == "", "tambah halte")
	check(s.cash == kas - Balance.STOP_PRICE[ANGKOT], "hanya selisih yang dibayar")
	check(Lines.find(s, t.id) == t and t.fleet == 3 and t.fare == 1234 and t.opened_day == 0, "data harus tetap")
	check(t.path == PackedInt32Array(range(A, C + 1)), "path harus diperbarui")
	kas = s.cash
	check(Lines.set_stops(s, t.id, PackedInt32Array([A, B])) == "", "kurangi halte")
	check(s.cash == kas, "tidak ada pengembalian")
	_tolak(s, Lines.set_stops.bind(s, t.id, PackedInt32Array([A, SAWAH])), "halte di luar jalan")


func test_ubah_halte_saat_halte_lama_banjir() -> void:
	var s := _dengan_trayek()
	_banjir(s, PackedInt32Array([A]))
	var kas := s.cash
	check(Lines.set_stops(s, s.lines[0].id, PackedInt32Array([B, C])) == "", "pindah dari halte banjir")
	check(s.cash == kas, "harga lama tetap diperhitungkan")


func test_ubah_rel() -> void:
	var s := _baru()
	s.cash = 1_000_000_000_000
	ok(Lines.open(s, KERETA, PackedInt32Array([0, 3])))
	var kas := s.cash
	check(Lines.set_stops(s, s.lines[0].id, PackedInt32Array([0, 5])) == "", "perpanjang rel")
	check(s.cash == kas - 2 * Balance.RAIL_PRICE_PER_TILE, "bayar rel tambahan saja")


func test_hapus_trayek() -> void:
	var s := _dengan_trayek()
	var id := s.lines[0].id
	ok(Lines.set_fleet(s, id, 3))
	var kas := s.cash
	check(Lines.remove(s, id) == "", "hapus")
	check(s.lines.is_empty() and Lines.find(s, id) == null, "trayek harus hilang")
	check(s.cash == kas + 3 * Balance.VEHICLE_PRICE[ANGKOT] / 2 - 3 * Balance.VEHICLE_DAILY_COST[ANGKOT],
			"pengembalian armada dikurangi biaya hari berjalan salah")
	ok(Lines.open(s, ANGKOT, PackedInt32Array([A, B])))
	check(s.lines[0].id != id, "id lama tidak boleh dipakai lagi")


func test_hapus_membersihkan_rujukan() -> void:
	for ubah: bool in [false, true]:
		var s := _dengan_trayek()
		ok(Lines.open(s, BUS, PackedInt32Array([B, C])))
		var id := s.lines[0].id
		var lain := s.lines[1].id
		var kena := _kelompok(s, PackedInt32Array([lain, id]))
		var aman := _kelompok(s, PackedInt32Array([lain]))
		var alasan := Lines.set_stops(s, id, PackedInt32Array([A, C])) if ubah else Lines.remove(s, id)
		check(alasan == "", "perintah harus berhasil")
		check(kena.lines.is_empty() and kena.transit_cost == -1.0, "rujukan harus dibersihkan, ubah=%s" % ubah)
		check(aman.lines == PackedInt32Array([lain]) and aman.transit_cost == 20.0, "kelompok lain harus tetap")


func test_jalur_khusus() -> void:
	var s := _baru()
	var kas := s.cash
	var harga := Balance.BUS_LANE_PRICE
	check(Lines.set_bus_lane(s, PackedInt32Array([A, B, A]), true) == "", "pasang")
	check(s.bus_lane[A] == 1 and s.bus_lane[B] == 1 and s.cash == kas - 2 * harga, "petak ganda dibayar sekali")
	check(Lines.set_bus_lane(s, PackedInt32Array([A, C]), true) == "", "tambah")
	check(s.cash == kas - 3 * harga, "hanya petak baru yang dibayar")
	check(Lines.set_bus_lane(s, PackedInt32Array([A, B]), false) == "", "cabut")
	check(s.bus_lane[A] == 0 and s.bus_lane[C] == 1 and s.cash == kas - 3 * harga, "cabut tanpa pengembalian")
	for petak: int in [SAWAH, -1, 1024]:
		for on: bool in [true, false]:
			_tolak(s, Lines.set_bus_lane.bind(s, PackedInt32Array([C, petak]), on), "petak %d" % petak)


## Seed dan perintah yang sama harus menghasilkan state yang sama.
func test_bisa_diulang() -> void:
	var hasil: Array = []
	for i: int in 2:
		var s := _baru()
		s.cash = 1_000_000_000_000
		ok(Lines.open(s, ANGKOT, PackedInt32Array([A, B])))
		ok(Lines.open(s, KERETA, PackedInt32Array([0, 3])))
		ok(Lines.open(s, BUS, PackedInt32Array([B, C])))
		ok(Lines.set_stops(s, 1, PackedInt32Array([A, B, C])))
		ok(Lines.set_fleet(s, 2, 4))
		ok(Lines.set_fare(s, 1, 5000))
		ok(Lines.set_bus_lane(s, PackedInt32Array([A, B]), true))
		ok(Lines.remove(s, 3))
		hasil.append([_cuplik(s), s.rng, s.day, s.period, s.road.duplicate(), s.low.duplicate(),
				s.road_load.duplicate(), s.zones.map(func(z: GameState.Zone) -> Array:
					return [z.id, z.tile, z.kind, z.size]),
				s.events.size(), s.avg_speed, s.result, s.share_history.duplicate(), s.negative_days, s.jam_days,
				s.transit_trips_today, s.trips_today, s.speed_today,
				s.lines.map(func(l: GameState.Line) -> Array:
					return [l.riders, l.income, l.cost, l.riders_today, l.income_today])])
	check(hasil[0] == hasil[1], "dua permainan harus sama")


func test_alasan_tarif_memakai_format_rupiah() -> void:
	var s := _dengan_trayek()
	check(Lines.set_fare(s, s.lines[0].id, -1).contains(Rupiah.full(Balance.MAX_FARE)), "format rupiah")


func test_biaya_ubah_halte() -> void:
	var s := _dengan_trayek()
	var t: GameState.Line = s.lines[0]
	var panjang := PackedInt32Array([A, B, C])
	var biaya: int = Lines.quote_change(s, t, panjang)
	var kas: int = s.cash
	ok(Lines.set_stops(s, t.id, panjang))
	check(biaya == Balance.STOP_PRICE[ANGKOT] and kas - s.cash == biaya, "biaya harus sama dengan yang dibayar")
	check(Lines.quote_change(s, t, PackedInt32Array([A, B])) == 0, "memendekkan trayek gratis")
	check(Lines.quote_change(s, t, PackedInt32Array([A])) == 0, "halte tidak valid bernilai 0")
