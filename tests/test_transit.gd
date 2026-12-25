extends "res://tests/test_case.gd"

const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA


static func _petak(x: int, y: int) -> int:
	return y * 32 + x


## Permainan dengan kas cukup untuk membuka trayek apa saja.
func _baru() -> GameState:
	var s := Game.create(7)
	s.cash = 1_000_000_000_000
	return s


func _buka(s: GameState, mode: int, halte: Array) -> GameState.Line:
	var alasan := Lines.open(s, mode, PackedInt32Array(halte))
	check(alasan == "", "trayek %s harus terbuka: %s" % [halte, alasan])
	return s.lines.back()


func _banjir(s: GameState, tiles: PackedInt32Array) -> void:
	var e := GameState.Event.new()
	e.kind = GameState.EventKind.BANJIR
	e.start_day = 0
	e.end_day = 3
	e.tiles = tiles
	s.events.append(e)


func _cari(s: GameState, dari: int, ke: int) -> Transit.Trip:
	return Transit.build(s).find(dari, ke)


func _sama(a: float, b: float) -> bool:
	return absf(a - b) < 0.000001


func _rumus(t: Transit.Trip) -> float:
	return t.walk + t.wait + t.ride + Balance.TRANSFER_PENALTY * t.transfers + t.fare / 500.0


func test_rute_langsung() -> void:
	var s := _baru()
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	# 10 langkah angkot di jalan kosong, satu kendaraan bolak-balik.
	check(_sama(Transit.headway(s, line), 20.0 * Balance.MODE_MINUTES[ANGKOT]), "headway: %f" % Transit.headway(s, line))
	var t := _cari(s, _petak(4, 13), _petak(14, 16))
	check(t != null, "rute harus ada")
	if t == null:
		return
	check(_sama(t.walk, 3 * Balance.WALK_MINUTES), "walk: %f" % t.walk)
	check(_sama(t.wait, Transit.headway(s, line) / 2.0), "wait harus setengah headway: %f" % t.wait)
	check(_sama(t.ride, 10.0 * Balance.MODE_MINUTES[ANGKOT]), "ride: %f" % t.ride)
	check(t.transfers == 0 and t.fare == Balance.DEFAULT_FARE[ANGKOT], "transit/tarif salah")
	check(_sama(t.cost, _rumus(t)), "cost tidak sesuai rumus: %f" % t.cost)
	check(t.lines == PackedInt32Array([line.id]), "lines salah")
	check(t.board == PackedInt32Array([_petak(4, 14)]), "board salah")
	check(t.alight == PackedInt32Array([_petak(14, 14)]), "alight salah")


func test_arah_balik() -> void:
	var s := _baru()
	_buka(s, ANGKOT, [_petak(4, 14), _petak(9, 14), _petak(14, 14)])
	var t := _cari(s, _petak(14, 14), _petak(4, 14))
	check(t != null and _sama(t.ride, 10.0 * Balance.MODE_MINUTES[ANGKOT]) and t.walk == 0.0, "trayek harus dua arah")
	check(t != null and t.board[0] == _petak(14, 14) and t.alight[0] == _petak(4, 14), "halte balik salah")


func test_waktu_tempuh_mengikuti_macet() -> void:
	var s := _baru()
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	s.road_load[_petak(8, 14)] = 2.0 * Balance.ROAD_CAPACITY
	var lambat := Roads.tile_minutes(s, _petak(8, 14), ANGKOT)
	var ride := 9 * Balance.MODE_MINUTES[ANGKOT] + lambat
	var t := _cari(s, _petak(4, 14), _petak(14, 14))
	check(t != null and _sama(t.ride, ride), "ride harus ikut macet")
	check(_sama(Transit.headway(s, line), 2.0 * ride), "headway harus ikut macet")


