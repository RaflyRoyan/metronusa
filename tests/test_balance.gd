extends "res://tests/test_case.gd"
## Keseimbangan permainan dengan pemain otomatis. Penguji memberi tiap test proses sendiri, jadi
## permainan 10 tahun dipecah per strategi dan seed.

const Players := preload("res://tests/players.gd")
const TAHUN := 12 * Balance.DAYS_PER_MONTH
## Tarif tetap terbaik untuk pemain yang hanya membangun kereta, dari percobaan 10.000-15.000.
const TARIF_KERETA := Balance.MAX_FARE


func test_diam_saja_1() -> void:
	_diam(1)


func test_diam_saja_2() -> void:
	_diam(2)


func test_diam_saja_3() -> void:
	_diam(3)


func test_hanya_angkot_1() -> void:
	_tidak_menang("hanya angkot", 1, Players.hanya_angkot())


func test_hanya_angkot_2() -> void:
	_tidak_menang("hanya angkot", 2, Players.hanya_angkot())


func test_hanya_angkot_3() -> void:
	_tidak_menang("hanya angkot", 3, Players.hanya_angkot())


func test_hanya_bus_1() -> void:
	_tidak_menang("hanya bus", 1, Players.hanya_bus())


func test_hanya_bus_2() -> void:
	_tidak_menang("hanya bus", 2, Players.hanya_bus())


func test_hanya_bus_3() -> void:
	_tidak_menang("hanya bus", 3, Players.hanya_bus())


func test_hanya_kereta_1() -> void:
	_tidak_menang("hanya kereta", 1, Players.hanya_kereta(), TARIF_KERETA)


func test_hanya_kereta_2() -> void:
	_tidak_menang("hanya kereta", 2, Players.hanya_kereta(), TARIF_KERETA)


func test_hanya_kereta_3() -> void:
	_tidak_menang("hanya kereta", 3, Players.hanya_kereta(), TARIF_KERETA)


func test_campuran_1() -> void:
	_campuran(1)


func test_campuran_2() -> void:
	_campuran(2)


func test_campuran_3() -> void:
	_campuran(3)


## Pemain campuran yang menyesuaikan tarif menang sebelum tahun ke-6. Tarif ekstrem tidak boleh
## mengalahkannya, jadi cukup dimainkan sampai saat itu.
func test_tarif_nol_tidak_unggul() -> void:
	_tidak_menang("campuran tarif 0", 1, Players.campuran(), 0, 6 * TAHUN)


func test_tarif_tertinggi_tidak_unggul() -> void:
	_tidak_menang("campuran tarif tertinggi", 1, Players.campuran(), Balance.MAX_FARE, 6 * TAHUN)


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


func test_performa() -> void:
	var s := Game.create(1)
	for bulan: int in 120:
		CityMap.grow(s)
	Demand.build_groups(s)
	s.cash = 10_000_000_000_000
	for trayek: Array in (Players.campuran() + Players.hanya_bus().slice(7, 9)):
		var alasan := Lines.open(s, trayek[0], Players.petak(trayek[1]))
		check(alasan == "", alasan)
		Lines.set_fleet(s, s.lines.back().id, Balance.MAX_FLEET)
	check(s.lines.size() == 15, "harus 15 trayek: %d" % s.lines.size())
	var mulai := Time.get_ticks_usec()
	for i: int in 400:
		Game.step(s)
	var rata := (Time.get_ticks_usec() - mulai) / 400_000.0
	print("Game.step tahun ke-10 dengan 15 trayek: %.2f ms" % rata)
	check(rata < 8.0, "terlalu lambat: %.2f ms" % rata)


func _diam(game_seed: int) -> void:
	var h: Players.Hasil = _main("diam saja", game_seed, [])
	var s: GameState = h.state
	check(s.result == GameState.Result.MACET_TOTAL, "kota tanpa angkutan umum harus macet total")
	check(s.day >= 3 * TAHUN and s.day <= 9 * TAHUN, "macet total di hari %d" % s.day)
	check(h.laju_tahunan.size() >= 5 and h.laju_tahunan[4] < h.laju_tahunan[0],
			"jalan harus makin lambat: %s" % h.laju_tahunan)


func _campuran(game_seed: int) -> void:
	var h: Players.Hasil = _main("campuran", game_seed, Players.campuran())
	var s: GameState = h.state
	check(s.result == GameState.Result.MENANG, "campuran harus menang")
	check(s.day >= 4 * TAHUN and s.day <= 9 * TAHUN, "menang di hari %d" % s.day)
	check(h.kas_terendah >= 0 and h.kas_terendah < Balance.START_CASH / 2.0 and s.cash > h.kas_terendah,
			"kas harus sempat turun lalu pulih: %d, akhir %d" % [h.kas_terendah, s.cash])
	for mode: int in [GameState.Mode.ANGKOT, GameState.Mode.BUS, GameState.Mode.KERETA]:
		check(s.lines.any(func(l: GameState.Line) -> bool: return l.mode == mode and l.fleet > 0),
				"moda %d harus dipakai" % mode)
	check(s.bus_lane.has(1), "jalur khusus harus dipakai")


func _tidak_menang(nama: String, game_seed: int, rencana: Array,
		tarif: int = Players.TARIF_MENYESUAIKAN, sampai_hari: int = Balance.MAX_DAYS) -> void:
	var h: Players.Hasil = _main(nama, game_seed, rencana, tarif, sampai_hari)
	check(h.state.result != GameState.Result.MENANG, "%s tidak boleh menang" % nama)
	check(not h.state.lines.is_empty(), "pemain harus sempat membangun")


## Keadaan akhir juga harus bisa disimpan dan dimuat.
func _main(nama: String, game_seed: int, rencana: Array,
		tarif: int = Players.TARIF_MENYESUAIKAN, sampai_hari: int = Balance.MAX_DAYS) -> Players.Hasil:
	var h: Players.Hasil = Players.main(game_seed, rencana, tarif, sampai_hari)
	print(h.ringkasan(nama, game_seed))
	var teks: String = SaveStore.to_text(h.state)
	var muat: GameState = SaveStore.from_text(teks)
	check(muat != null and SaveStore.to_text(muat) == teks, "keadaan akhir harus bisa disimpan")
	return h
