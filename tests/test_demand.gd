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


func _buka(s: GameState, mode: int, halte: Array, armada: int = 1) -> GameState.Line:
	var alasan := Lines.open(s, mode, PackedInt32Array(halte))
	check(alasan == "", "trayek %s harus terbuka: %s" % [halte, alasan])
	var line: GameState.Line = s.lines.back()
	ok(Lines.set_fleet(s, line.id, armada))
	return line


func _langkah(s: GameState, n: int) -> void:
	for i: int in n:
		Game.step(s)


## Porsi angkutan umum rata-rata, tertimbang jumlah perjalanan.
func _porsi(s: GameState) -> float:
	var total := 0.0
	var naik := 0.0
	for g: GameState.Group in s.groups:
		total += g.trips
		naik += g.trips * g.share
	return naik / total


func _beban(s: GameState) -> float:
	var total := 0.0
	for b: float in s.road_load:
		total += b
	return total


## Dua trayek yang melintasi kota.
func _jaringan(s: GameState, mode: int, armada: int) -> void:
	_buka(s, mode, [_petak(4, 9), _petak(14, 9), _petak(14, 14), _petak(24, 14)], armada)
	_buka(s, mode, [_petak(9, 3), _petak(9, 14), _petak(9, 24)], armada)


func test_kelompok() -> void:
	var s := _baru()
	check(not s.groups.is_empty() and s.groups.size() <= 120, "jumlah kelompok: %d" % s.groups.size())
	var total := 0.0
	var rumah := 0.0
	for z: GameState.Zone in s.zones:
		if z.kind == GameState.ZoneKind.RUMAH:
			rumah += z.size
	for g: GameState.Group in s.groups:
		total += g.trips
		check(s.zones[g.from].kind == GameState.ZoneKind.RUMAH, "asal harus rumah")
		check(s.zones[g.to].kind != GameState.ZoneKind.RUMAH, "tujuan tidak boleh rumah")
		check(g.motor_cost > 0.0 and not g.motor_path.is_empty(), "rute motor harus sudah dihitung")
		check(g.transit_cost == -1.0 and g.share == 0.0, "belum ada angkutan umum")
	check(is_equal_approx(total, rumah * Balance.TRIPS_PER_SIZE), "perjalanan dari ukuran rumah")


func test_tujuan_dekat_lebih_ramai() -> void:
	var s := _baru()
	var dekat: GameState.Group = null
	var jauh: GameState.Group = null
	for g: GameState.Group in s.groups:
		if g.from != 0 or s.zones[g.to].kind != GameState.ZoneKind.KANTOR:
			continue
		if dekat == null or g.motor_path.size() < dekat.motor_path.size():
			dekat = g
		if jauh == null or g.motor_path.size() > jauh.motor_path.size():
			jauh = g
	check(dekat != null and jauh != null and dekat.trips > jauh.trips, "yang dekat harus lebih ramai")


func test_bangun_ulang_mempertahankan_pilihan() -> void:
	var s := _baru()
	_jaringan(s, ANGKOT, 10)
	_langkah(s, 8)
	var sebelum := s.groups.map(func(g: GameState.Group) -> Array:
		return [g.from, g.to, g.share, g.motor_cost, g.transit_cost, g.lines, g.motor_path])
	var lama: float = s.groups[0].trips
	for z: GameState.Zone in s.zones:
		z.size *= 2.0
	Demand.build_groups(s)
	var sesudah := s.groups.map(func(g: GameState.Group) -> Array:
		return [g.from, g.to, g.share, g.motor_cost, g.transit_cost, g.lines, g.motor_path])
	check(sebelum == sesudah, "pilihan dan rute harus tetap")
	check(is_equal_approx(s.groups[0].trips, 2.0 * lama), "perjalanan harus diperbarui")


func test_layanan_bagus_menarik() -> void:
	var porsi: Array[float] = []
	for armada: int in [1, 10]:
		var s := _baru()
		_jaringan(s, ANGKOT, armada)
		_langkah(s, 40)
		porsi.append(_porsi(s))
	check(porsi[1] > porsi[0] and porsi[0] > 0.0, "porsi armada 1 dan 10: %s" % [porsi])


func test_tarif_mahal_mengusir() -> void:
	var porsi: Array[float] = []
	for tarif: int in [4000, Balance.MAX_FARE]:
		var s := _baru()
		_jaringan(s, ANGKOT, 10)
		for line: GameState.Line in s.lines:
			ok(Lines.set_fare(s, line.id, tarif))
		_langkah(s, 40)
		porsi.append(_porsi(s))
	check(porsi[1] < porsi[0], "tarif mahal harus menurunkan porsi: %s" % [porsi])


