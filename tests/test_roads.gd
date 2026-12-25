extends "res://tests/test_case.gd"


func _kota() -> GameState:
	var s := GameState.new()
	CityMap.create(s)
	return s


## Kota dengan jalan hanya pada petak yang disebut.
func _jalan(tiles: Array[int]) -> GameState:
	var s := _kota()
	s.road.fill(0)
	for t: int in tiles:
		s.road[t] = 1
	return s


func _banjir(tiles: PackedInt32Array) -> GameState.Event:
	var e := GameState.Event.new()
	e.kind = GameState.EventKind.BANJIR
	e.start_day = 0
	e.end_day = 3
	e.tiles = tiles
	return e


func test_bobot_motor_minimal_satu() -> void:
	check(Balance.MOTOR_MINUTES >= 1.0, "AStar2D butuh bobot >= 1 supaya rutenya optimal")


func test_menit_jalan_kosong() -> void:
	var s := _kota()
	check(Roads.tile_minutes(s, 0, Roads.MOTOR) == 1.0, "dasar motor harus 1,0")
	for mode: int in [GameState.Mode.ANGKOT, GameState.Mode.BUS, GameState.Mode.KERETA]:
		check(Roads.tile_minutes(s, 0, mode) == Balance.MODE_MINUTES[mode], "dasar moda %d salah" % mode)


func test_jalan_penuh_lebih_lambat() -> void:
	var s := _kota()
	for mode: int in [Roads.MOTOR, GameState.Mode.ANGKOT, GameState.Mode.BUS]:
		s.road_load[0] = 0.0
		var kosong := Roads.tile_minutes(s, 0, mode)
		s.road_load[0] = 2.0 * Balance.ROAD_CAPACITY
		var penuh := Roads.tile_minutes(s, 0, mode)
		check(is_equal_approx(penuh, kosong * (1.0 + 0.15 * pow(2.0, Balance.CONGESTION_POWER))), "moda %d: rumus macet salah, %f" % [mode, penuh])
		s.road_load[0] = 100.0 * Balance.ROAD_CAPACITY
		check(is_equal_approx(Roads.tile_minutes(s, 0, mode), kosong * 20.0), "moda %d: maksimal 20x dasar" % mode)


func test_jalur_khusus() -> void:
	var s := _kota()
	# Cukup rendah supaya batas MAX_SLOWDOWN tidak tercapai.
	s.road_load[0] = 1.2 * Balance.ROAD_CAPACITY
	var motor := Roads.tile_minutes(s, 0, Roads.MOTOR)
	var angkot := Roads.tile_minutes(s, 0, GameState.Mode.ANGKOT)
	s.bus_lane[0] = 1
	check(Roads.tile_minutes(s, 0, GameState.Mode.BUS) == Balance.MODE_MINUTES[GameState.Mode.BUS],
			"bus di jalur khusus harus secepat jalan kosong")
	check(Roads.tile_minutes(s, 0, Roads.MOTOR) > motor, "motor harus lebih lambat di samping jalur khusus")
	check(Roads.tile_minutes(s, 0, GameState.Mode.ANGKOT) > angkot, "angkot harus lebih lambat di samping jalur khusus")
	check(is_equal_approx(Roads.tile_minutes(s, 0, Roads.MOTOR), 1.0 + 0.15 * pow(1.2 / Balance.BUS_LANE_CAPACITY, Balance.CONGESTION_POWER)),
			"kapasitas motor harus dikali BUS_LANE_CAPACITY")


func test_kereta_bebas_macet() -> void:
	var s := _kota()
	var kosong := Roads.tile_minutes(s, 0, GameState.Mode.KERETA)
	s.road_load[0] = 3.0 * Balance.ROAD_CAPACITY
	s.bus_lane[0] = 1
	s.events.append(_banjir(PackedInt32Array([0])))
	check(Roads.tile_minutes(s, 0, GameState.Mode.KERETA) == kosong, "kereta tidak boleh terpengaruh")


func test_rute_hanya_lewat_jalan() -> void:
	var s := _jalan([0, 1, 2, 34])
	var net := Roads.build(s)
	check(Roads.path(net, 0, 34) == PackedInt32Array([0, 1, 2, 34]), "rute salah")
	check(Roads.path(net, 1, 1) == PackedInt32Array([1]), "rute ke petak sendiri")
	for ujung: int in [-1, 3, 1024]:
		check(Roads.path(net, 0, ujung).is_empty(), "tujuan %d harus kosong" % ujung)
		check(Roads.path(net, ujung, 0).is_empty(), "asal %d harus kosong" % ujung)


func test_tepi_peta_tidak_menyambung() -> void:
	var net := Roads.build(_jalan([31, 32]))
	check(Roads.path(net, 31, 32).is_empty(), "akhir baris tidak boleh menyambung ke baris berikutnya")


func test_banjir_memutar_rute() -> void:
	# Jalan lurus 0-1-2 dengan jalan memutar lewat baris kedua.
	var s := _jalan([0, 1, 2, 32, 33, 34])
	check(Roads.path(Roads.build(s), 0, 2) == PackedInt32Array([0, 1, 2]), "harus lurus saat kering")
	s.events.append(_banjir(PackedInt32Array([1])))
	check(Roads.path(Roads.build(s), 0, 2) == PackedInt32Array([0, 32, 33, 34, 2]), "harus memutar")
	check(Roads.path(Roads.build(s), 0, 1).is_empty(), "tujuan kebanjiran harus kosong")
	check(Roads.path(Roads.build(s), 1, 0).is_empty(), "asal kebanjiran harus kosong")
	s.events.append(_banjir(PackedInt32Array([33])))
	check(Roads.path(Roads.build(s), 0, 2).is_empty(), "tanpa jalan lain harus kosong")


func test_rute_menghindari_macet() -> void:
	var s := _jalan([0, 1, 2, 32, 33, 34])
	s.road_load[1] = 3.0 * Balance.ROAD_CAPACITY
	check(Roads.path(Roads.build(s), 0, 2) == PackedInt32Array([0, 32, 33, 34, 2]), "harus menghindari petak macet")


func test_banjir_aktif() -> void:
	var s := _kota()
	var e := _banjir(PackedInt32Array([5]))
	e.start_day = 2
	e.end_day = 5
	s.events.append(e)
	for pasangan: Array in [[1, false], [2, true], [4, true], [5, false]]:
		s.day = pasangan[0]
		check(Roads.is_closed(s, 5) == pasangan[1], "hari %d salah" % s.day)
	s.day = 3
	check(not Roads.is_closed(s, 6), "petak lain tidak tertutup")
	e.kind = GameState.EventKind.DEMO
	check(not Roads.is_closed(s, 5), "hanya banjir yang menutup jalan")


func test_kecepatan_rata_rata() -> void:
	var s := _jalan([0, 1, 2])
	check(Roads.average_speed(s) == 1.0, "tanpa beban harus 1")
	s.road_load[0] = 2.0 * Balance.ROAD_CAPACITY
	s.road_load[1] = Balance.ROAD_CAPACITY
	var harapan := (2.0 / (1.0 + 0.15 * pow(2.0, Balance.CONGESTION_POWER)) + 1.0 / 1.15) / 3.0
	check(is_equal_approx(Roads.average_speed(s), harapan),
			"harap %f, dapat %f" % [harapan, Roads.average_speed(s)])