func test_transit() -> void:
	var s := _baru()
	var datar := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var tegak := _buka(s, BUS, [_petak(14, 14), _petak(14, 24)])
	# Bus melayani separuh halte angkot sehingga memicu demo, yang tidak diuji di sini.
	s.events.clear()
	var t := _cari(s, _petak(4, 14), _petak(14, 24))
	check(t != null, "rute harus ada")
	if t == null:
		return
	check(t.transfers == 1, "harus satu transit: %d" % t.transfers)
	check(t.lines == PackedInt32Array([datar.id, tegak.id]), "lines salah: %s" % t.lines)
	check(t.board == PackedInt32Array([_petak(4, 14), _petak(14, 14)]), "board salah")
	check(t.alight == PackedInt32Array([_petak(14, 14), _petak(14, 24)]), "alight salah")
	check(_sama(t.wait, (Transit.headway(s, datar) + Transit.headway(s, tegak)) / 2.0), "wait salah")
	check(t.fare == datar.fare + tegak.fare, "tarif harus dijumlah")
	check(_sama(t.ride, 10.0 * (Balance.MODE_MINUTES[ANGKOT] + Balance.MODE_MINUTES[BUS])) and t.walk == 0.0, "ride/walk salah")
	check(_sama(t.cost, _rumus(t)), "cost tidak sesuai rumus")


func test_transit_jalan_kaki() -> void:
	for jarak: int in [2, 3]:
		var s := _baru()
		_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
		_buka(s, ANGKOT, [_petak(14, 14 + jarak), _petak(14, 24)])
		var t := _cari(s, _petak(4, 14), _petak(14, 24))
		if jarak == 2:
			check(t != null and t.transfers == 1, "transit 2 petak harus boleh")
			check(t != null and _sama(t.walk, 2 * Balance.WALK_MINUTES), "walk harus memuat jalan transit")
			check(t != null and _sama(t.cost, _rumus(t)), "cost tidak sesuai rumus")
		else:
			check(t == null, "transit 3 petak tidak boleh")


func test_paling_banyak_dua_transit() -> void:
	var s := _baru()
	_buka(s, KERETA, [_petak(0, 0), _petak(10, 0)])
	_buka(s, KERETA, [_petak(10, 0), _petak(20, 0)])
	_buka(s, KERETA, [_petak(20, 0), _petak(30, 0)])
	_buka(s, KERETA, [_petak(30, 0), _petak(30, 10)])
	var t := _cari(s, _petak(0, 0), _petak(30, 0))
	check(t != null and t.transfers == 2 and t.lines.size() == 3, "dua transit harus boleh")
	check(_cari(s, _petak(0, 0), _petak(30, 10)) == null, "tiga transit tidak boleh")


func test_halte_terlalu_jauh() -> void:
	var s := _baru()
	_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var net := Transit.build(s)
	check(net.find(_petak(4, 10), _petak(14, 18)) != null, "4 petak harus terjangkau")
	check(net.find(_petak(4, 9), _petak(14, 14)) == null, "asal 5 petak harus null")
	check(net.find(_petak(4, 14), _petak(14, 19)) == null, "tujuan 5 petak harus null")
	check(net.find(_petak(2, 11), _petak(14, 14)) == null, "jarak Manhattan 5 harus null")


func test_tanpa_trayek() -> void:
	var s := _baru()
	check(_cari(s, _petak(4, 14), _petak(14, 14)) == null, "tanpa trayek harus null")


func test_armada_nol() -> void:
	var s := _baru()
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	ok(Lines.set_fleet(s, line.id, 0))
	check(Transit.headway(s, line) == INF, "headway harus INF")
	check(not Transit.is_running(s, line), "tidak boleh beroperasi")
	check(_cari(s, _petak(4, 14), _petak(14, 14)) == null, "rute harus null")