func test_muatan_terbatas() -> void:
	var s := _baru()
	var line := _buka(s, ANGKOT, [_petak(4, 14), _petak(14, 14)])
	Demand.assign(s)
	for g: GameState.Group in s.groups:
		g.share = 1.0
	Demand.assign(s)
	var calon := s.groups.filter(func(g: GameState.Group) -> bool: return g.lines.has(line.id))
	check(not calon.is_empty(), "harus ada kelompok yang memakai trayek")
	if calon.is_empty():
		return
	var g: GameState.Group = calon[0]
	s.groups.assign([g])
	g.trips = 100000.0
	g.share = 1.0
	line.riders_today = 0
	line.income_today = 0
	var kapasitas := 2.0 * Balance.PERIOD_MINUTES / Transit.headway(s, line) \
			* Balance.VEHICLE_CAPACITY[ANGKOT]
	Demand.assign(s)
	check(line.riders_today == floori(kapasitas), "penumpang %d, kapasitas %f" % [line.riders_today, kapasitas])
	check(line.income_today == line.riders_today * line.fare, "pendapatan salah")
	var motor := g.trips * Balance.PERIOD_SHARE[0] - kapasitas
	check(s.road_load[g.motor_path[0]] >= motor - 0.001, "sisanya harus naik motor")


func test_kapasitas_tidak_bergantung_urutan() -> void:
	var hasil: Array = []
	for balik: bool in [false, true]:
		var s := _baru()
		_jaringan(s, ANGKOT, 1)
		Demand.assign(s)
		for g: GameState.Group in s.groups:
			g.share = 1.0
		Demand.assign(s)
		if balik:
			s.groups.reverse()
		for line: GameState.Line in s.lines:
			line.riders_today = 0
		s.road_load.fill(0.0)
		# Hari lain supaya giliran hitung ulang tidak mengubah rute di antara kedua urutan.
		for g: GameState.Group in s.groups:
			g.trips *= 10.0
		var kapasitas: Array = s.lines.map(func(l: GameState.Line) -> int:
			return floori(2.0 * Balance.PERIOD_MINUTES / Transit.headway(s, l)
					* Balance.VEHICLE_CAPACITY[l.mode]))
		Demand.assign(s)
		hasil.append(s.lines.map(func(l: GameState.Line) -> int: return l.riders_today))
		# Trayek dengan rasio terkecil harus terisi penuh.
		check(range(s.lines.size()).any(func(i: int) -> bool:
			return absi(s.lines[i].riders_today - kapasitas[i]) <= 1),
				"kapasitas harus membatasi: %s dari %s" % [hasil.back(), kapasitas])
	check(hasil[0] == hasil[1], "urutan kelompok tidak boleh berpengaruh: %s" % [hasil])


func test_motor_menambah_beban() -> void:
	var kosong := _baru()
	var ramai := _baru()
	_jaringan(ramai, KERETA, 10)
	_langkah(kosong, 25)
	_langkah(ramai, 25)
	check(_beban(kosong) > _beban(ramai), "%f harus lebih besar dari %f" % [_beban(kosong), _beban(ramai)])


func test_beban_kendaraan() -> void:
	for mode: int in [ANGKOT, BUS, KERETA]:
		var s := _baru()
		var line := _buka(s, mode, [_petak(4, 14), _petak(14, 14)], 5)
		s.groups.clear()
		var lewat := 2.0 * Balance.PERIOD_MINUTES / Transit.headway(s, line)
		Demand.assign(s)
		var beban: float = lewat * Balance.VEHICLE_ROAD_USE[mode]
		check(is_equal_approx(s.road_load[_petak(8, 14)], beban), "beban moda %d" % mode)
	var t := _baru()
	_buka(t, BUS, [_petak(4, 14), _petak(14, 14)], 5)
	ok(Lines.set_bus_lane(t, PackedInt32Array([_petak(8, 14)]), true))
	t.groups.clear()
	Demand.assign(t)
	check(t.road_load[_petak(8, 14)] == 0.0 and t.road_load[_petak(7, 14)] > 0.0,
			"bus di jalur khusus tidak menambah beban")


func test_jam_sibuk() -> void:
	var s := _baru()
	var beban: Array[float] = []
	for periode: int in 4:
		Game.step(s)
		beban.append(_beban(s))
	for sibuk: int in [0, 2]:
		for sepi: int in [1, 3]:
			check(beban[sibuk] > beban[sepi], "beban per periode: %s" % [beban])


