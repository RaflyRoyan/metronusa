extends "res://tests/test_case.gd"

const L := Balance.MAP_SIZE
const SIMPANAN := "user://test_main.json"
const SETELAN := "user://test_main.cfg"


func test_layar_horizontal() -> void:
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "layar harus horizontal")


func test_layar_utama_bisa_dibuka() -> void:
	var main: Main = await _buka()
	check(main.is_inside_tree(), "layar utama harus terbuka")
	await _tutup(main)


func test_tinggalkan_aplikasi() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main.set_speed(4)
	Game.end_day(main.state)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.speed == 0, "kecepatan harus 0")
	var simpan: GameState = SaveStore.load_game(SIMPANAN)
	check(simpan != null and simpan.day == main.state.day, "permainan harus tersimpan")
	var hari: int = main.state.day
	main._process(3600.0)
	check(main.state.day == hari, "waktu tidak boleh melompat")
	await _tutup(main)


func test_simpanan_rusak() -> void:
	_tulis("bukan json")
	var main: Main = await _buka(false)
	check(_teks_tombol(main) == ["Permainan baru"], "tombol: %s" % [_teks_tombol(main)])
	await _tutup(main)


func test_lanjutkan() -> void:
	var s: GameState = Game.create(3)
	s.day = 12
	SaveStore.save(s, SIMPANAN)
	var main: Main = await _buka(false)
	check(_teks_tombol(main).has("Lanjutkan"), "harus menawarkan Lanjutkan")
	_tekan(main, "Lanjutkan")
	check(main.state.day == 12 and main.speed == 0, "lanjut dalam keadaan jeda")
	await _tutup(main)


func test_simpanan_selesai_tidak_dilanjutkan() -> void:
	var s: GameState = Game.create(3)
	s.result = GameState.Result.MENANG
	SaveStore.save(s, SIMPANAN)
	var main: Main = await _buka(false)
	check(_teks_tombol(main) == ["Permainan baru"], "permainan selesai tidak bisa dilanjutkan")
	await _tutup(main)


func test_ukuran_tombol() -> void:
	for ukuran: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		tree.root.size = ukuran
		var main: Main = await _buka()
		await _periksa(main, ukuran, "awal")
		main.start_new(5)
		await _periksa(main, ukuran, "petunjuk")
		main.commands.pick_tool(GameState.Mode.BUS)
		main.commands.tap_tile(9 * L + 9)
		main.commands.tap_tile(9 * L + 14)
		await _periksa(main, ukuran, "menggambar")
		main.commands.confirm()
		await _periksa(main, ukuran, "panel trayek")
		main.commands.toggle_layers()
		await _periksa(main, ukuran, "lapisan")
		main.commands.select_zone(0)
		await _periksa(main, ukuran, "zona")
		main.commands.select_line(main.state.lines[0].id)
		main.commands.ask_remove()
		await _periksa(main, ukuran, "hapus")
		main.go_back()
		main.open_menu()
		await _periksa(main, ukuran, "menu")
		main.go_back()
		main.state.result = GameState.Result.KAS_HABIS
		main.refresh()
		await _periksa(main, ukuran, "akhir")
		await _tutup(main)


func test_tombol_kembali() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.BUS)
	check(main.commands.selected_line() != null, "trayek baru harus terpilih")
	main.commands.pick_tool(GameState.Mode.BUS)
	main.commands.select_line(main.state.lines[0].id)
	main.commands.pick_tool(GameState.Mode.BUS)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.commands.tool.mode == LineTool.NONE, "kembali pertama membatalkan alat")
	main.commands.select_line(main.state.lines[0].id)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.commands.selected_line() == null, "lalu menutup panel")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.dialogs.visible, "lalu membuka menu jeda")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not main.dialogs.visible, "lalu kembali bermain")
	await _tutup(main)


func test_hapus_trayek_terpilih() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.ANGKOT)
	main.commands.ask_remove()
	check(main.state.lines.size() == 1 and _semua_teks(main.dialogs).contains("demo"),
			"hapus angkot harus dikonfirmasi dan menyebut demo")
	_tekan(main, "Hapus trayek", main.dialogs)
	check(main.state.lines.is_empty(), "trayek harus terhapus")
	check(main.commands.selected_line() == null, "panel tidak boleh merujuk trayek lama")
	main.set_speed(4)
	main._process(1.0)
	await _tutup(main)