func test_terputus_banjir() -> void:
	var s := _baru()
	var bus := _buka(s, BUS, [_petak(4, 14), _petak(14, 14)])
	var angkot := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var kereta := _buka(s, KERETA, [_petak(4, 14), _petak(14, 14)])
	_banjir(s, PackedInt32Array([_petak(8, 14)]))
	check(not Transit.is_running(s, bus) and Transit.headway(s, bus) == INF, "bus harus berhenti")
	check(not Transit.is_running(s, angkot), "angkot harus berhenti")
	check(Transit.is_running(s, kereta) and Transit.headway(s, kereta) < INF, "kereta tetap jalan")
	var t := _cari(s, _petak(4, 14), _petak(14, 14))
	check(t != null and t.lines == PackedInt32Array([kereta.id]), "hanya kereta yang dipakai")
	s.day = 3
	check(Transit.is_running(s, bus), "bus jalan lagi setelah banjir surut")


func test_armada_menurunkan_biaya() -> void:
	var s := _baru()
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var sedikit := _cari(s, _petak(4, 14), _petak(14, 14))
	ok(Lines.set_fleet(s, line.id, 5))
	var banyak := _cari(s, _petak(4, 14), _petak(14, 14))
	check(sedikit != null and banyak != null and banyak.cost < sedikit.cost, "biaya harus turun")


func test_tarif_ikut_dipertimbangkan() -> void:
	var s := _baru()
	var mahal := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var murah := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	ok(Lines.set_fare(s, mahal.id, Balance.MAX_FARE))
	var t := _cari(s, _petak(4, 14), _petak(14, 14))
	check(t != null and t.lines == PackedInt32Array([murah.id]), "harus memilih yang murah")


func test_seri_pilih_id_terkecil() -> void:
	var s := _baru()
	var a := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var c := _buka(s, ANGKOT, [_petak(14, 14), _petak(14, 24)])
	_buka(s, ANGKOT, [_petak(14, 14), _petak(14, 24)])
	# Urutan daftar tidak boleh berpengaruh.
	s.lines.reverse()
	var t := _cari(s, _petak(4, 14), _petak(14, 24))
	check(t != null and t.lines == PackedInt32Array([a.id, c.id]), "seri harus ke id terkecil")


func test_path_melewati_petak_dua_kali() -> void:
	var s := _baru()
	# Ke timur sampai 14, lalu balik ke barat melewati petak 9 untuk kedua kalinya.
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14), _petak(9, 14)])
	check(_sama(Transit.headway(s, line), 2 * 15 * Balance.MODE_MINUTES[ANGKOT]), "headway memakai seluruh path")
	var t := _cari(s, _petak(14, 18), _petak(9, 10))
	check(t != null and t.board[0] == _petak(14, 14) and t.alight[0] == _petak(9, 14), "halte salah")
	check(t != null and _sama(t.ride, 5 * Balance.MODE_MINUTES[ANGKOT]), "ride dari posisi halte, bukan petak pertama")
	# Halte yang sama muncul dua kali di daftar halte.
	var u := _baru()
	_buka(u, ANGKOT, [_petak(9, 14), _petak(14, 14), _petak(9, 14), _petak(4, 14)])
	t = _cari(u, _petak(14, 14), _petak(4, 14))
	check(t != null and _sama(t.ride, 10 * Balance.MODE_MINUTES[ANGKOT]), "posisi kedua halte berulang harus dipakai")


func test_harus_naik_trayek() -> void:
	var s := _baru()
	_buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	var t := _cari(s, _petak(4, 13), _petak(4, 15))
	check(t == null, "rute tanpa naik trayek tidak boleh")