## Kota tanpa angkutan umum harus terasa macet di jam sibuk, tetapi belum kalah.
func test_tanpa_angkutan_macet_tapi_belum_kalah() -> void:
	var s := _baru()
	Game.step(s)
	check(s.avg_speed > 0.3 and s.avg_speed < 0.55, "kecepatan jam sibuk: %f" % s.avg_speed)
	_langkah(s, 119)
	check(s.result == GameState.Result.MAIN and s.jam_days == 0, "bulan pertama tidak boleh kalah")


## Warga yang transit gagal terangkut karena satu trayek saja, jadi trayek satunya tidak penuh.
func test_trayek_penuh() -> void:
	var s := _baru()
	for g: GameState.Group in s.groups:
		g.lines = PackedInt32Array()
	s.groups[0].lines = PackedInt32Array([1, 2])
	s.groups[0].carried = 0.5
	s.groups[1].lines = PackedInt32Array([2])
	s.groups[1].carried = 1.0
	check(Demand.full_lines(s).keys() == [1], "hanya trayek 1: %s" % Demand.full_lines(s))


func test_trayek_dihapus_atau_berhenti() -> void:
	for hapus: bool in [false, true]:
		var s := _baru()
		_jaringan(s, ANGKOT, 10)
		_langkah(s, 8)
		check(_porsi(s) > 0.0, "harus ada penumpang")
		for line: GameState.Line in s.lines.duplicate():
			if hapus:
				ok(Lines.remove(s, line.id))
			else:
				ok(Lines.set_fleet(s, line.id, 0))
		Game.step(s)
		for g: GameState.Group in s.groups:
			check(g.share == 0.0 and g.transit_cost == -1.0 and g.lines.is_empty(),
					"tidak boleh memakai trayek lama, hapus=%s" % hapus)


func test_tanpa_rute_motor() -> void:
	var s := _baru()
	var line := _buka(s, KERETA, [_petak(4, 14), _petak(14, 14)], 5)
	s.road.fill(0)
	s.groups.clear()
	Demand.build_groups(s)
	for i: int in 8:
		Demand.assign(s)
		s.period = (s.period + 1) % 4
	check(line.riders_today > 0, "kereta harus tetap mengangkut")
	check(s.transit_trips_today > 0.0 and s.transit_trips_today <= s.trips_today + 0.001,
			"porsi tidak boleh lebih dari semua perjalanan")
	check(_beban(s) == 0.0, "tanpa jalan tidak ada beban")
	ok(Lines.remove(s, line.id))
	s.trips_today = 0.0
	Demand.assign(s)
	check(s.trips_today == 0.0 and _beban(s) == 0.0, "tanpa rute, perjalanan batal")
	check(not is_nan(s.avg_speed), "avg_speed tidak boleh NAN")


func test_porsi_rata_rata() -> void:
	var s := _baru()
	check(Demand.share(s) == 0.0, "tanpa riwayat harus 0")
	s.share_history = PackedFloat64Array([0.2, 0.4])
	check(is_equal_approx(Demand.share(s), 0.3), "rata-rata salah")


func test_penjelasan() -> void:
	var s := _baru()
	var g: GameState.Group = s.groups[0]
	var teks := Demand.explain(s, g)
	check(teks.contains("tidak ada trayek") and teks.contains("motor") and teks.contains("menit"), teks)
	_jaringan(s, ANGKOT, Balance.MAX_FLEET)
	_langkah(s, 8)
	for k: GameState.Group in s.groups:
		if k.transit_cost < 0.0:
			continue
		for porsi: float in [0.2, 0.8]:
			k.share = porsi
			teks = Demand.explain(s, k)
			check(teks.contains("motor ") and teks.contains("angkutan umum "), teks)
			check(teks.count("menit") >= 2, "harus menyebut dua waktu: " + teks)
			var pilihan := "memilih motor" if porsi < 0.5 else "memilih angkutan umum"
			check(teks.contains("Mayoritas " + pilihan), teks)
		return
	check(false, "harus ada kelompok dengan rute angkutan umum")