func test_peringatan_demo() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.ANGKOT)
	_buka_trayek(main, GameState.Mode.BUS)
	check(main.state.lines.size() == 1 and main.dialogs.visible, "harus diperingatkan dulu")
	check(_semua_teks(main.dialogs).contains("%d hari" % Balance.DEMO_DAYS), "sebut lama demo")
	_tekan(main, "Tetap buka", main.dialogs)
	check(main.state.lines.size() == 2, "trayek terbuka setelah setuju")
	await _tutup(main)


func test_simpan_digabung() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.BUS)
	main._process(1.1)
	var id: int = main.state.lines[0].id
	main.commands.change_fleet(1)
	main._process(0.01)
	main.commands.change_fleet(1)
	main.commands.change_fleet(1)
	main._process(0.1)
	check(Lines.find(SaveStore.load_game(SIMPANAN), id).fleet < 4, "simpanan harus digabung")
	main._process(1.1)
	check(Lines.find(SaveStore.load_game(SIMPANAN), id).fleet == 4, "perintah terakhir tersimpan")
	await _tutup(main)


func test_petunjuk_sampai_putar() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	check(main.hint.visible and main.speed == 0, "permainan pertama dimulai jeda dengan petunjuk")
	_buka_trayek(main, GameState.Mode.ANGKOT)
	check(main.hint.visible, "masih menunggu tombol putar")
	main.set_speed(1)
	check(not main.hint.visible, "petunjuk selesai setelah diputar")
	main.start_new(6)
	check(not main.hint.visible, "petunjuk hanya di permainan pertama")
	await _tutup(main)


func test_beban_halte() -> void:
	var s: GameState = Game.create(1)
	check(StopLoad.count(s).is_empty(), "tanpa trayek tidak ada halte")
	Lines.open(s, GameState.Mode.BUS, PackedInt32Array([9 * L + 4, 9 * L + 9, 9 * L + 14]))
	Lines.set_fleet(s, s.lines[0].id, 10)
	for i: int in 40:
		Game.step(s)
	var total: float = 0.0
	for beban: StopLoad.Beban in StopLoad.count(s).values():
		total += beban.orang
	var naik: float = 0.0
	for g: GameState.Group in s.groups:
		if not g.lines.is_empty():
			naik += g.trips * g.share * g.carried
	check(naik > 0.0 and absf(total - 2.0 * naik) < 0.01 * naik, "tiap perjalanan naik dan turun sekali")


func test_area_aman() -> void:
	var tepi: Vector4 = SafeArea.margins(Rect2i(90, 0, 2220, 1040), Vector2i(2400, 1080), Vector2(1600, 720))
	check(tepi.is_equal_approx(Vector4(60, 0, 60, 26.6666)), "tepi: %s" % tepi)


func _buka(bersih: bool = true) -> Main:
	if bersih:
		_hapus()
	DirAccess.remove_absolute(SETELAN)
	var main: Main = load("res://ui/main.tscn").instantiate()
	main.save_path = SIMPANAN
	main.settings_path = SETELAN
	tree.root.add_child(main)
	await tree.process_frame
	return main


func _tutup(main: Main) -> void:
	main.queue_free()
	await tree.process_frame
	_hapus()
	DirAccess.remove_absolute(SETELAN)
	tree.root.size = Vector2i(1280, 720)


func _hapus() -> void:
	for path: String in [SIMPANAN, SIMPANAN + ".bak"]:
		DirAccess.remove_absolute(path)


func _tulis(teks: String) -> void:
	_hapus()
	var berkas := FileAccess.open(SIMPANAN, FileAccess.WRITE)
	berkas.store_string(teks)
	berkas.close()


func _buka_trayek(main: Main, mode: int) -> void:
	main.commands.pick_tool(mode)
	main.commands.tap_tile(9 * L + 9)
	main.commands.tap_tile(9 * L + 14)
	main.commands.confirm()


