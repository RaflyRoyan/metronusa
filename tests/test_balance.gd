extends "res://tests/test_case.gd"
## Keseimbangan permainan dengan pemain otomatis. Penguji memberi tiap test proses sendiri, jadi
## permainan 10 tahun dipecah per strategi dan seed.

const Players := preload("res://tests/players.gd")
const TAHUN := 12 * Balance.DAYS_PER_MONTH
## Pemain campuran yang menyesuaikan tarif menang di tahun 6,4 pada seed 1, tidak lama sebelum hari
## ini.
const HARI_MENANG := 6 * TAHUN + TAHUN / 2


func test_diam_saja_1() -> void:
	_diam(1)


func test_diam_saja_2() -> void:
	_diam(2)


func test_diam_saja_3() -> void:
	_diam(3)


func test_hanya_angkot_1() -> void:
	_satu_moda("hanya angkot", 1, Players.hanya_angkot(), Players.ANGKOT)


func test_hanya_angkot_2() -> void:
	_satu_moda("hanya angkot", 2, Players.hanya_angkot(), Players.ANGKOT)


func test_hanya_angkot_3() -> void:
	_satu_moda("hanya angkot", 3, Players.hanya_angkot(), Players.ANGKOT)


func test_hanya_bus_1() -> void:
	_hanya_bus(1)


func test_hanya_bus_2() -> void:
	_hanya_bus(2)


func test_hanya_bus_3() -> void:
	_hanya_bus(3)


func test_hanya_kereta_1() -> void:
	_satu_moda("hanya kereta", 1, Players.hanya_kereta(), Players.KERETA)


func test_hanya_kereta_2() -> void:
	_satu_moda("hanya kereta", 2, Players.hanya_kereta(), Players.KERETA)


func test_hanya_kereta_3() -> void:
	_satu_moda("hanya kereta", 3, Players.hanya_kereta(), Players.KERETA)


func test_campuran_1() -> void:
	_campuran(1)


func test_campuran_2() -> void:
	_campuran(2)


func test_campuran_3() -> void:
	_campuran(3)


## Tarif ekstrem tidak boleh menang lebih cepat daripada tarif yang disesuaikan.
func test_tarif_nol_tidak_unggul() -> void:
	_tarif_tetap("campuran tarif 0", 0)


func test_tarif_tertinggi_tidak_unggul() -> void:
	_tarif_tetap("campuran tarif tertinggi", Balance.MAX_FARE)


## Membeli semua bus yang terbeli tanpa jalur khusus dan tanpa menyisakan kas.
func test_bangun_berlebihan_bangkrut() -> void:
	var s := Game.create(1)
	var rencana: Array = Players.hanya_bus()
	while s.result == GameState.Result.MAIN and s.day < 3 * TAHUN:
		if s.period == 0 and s.lines.size() < rencana.size() and Lines.open(s, GameState.Mode.BUS,
				Players.petak(rencana[s.lines.size()][1])) == "":
			var armada: int = Balance.MAX_FLEET
			while Lines.set_fleet(s, s.lines.back().id, armada) != "":
				armada -= 1
		Game.step(s)
	check(s.result == GameState.Result.KAS_HABIS, "harus bangkrut: %s, kas %s" % [
			GameState.Result.find_key(s.result), Rupiah.short(s.cash)])


func test_angkot_pertama() -> void:
	var s := Game.create(1)
	check(Lines.open(s, GameState.Mode.ANGKOT, Players.petak(Players.hanya_angkot()[0][1])) == "",
			"trayek angkot pertama harus langsung terbeli")
	check(Lines.set_fleet(s, s.lines[0].id, Balance.MAX_FLEET) == "", "armadanya juga")
	var masuk: int = 0
	var biaya: int = 0
	for i: int in 60 * Balance.PERIODS_PER_DAY:
		Game.step(s)
		if s.period == 0 and s.day > 30:
			masuk += s.lines[0].income
			biaya += s.lines[0].cost
	check(masuk >= 0.8 * biaya, "biaya harus hampir tertutup: masuk %d, biaya %d" % [masuk, biaya])
	check(Demand.share(s) >= 0.01, "porsi harus terlihat berubah: %f" % Demand.share(s))