## Menit di penjelasan tidak boleh berubah hanya karena tarif diubah sebelum rute dihitung ulang.
func test_penjelasan_setelah_tarif_berubah() -> void:
	var s := _baru()
	_jaringan(s, ANGKOT, Balance.MAX_FLEET)
	_langkah(s, 8)
	var calon := s.groups.filter(func(g: GameState.Group) -> bool: return g.transit_cost >= 0.0)
	check(not calon.is_empty(), "harus ada kelompok dengan rute angkutan umum")
	if calon.is_empty():
		return
	var g: GameState.Group = calon[0]
	var tarif := 0
	for id: int in g.lines:
		tarif += Lines.find(s, id).fare
	var menit := roundi(g.transit_cost - tarif / Balance.RUPIAH_PER_MINUTE
			- (g.lines.size() - 1) * Balance.TRANSFER_PENALTY)
	var harapan := "Dengan angkutan umum %d menit, tarif %s," % [menit, Rupiah.full(tarif)]
	check(Demand.explain(s, g).contains(harapan), Demand.explain(s, g))
	for line: GameState.Line in s.lines:
		ok(Lines.set_fare(s, line.id, Balance.MAX_FARE))
	check(Demand.explain(s, g).contains(harapan), Demand.explain(s, g))


func test_porsi_bergeser_bertahap() -> void:
	var s := _baru()
	_jaringan(s, ANGKOT, 10)
	Demand.assign(s)
	for g: GameState.Group in s.groups:
		g.share = 0.0
	Demand.assign(s)
	var diperiksa := 0
	for g: GameState.Group in s.groups:
		if g.transit_cost < 0.0 or g.motor_cost < 0.0:
			continue
		var target := 1.0 / (1.0 + exp((g.transit_cost - g.motor_cost) / Balance.CHOICE_SCALE))
		check(is_equal_approx(g.share, 0.2 * target), "porsi %f, target %f" % [g.share, target])
		diperiksa += 1
	check(diperiksa > 0, "harus ada kelompok dengan dua pilihan")


func test_hitung_ulang_bergiliran() -> void:
	var s := _baru()
	s.day = 1
	s.period = 2
	for g: GameState.Group in s.groups:
		g.motor_cost = 12345.0
	Demand.assign(s)
	for i: int in s.groups.size():
		var dihitung: bool = s.groups[i].motor_cost != 12345.0
		check(dihitung == (i % 4 == 3), "kelompok %d dihitung ulang: %s" % [i, dihitung])


func test_penjelasan_tanpa_jalan_motor() -> void:
	var s := _baru()
	var g: GameState.Group = s.groups[0]
	g.motor_cost = -1.0
	g.transit_cost = 30.0
	g.share = 0.2
	var teks := Demand.explain(s, g)
	check(not teks.contains("memilih motor"), teks)
	check(teks.contains("Satu-satunya pilihan: angkutan umum"), teks)


func test_penjelasan_kendaraan_penuh() -> void:
	var s := _baru()
	_jaringan(s, ANGKOT, 1)
	Demand.assign(s)
	for g: GameState.Group in s.groups:
		g.share = 1.0
		g.trips *= 10.0
	Demand.assign(s)
	var penuh := s.groups.filter(func(g: GameState.Group) -> bool:
		return g.transit_cost >= 0.0 and Demand.explain(s, g).contains("Kendaraan penuh"))
	check(not penuh.is_empty(), "harus ada yang diberi tahu kendaraan penuh")
	for line: GameState.Line in s.lines:
		ok(Lines.set_fleet(s, line.id, Balance.MAX_FLEET))
	for g: GameState.Group in s.groups:
		g.trips /= 1000.0
	Demand.assign(s)
	for g: GameState.Group in s.groups:
		check(not Demand.explain(s, g).contains("Kendaraan penuh"), Demand.explain(s, g))


func test_perkiraan_tidak_mengubah_state() -> void:
	var s := _baru()
	_langkah(s, 8)
	_jaringan(s, ANGKOT, 1)
	var isi := SaveStore.to_text(s)
	var kira := Demand.preview(s)
	check(SaveStore.to_text(s) == isi, "state tidak boleh berubah")
	check(kira.size() == s.groups.size(), "semua kelompok harus ada")
	Demand.refresh_all(s)
	for i: int in kira.size():
		var a: GameState.Group = kira[i]
		var b: GameState.Group = s.groups[i]
		check(a != b and a.from == b.from and a.to == b.to and a.trips == b.trips and a.share == b.share
				and a.transit_cost == b.transit_cost and a.motor_cost == b.motor_cost and a.fare == b.fare
				and a.lines == b.lines and a.motor_path == b.motor_path and a.carried == b.carried,
				"kelompok %d harus sama dengan hitung ulang" % i)