func _tombol(node: Node) -> Array[BaseButton]:
	var hasil: Array[BaseButton] = []
	for anak: Node in node.find_children("*", "BaseButton", true, false):
		if (anak as BaseButton).is_visible_in_tree():
			hasil.append(anak)
	return hasil


func _teks_tombol(node: Node) -> Array:
	return _tombol(node).map(func(b: BaseButton) -> String: return (b as Button).text)


func _tekan(main: Main, teks: String, di: Node = null) -> void:
	for b: BaseButton in _tombol(main if di == null else di):
		if (b as Button).text == teks:
			b.pressed.emit()
			return
	check(false, "tombol %s tidak ada" % teks)


func _semua_teks(node: Node) -> String:
	var teks: String = ""
	for anak: Node in node.find_children("*", "Label", true, false):
		teks += (anak as Label).text + "\n"
	return teks


func _periksa(main: Main, ukuran: Vector2i, keadaan: String) -> void:
	for i: int in 3:
		await tree.process_frame
	var layar := Rect2(Vector2.ZERO, ukuran)
	var semua: Array[BaseButton] = _tombol(main)
	check(not semua.is_empty(), "%s: tidak ada tombol" % keadaan)
	for b: BaseButton in semua:
		var kotak: Rect2 = b.get_global_rect()
		var nama: String = "%s %s: %s %s" % [ukuran, keadaan, (b as Button).text, kotak]
		check(kotak.size.x >= 95.99 and kotak.size.y >= 95.99, nama + " terlalu kecil")
		check(layar.grow(0.5).encloses(kotak), nama + " keluar layar")


func test_sentuhan_peta() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	await tree.process_frame
	main.commands.pick_tool(GameState.Mode.BUS)
	var titik: Vector2 = main.map_view.screen_of(9 * L + 9)
	_sentuh(0, titik, true)
	_sentuh(0, titik + Vector2(5, 5), false)
	check(main.commands.tool.stops == PackedInt32Array([9 * L + 9]), "ketukan harus menaruh satu halte")
	# Geser satu jari memindahkan peta tanpa menaruh halte.
	_sentuh(0, titik, true)
	_seret(0, titik + Vector2(60, 0))
	_sentuh(0, titik + Vector2(60, 0), false)
	check(main.map_view.screen_of(9 * L + 9).distance_to(titik + Vector2(60, 0)) < 1.0, "peta harus ikut jari")
	check(main.commands.tool.stops.size() == 1, "geser bukan ketukan")
	# Dua jari yang menjauh memperbesar peta dan juga bukan ketukan.
	var zoom: float = main.map_view.zoom
	_sentuh(0, Vector2(500, 300), true)
	_sentuh(1, Vector2(600, 300), true)
	_seret(1, Vector2(650, 300))
	_sentuh(1, Vector2(650, 300), false)
	_sentuh(0, Vector2(500, 300), false)
	check(is_equal_approx(main.map_view.zoom, zoom * 1.5), "zoom harus mengikuti jarak jari")
	check(main.commands.tool.stops.size() == 1, "zoom bukan ketukan")
	await _tutup(main)


func test_kejadian_dan_hitungan_mundur() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	Events.start(main.state, GameState.EventKind.BANJIR)
	main.state.negative_days = 4
	main.refresh()
	var teks: String = _semua_teks(main.status_strip)
	check(teks.contains("Banjir"), "kejadian aktif harus terlihat: " + teks)
	check(teks.contains("%d hari" % (Balance.BANKRUPT_DAYS - 4)), "hitungan mundur harus terlihat: " + teks)
	check(main.toast.visible, "kejadian baru harus diberitahukan")
	await _tutup(main)


func test_simpanan_gagal_tidak_diam() -> void:
	var main: Main = await _buka()
	main._simpan.path = "user://tidak_ada/x.json"
	main.start_new(5)
	check(main.toast.visible, "gagal menyimpan harus diberitahukan")
	await _tutup(main)


func _sentuh(jari: int, titik: Vector2, tekan: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = jari
	event.position = titik
	event.pressed = tekan
	tree.root.push_input(event)


func _seret(jari: int, titik: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = jari
	event.position = titik
	tree.root.push_input(event)
