extends "res://tests/test_case.gd"

const L := Balance.MAP_SIZE


## Laju jalan berubah tiap langkah simulasi. Kendaraan hanya boleh berpindah karena waktu berjalan.
func test_laju_berubah_tidak_melompat() -> void:
	var s: GameState = _kota()
	var peta: MapView = await _peta(s)
	peta.set_speed(1)
	for i: int in 200:
		peta.vehicles._process(0.1)
	var lama: Vector2 = peta.vehicles.place(s.lines[0], 0).origin
	s.avg_speed = 0.2
	peta.refresh()
	var kini: Vector2 = peta.vehicles.place(s.lines[0], 0).origin
	check(kini.is_equal_approx(lama), "melompat dari %s ke %s" % [lama, kini])
	peta.free()


func test_bergerak_saat_macet() -> void:
	var s: GameState = _kota()
	s.avg_speed = Balance.JAM_SPEED
	var peta: MapView = await _peta(s)
	peta.set_speed(1)
	var lama: Vector2 = peta.vehicles.place(s.lines[0], 0).origin
	for i: int in 20:
		peta.vehicles._process(0.05)
	var jauh: float = lama.distance_to(peta.vehicles.place(s.lines[0], 0).origin) * peta.zoom
	check(jauh >= 8.0, "bus hanya bergerak %.1f piksel per detik" % jauh)
	peta.set_speed(0)
	lama = peta.vehicles.place(s.lines[0], 0).origin
	peta.vehicles._process(1.0)
	check(peta.vehicles.place(s.lines[0], 0).origin == lama, "harus berhenti saat dijeda")
	peta.free()


func test_terlihat_di_semua_lapisan() -> void:
	var peta: MapView = await _peta(_kota())
	for layer: int in MapOverlay.Layer.values():
		peta.set_layer(layer)
		check(peta.vehicles.is_visible_in_tree(), "kendaraan hilang di lapisan %d" % layer)
	peta.free()


func test_ukuran_terbaca_saat_peta_kecil() -> void:
	var s: GameState = _kota()
	var peta: MapView = await _peta(s)
	var panjang: float = peta.vehicles.body(GameState.Mode.BUS).x * peta.zoom
	check(panjang >= 28.0, "bus hanya %.1f piksel" % panjang)
	peta.free()


## Muka kendaraan harus searah geraknya, juga saat perjalanan pulang.
func test_menghadap_arah_gerak() -> void:
	var s: GameState = _kota()
	var peta: MapView = await _peta(s)
	peta.set_speed(1)
	var balik: bool = false
	for i: int in 400:
		var lama: Transform2D = peta.vehicles.place(s.lines[0], 0)
		peta.vehicles._process(0.1)
		var kini: Transform2D = peta.vehicles.place(s.lines[0], 0)
		var gerak: Vector2 = kini.origin - lama.origin
		# Lewati saat berbelok atau berputar arah.
		if not kini.x.is_equal_approx(lama.x) or gerak.length() < 0.1:
			continue
		balik = balik or gerak.x < 0.0
		check(gerak.normalized().dot(kini.x) > 0.9, "mundur: gerak %s, muka %s" % [gerak, kini.x])
	check(balik, "kendaraan harus sempat pulang")
	peta.free()


func _kota() -> GameState:
	var s: GameState = Game.create(5)
	s.cash = 100_000_000_000
	ok(Lines.open(s, GameState.Mode.BUS, PackedInt32Array([9 * L + 9, 9 * L + 14])))
	return s


func _peta(s: GameState) -> MapView:
	var peta := MapView.new()
	peta.size = Vector2(1280, 720)
	tree.root.add_child(peta)
	await tree.process_frame
	peta.show_state(s)
	return peta