## Biaya termurah dengan mencoba semua rangkaian sampai 3 kali naik.
func _coba_semua(s: GameState, dari: int, ke: int) -> float:
	var daftar: Array = []
	for line: GameState.Line in s.lines:
		if not Transit.is_running(s, line):
			continue
		var waktu: Array[float] = [0.0]
		var pos := 0
		var menit := 0.0
		for halte: int in range(1, line.stops.size()):
			while true:
				menit += (Roads.tile_minutes(s, line.path[pos], line.mode)
						+ Roads.tile_minutes(s, line.path[pos + 1], line.mode)) / 2.0
				pos += 1
				if line.path[pos] == line.stops[halte]:
					break
			waktu.append(menit)
		daftar.append([line, waktu, Transit.headway(s, line) / 2.0 + line.fare / 500.0])
	return _telusuri(daftar, dari, ke, -1, 0)


func _jarak(a: int, b: int) -> int:
	return absi(a % 32 - b % 32) + absi(floori(a / 32.0) - floori(b / 32.0))


func _telusuri(daftar: Array, di: int, ke: int, sebelum: int, naik: int) -> float:
	var terbaik := INF
	for i: int in daftar.size():
		if i == sebelum:
			continue
		var line: GameState.Line = daftar[i][0]
		var waktu: Array[float] = daftar[i][1]
		for a: int in line.stops.size():
			var kaki := _jarak(di, line.stops[a])
			if kaki > (4 if naik == 0 else 2):
				continue
			for b: int in line.stops.size():
				if line.stops[a] == line.stops[b]:
					continue
				var biaya: float = kaki * Balance.WALK_MINUTES + daftar[i][2] \
						+ absf(waktu[a] - waktu[b]) + (Balance.TRANSFER_PENALTY if naik > 0 else 0.0)
				var akhir := _jarak(line.stops[b], ke)
				if akhir <= 4:
					terbaik = minf(terbaik, biaya + akhir * Balance.WALK_MINUTES)
				if naik < 2:
					terbaik = minf(terbaik, biaya + _telusuri(daftar, line.stops[b], ke, i, naik + 1))
	return terbaik


func test_sama_dengan_coba_semua() -> void:
	var acak := RandomNumberGenerator.new()
	acak.seed = 11
	var ketemu := [0, 0, 0]
	# Halte angkot dan bus harus di jalan, di daerah yang sama dengan halte kereta.
	var jalan: Array[int] = []
	var kota_awal := Game.create(7)
	for y: int in 18:
		for x: int in 18:
			if kota_awal.road[_petak(x, y)] == 1:
				jalan.append(_petak(x, y))
	for kota: int in 4:
		var s := _baru()
		for tile: int in s.road_load.size():
			s.road_load[tile] = acak.randf_range(0.0, 300.0)
		for i: int in 5:
			var mode: int = [KERETA, ANGKOT, BUS][(kota + i) % 3]
			var halte: Array = []
			while halte.size() < 4:
				var tile: int = _petak(acak.randi_range(0, 5) * 3, acak.randi_range(0, 5) * 3) if mode == KERETA \
						else jalan[acak.randi_range(0, jalan.size() - 1)]
				if halte.is_empty() or halte.back() != tile:
					halte.append(tile)
			var line := _buka(s, mode, halte)
			ok(Lines.set_fleet(s, line.id, acak.randi_range(1, Balance.MAX_FLEET)))
			ok(Lines.set_fare(s, line.id, acak.randi_range(0, 8000)))
		var net := Transit.build(s)
		for i: int in 40:
			var dari := _petak(acak.randi_range(0, 17), acak.randi_range(0, 17))
			var ke := _petak(acak.randi_range(0, 17), acak.randi_range(0, 17))
			var harapan := _coba_semua(s, dari, ke)
			var t := net.find(dari, ke)
			var hasil := INF if t == null else t.cost
			check(hasil == harapan or _sama(hasil, harapan),
					"kota %d, %d ke %d: %f, seharusnya %f" % [kota, dari, ke, hasil, harapan])
			if t != null:
				ketemu[t.transfers] += 1
				check(_sama(t.cost, _rumus(t)), "cost tidak sesuai rumus")
	check(ketemu.min() > 0, "contoh harus mencakup 0, 1, dan 2 transit: %s" % [ketemu])