## Trayek pertama yang ditunjukkan petunjuk harus terasa berhasil, paling banyak dengan beberapa
## angkot tambahan.
func test_trayek_petunjuk() -> void:
	for game_seed: int in [1, 2, 3]:
		var hasil: Array[float] = []
		for armada: int in [1, 3]:
			var s := Game.create(game_seed)
			var halte := PackedInt32Array()
			for step: Hint.Step in [Hint.Step.HALTE_RUMAH, Hint.Step.HALTE_TUJUAN]:
				halte.append(CityMap.road_next_to(s, s.zones[Hint.zones_for(s, step)[0]].tile))
			ok(Lines.open(s, GameState.Mode.ANGKOT, halte))
			ok(Lines.set_fleet(s, s.lines[0].id, armada))
			var masuk: int = 0
			var biaya: int = 0
			var orang: int = 0
			for i: int in 60 * Balance.PERIODS_PER_DAY:
				Game.step(s)
				if s.period == 0 and s.day > 15:
					masuk += s.lines[0].income
					biaya += s.lines[0].cost
					orang += s.lines[0].riders
			hasil.append(masuk / float(biaya))
			check(orang / 45 >= (40 if armada == 1 else 200), "seed %d, %d angkot: hanya %d orang sehari" % [game_seed, armada, orang / 45])
		print("trayek petunjuk seed %d: pendapatan dibanding biaya %.2f (1 angkot), %.2f (3 angkot)" % [
				game_seed, hasil[0], hasil[1]])
		check(maxf(hasil[0], hasil[1]) >= 0.9, "biaya harus tertutup: %s" % [hasil])


## Hari pertama padat tetapi masuk akal, lalu makin parah, dan lapisan kemacetan selalu
## membedakan petak yang padat dari yang paling macet.
func test_macet_awal_wajar() -> void:
	var s := Game.create(1)
	Game.step(s)
	var awal: float = _menit_tengah(s)
	var tingkat: Array[int] = _petak_per_tingkat(s)
	print("jam sibuk pertama: %.0f menit, petak per tingkat %s" % [awal, tingkat])
	check(awal <= 60.0, "perjalanan motor biasa terlalu lama: %.0f menit" % awal)
	_terbedakan(tingkat)
	while s.day < 3 * TAHUN or s.period != 1:
		Game.step(s)
	tingkat = _petak_per_tingkat(s)
	print("tahun ke-4: %.0f menit, petak per tingkat %s" % [_menit_tengah(s), tingkat])
	check(_menit_tengah(s) >= 1.5 * awal, "kemacetan harus jelas memburuk")
	_terbedakan(tingkat)


func _terbedakan(tingkat: Array[int]) -> void:
	check(tingkat.min() >= 0.15 * _jumlah(tingkat), "tiap tingkat harus terpakai: %s" % [tingkat])
	check(tingkat[2] <= 0.4 * _jumlah(tingkat), "tingkat terparah terlalu luas: %s" % [tingkat])


func _jumlah(isi: Array[int]) -> int:
	return isi.reduce(func(a: int, b: int) -> int: return a + b, 0)


## Jumlah petak di tiap warna lapisan kemacetan: padat, macet, macet parah.
func _petak_per_tingkat(s: GameState) -> Array[int]:
	var hasil: Array[int] = [0, 0, 0]
	for tile: int in s.road.size():
		if s.road[tile] == 1:
			var lambat: float = Roads.tile_minutes(s, tile, Roads.MOTOR) / Balance.MOTOR_MINUTES
			for i: int in [2, 1, 0]:
				if lambat >= MapOverlay.TINGKAT[i]:
					hasil[i] += 1
					break
	return hasil


## Lama perjalanan motor di tengah-tengah semua kelompok, dalam menit.
func _menit_tengah(s: GameState) -> float:
	Demand.refresh_all(s)
	var menit: Array[float] = []
	for g: GameState.Group in s.groups:
		menit.append(g.motor_cost - (Balance.PARKING_FEE + Balance.FUEL_PER_TILE * (g.motor_path.size() - 1))
				/ Balance.RUPIAH_PER_MINUTE)
	menit.sort()
	@warning_ignore("integer_division")
	return menit[menit.size() / 2]


func test_performa() -> void:
	var s := Game.create(1)
	for bulan: int in 120:
		CityMap.grow(s)
	Demand.build_groups(s)
	s.cash = 10_000_000_000_000
	for trayek: Array in (Players.campuran() + Players.hanya_bus().slice(7, 9)):
		var alasan := Lines.open(s, trayek[0], Players.petak(trayek[1]))
		check(alasan == "", alasan)
		ok(Lines.set_fleet(s, s.lines.back().id, Balance.MAX_FLEET))
	check(s.lines.size() == 15, "harus 15 trayek: %d" % s.lines.size())
	var mulai := Time.get_ticks_usec()
	for i: int in 400:
		Game.step(s)
	var rata := (Time.get_ticks_usec() - mulai) / 400_000.0
	print("Game.step tahun ke-10 dengan 15 trayek: %.2f ms" % rata)
	check(rata < 8.0, "terlalu lambat: %.2f ms" % rata)


func _diam(game_seed: int) -> void:
	var h: Players.Hasil = _main("diam saja", game_seed, [], Players.BERHENTI)
	var s: GameState = h.state
	check(s.result == GameState.Result.MACET_TOTAL, "kota tanpa angkutan umum harus macet total")
	check(s.day >= 3 * TAHUN and s.day <= 9 * TAHUN, "macet total di hari %d" % s.day)
	check(h.laju_tahunan.size() >= 3 and h.laju_tahunan[2] < h.laju_tahunan[0],
			"jalan harus makin lambat: %s" % h.laju_tahunan)


func _campuran(game_seed: int) -> void:
	var h: Players.Hasil = _main("campuran", game_seed, Players.campuran(), Players.KERETA)
	var s: GameState = h.state
	check(s.result == GameState.Result.MENANG, "campuran harus menang")
	check(s.day >= 4 * TAHUN and s.day <= 9 * TAHUN, "menang di hari %d" % s.day)
	check(h.kas_terendah >= 0 and h.kas_terendah < Balance.START_CASH / 2.0 and s.cash > h.kas_terendah,
			"kas harus sempat turun lalu pulih: %d, akhir %d" % [h.kas_terendah, s.cash])
	for mode: int in [GameState.Mode.ANGKOT, GameState.Mode.BUS, GameState.Mode.KERETA]:
		check(s.lines.any(func(l: GameState.Line) -> bool: return l.mode == mode and l.fleet > 0),
				"moda %d harus dipakai" % mode)
	check(s.bus_lane.has(1), "jalur khusus harus dipakai")


## Dimainkan sampai tahun kemenangan pemain campuran yang menyesuaikan tarif.
func _tarif_tetap(nama: String, tarif: int) -> void:
	var h: Players.Hasil = _main(nama, 1, Players.campuran(), Players.KERETA, tarif, HARI_MENANG)
	check(h.state.result != GameState.Result.MENANG, "%s tidak boleh menang secepat itu" % nama)


## Pemain satu moda terus membangun, jadi yang menahannya adalah modanya, bukan daftar trayeknya.
func _satu_moda(nama: String, game_seed: int, rencana: Array, moda: int) -> void:
	var h: Players.Hasil = _main(nama, game_seed, rencana, moda)
	check(h.state.result != GameState.Result.MENANG, "%s tidak boleh menang" % nama)
	check(h.state.lines.size() > 0, "pemain harus sempat membangun")


## Bus paling dekat dengan kemenangan, jadi harus kalah dengan jarak yang jelas.
func _hanya_bus(game_seed: int) -> void:
	var h: Players.Hasil = _main("hanya bus", game_seed, [], Players.BUS, Players.TARIF_MENYESUAIKAN,
			Balance.MAX_DAYS, Players.gaya_bus())
	check(h.state.result != GameState.Result.MENANG, "hanya bus tidak boleh menang")
	check(h.porsi_tertinggi <= 0.55, "porsi hanya bus terlalu dekat: %.3f" % h.porsi_tertinggi)


## Keadaan akhir juga harus bisa disimpan dan dimuat.
func _main(nama: String, game_seed: int, rencana: Array, lanjutan: int,
		tarif: int = Players.TARIF_MENYESUAIKAN, sampai_hari: int = Balance.MAX_DAYS,
		gaya: Players.Gaya = Players.Gaya.new()) -> Players.Hasil:
	var h: Players.Hasil = Players.main(game_seed, rencana, lanjutan, tarif, sampai_hari, gaya)
	print(h.ringkasan(nama, game_seed))
	var teks: String = SaveStore.to_text(h.state)
	var muat: GameState = SaveStore.from_text(teks)
	check(muat != null and SaveStore.to_text(muat) == teks, "keadaan akhir harus bisa disimpan")
	return h
