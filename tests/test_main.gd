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
	ok(Lines.open(s, GameState.Mode.BUS, PackedInt32Array([9 * L + 4, 9 * L + 9, 9 * L + 14])))
	ok(Lines.set_fleet(s, s.lines[0].id, 10))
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


func test_geser_satu_jari_setelah_zoom() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	await tree.process_frame
	main.commands.pick_tool(GameState.Mode.BUS)
	_sentuh(0, Vector2(500, 300), true)
	_sentuh(1, Vector2(600, 300), true)
	_seret(1, Vector2(700, 300))
	# Jari pertama diangkat, jari kedua terus menggeser.
	_sentuh(0, Vector2(500, 300), false)
	var zoom: float = main.map_view.zoom
	var titik: Vector2 = main.map_view.screen_of(14 * L + 14)
	_seret(1, Vector2(660, 330))
	check(main.map_view.screen_of(14 * L + 14).distance_to(titik + Vector2(-40, 30)) < 1.0,
			"peta harus mengikuti jari yang tersisa tanpa melompat")
	check(main.map_view.zoom == zoom, "satu jari tidak boleh mengubah zoom")
	_sentuh(1, Vector2(660, 330), false)
	check(main.commands.tool.stops.is_empty(), "akhir geseran bukan ketukan")
	await _tutup(main)


func test_selesai_saat_alat_terbuka() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main.commands.pick_tool(GameState.Mode.BUS)
	main.commands.tap_tile(9 * L + 9)
	main.commands.tap_tile(9 * L + 14)
	_hampir_bangkrut(main)
	main._process(1.0)
	check(main.state.result == GameState.Result.KAS_HABIS and main.speed == 0, "permainan harus berakhir")
	check(_semua_teks(main.dialogs).contains("Kas habis"), "layar akhir harus muncul di atas alat")
	_tekan(main, "Permainan baru", main.dialogs)
	check(main.state.result == GameState.Result.MAIN and not main.dialogs.visible, "kota baru harus dimulai")
	check(main.commands.tool.mode == LineTool.NONE and not main.draft_bar.visible, "alat lama tidak boleh terbawa")
	await _tutup(main)


## Waktu berhenti selama kartu terbuka, jadi permainan baru berakhir setelah kartu ditutup.
func test_selesai_setelah_dialog_ditutup() -> void:
	for dialog: String in ["menu", "hapus"]:
		var main: Main = await _buka()
		main.start_new(5)
		_buka_trayek(main, GameState.Mode.BUS)
		_hampir_bangkrut(main)
		if dialog == "menu":
			main.open_menu()
		else:
			main.commands.ask_remove()
		main._process(1.0)
		check(main.state.result == GameState.Result.MAIN and main.state.day == 0, "%s: waktu harus berhenti" % dialog)
		main.go_back()
		main._process(1.0)
		check(_semua_teks(main.dialogs).contains("Kas habis"), "%s: layar akhir harus muncul" % dialog)
		check(not _teks_tombol(main.dialogs).has("Hapus trayek"), "%s: tombol lama harus hilang" % dialog)
		await _tutup(main)


## Kas habis tercapai pada pergantian hari berikutnya.
func _hampir_bangkrut(main: Main) -> void:
	main.state.cash = -1_000_000_000_000
	main.state.negative_days = Balance.BANKRUPT_DAYS - 1
	main.set_speed(1)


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


func test_rute_baru_setelah_banjir_tergambar() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	var s: GameState = main.state
	ok(Lines.open(s, GameState.Mode.BUS, PackedInt32Array([18 * L + 9, 25 * L + 9])))
	var line: GameState.Line = s.lines[0]
	Events.start(s, GameState.EventKind.BANJIR)
	main.refresh()
	check(not Transit.is_running(s, line), "banjir harus memutus trayek ini")
	var lama: PackedInt32Array = line.path
	main.commands.select_line(line.id)
	main.commands.edit_stops()
	main.commands.confirm()
	check(line.stops == PackedInt32Array([18 * L + 9, 25 * L + 9]) and line.path != lama, "halte sama, rute memutar")
	check(Transit.is_running(s, line), "trayek harus jalan lagi")
	await tree.create_timer(0.4).timeout
	var petak: int = 21 * L + 4
	check(line.path.has(petak), "rute baru lewat jalan layang")
	check(main.map_view.lines_at(main.map_view.screen_of(petak)).has(line.id), "peta harus memakai rute baru")
	await _tutup(main)


func test_panel_tidak_melebar() -> void:
	for ukuran: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		tree.root.size = ukuran
		var main: Main = await _buka()
		main.start_new(5)
		_buka_trayek(main, GameState.Mode.ANGKOT)
		var line: GameState.Line = main.state.lines[0]
		line.id = 128
		line.fleet = Balance.MAX_FLEET
		line.fare = Balance.MAX_FARE
		line.riders = 9_999_999
		line.income = 0
		line.cost = 999_900_000_000
		main.state.day = 3
		for g: GameState.Group in main.state.groups:
			g.lines = PackedInt32Array([128])
			g.carried = 0.5
		main.commands.select_line(128)
		for mode: int in 3:
			line.mode = mode as GameState.Mode
			main.refresh()
			_periksa_panel(main, main.line_panel, "trayek moda %d" % mode)
			await tree.process_frame
			_periksa_panel(main, main.line_panel, "trayek moda %d" % mode)
		for z: GameState.Zone in main.state.zones:
			main.commands.select_zone(z.id)
			await tree.process_frame
			_periksa_panel(main, main.zone_panel, "zona %d" % z.id)
		await _tutup(main)


func test_harga_jual_dan_beli() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.BUS)
	var teks: String = _semua_teks(main.line_panel)
	check(teks.contains("Beli " + Rupiah.short(Balance.VEHICLE_PRICE[GameState.Mode.BUS])), "harga beli: " + teks)
	check(teks.contains("Jual " + Rupiah.short(Lines.refund(GameState.Mode.BUS, 1))), "harga jual: " + teks)
	await _tutup(main)


func test_gagal_simpan_tidak_membuang_permainan() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main._simpan.path = "user://tidak_ada/x.json"
	# Peringatan pertama sudah lewat, jadi penolakan keluar harus tetap beralasan.
	main._ditinggalkan()
	main.toast.visible = false
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	check(main.state != null and not main.start_screen.visible, "harus tetap di permainan")
	check(main.toast.is_visible_in_tree(), "alasannya harus terlihat")
	main._simpan.path = SIMPANAN
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	check(main.start_screen.visible, "setelah bisa disimpan boleh keluar")
	await _tutup(main)


func test_gagal_simpan_diperingatkan_sekali() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main._simpan.path = "user://tidak_ada/x.json"
	main._simpan.request()
	var jumlah: int = 0
	for i: int in 50:
		main._process(0.1)
		if main.toast.visible:
			jumlah += 1
			main.toast.visible = false
	check(jumlah == 1, "diperingatkan %d kali dalam 5 detik" % jumlah)
	main._simpan.path = SIMPANAN
	main._process(1.1)
	main._simpan.path = "user://tidak_ada/x.json"
	main._simpan.request()
	main._process(1.1)
	check(main.toast.visible, "gagal lagi setelah berhasil harus diperingatkan lagi")
	await _tutup(main)


func test_petunjuk_setelah_lanjutkan() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main.commands.pick_tool(GameState.Mode.ANGKOT)
	Game.end_day(main.state)
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	_tekan(main, "Lanjutkan")
	check(main.hint.visible, "belum punya trayek berarti petunjuk tetap ada")
	check(main.map_view._tanda._tunjuk.is_empty(), "cincin zona lama harus hilang")
	main.commands.pick_tool(GameState.Mode.ANGKOT)
	check(not main.map_view._tanda._tunjuk.is_empty(), "cincin muncul lagi di langkahnya")
	# Trayek sudah ada, jadi petunjuk tidak muncul dan cincinnya tidak boleh tertinggal.
	ok(Lines.open(main.state, GameState.Mode.BUS, PackedInt32Array([9 * L + 9, 9 * L + 14])))
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	_tekan(main, "Lanjutkan")
	check(not main.hint.visible and main.map_view._tanda._tunjuk.is_empty(), "tidak ada sisa petunjuk")
	await _tutup(main)


func test_semua_zona_terlihat_di_awal() -> void:
	for ukuran: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		tree.root.size = ukuran
		var main: Main = await _buka()
		main.start_new(5)
		await tree.process_frame
		var bebas: Rect2 = main.map_area()
		for z: GameState.Zone in main.state.zones:
			var jari: float = main.map_view._tanda.radius(z)
			var kotak := Rect2(main.map_view.screen_of(z.tile), Vector2.ZERO).grow(jari)
			check(bebas.encloses(kotak), "%s zona %d di %s, bebas %s" % [ukuran, z.id, kotak, bebas])
		await _tutup(main)


func test_peta_kembali_setelah_panel_ditutup() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	ok(Lines.open(main.state, GameState.Mode.BUS, PackedInt32Array([14 * L + 14, 11 * L + 29])))
	main.refresh()
	var id: int = main.state.lines[0].id
	var awal: Vector2 = main.map_view.screen_of(0)
	main.commands.select_line(id)
	await tree.create_timer(0.4).timeout
	check(main.map_view.screen_of(0).distance_to(awal) > 20.0, "peta bergeser agar trayek terlihat")
	main.commands.select_zone(3)
	await tree.create_timer(0.4).timeout
	main.commands.clear_selection()
	await tree.create_timer(0.4).timeout
	check(main.map_view.screen_of(0).distance_to(awal) < 1.0, "peta harus kembali")
	# Setelah pemain menggeser sendiri, peta tidak boleh direbut.
	main.commands.select_line(id)
	await tree.create_timer(0.4).timeout
	main.map_view.pan(Vector2(-30, 0))
	var pilihan: Vector2 = main.map_view.screen_of(0)
	main.commands.clear_selection()
	await tree.create_timer(0.4).timeout
	check(main.map_view.screen_of(0).distance_to(pilihan) < 1.0, "geseran pemain harus dihormati")
	await _tutup(main)


func test_ketukan_menembus_kepingan_kejadian() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	Events.start(main.state, GameState.EventKind.MUDIK)
	main.refresh()
	main.toast.visible = false
	main.hint.visible = false
	await tree.process_frame
	var ketukan: Array[Vector2] = []
	main.map_touch.tapped.connect(func(t: Vector2) -> void: ketukan.append(t))
	var titik: Vector2 = (main.status_strip.get_child(0) as Control).get_global_rect().get_center()
	_sentuh(0, titik, true)
	_sentuh(0, titik, false)
	check(ketukan.size() == 1, "ketukan di kepingan harus sampai ke peta")
	await _tutup(main)


func _periksa_panel(main: Main, panel: Control, nama: String) -> void:
	var kanan: float = main.chrome.global_position.x + main.chrome.size.x
	var kotak: Rect2 = panel.get_global_rect()
	check(kotak.end.x <= kanan - 11.5 and kotak.end.y <= main.size.y, "%s: panel %s" % [nama, kotak])
	check(panel.get_combined_minimum_size().x <= LinePanel.LEBAR, "%s: lebar minimum %s" % [
			nama, panel.get_combined_minimum_size().x])


func test_kode_trayek_tidak_menutupi_zona() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	# Rumah (12, 30) tepat di bawah halte awal ini.
	ok(Lines.open(main.state, GameState.Mode.BUS, PackedInt32Array([29 * L + 12, 25 * L + 9])))
	main.refresh()
	var tanda: MapMarkers = main.map_view._tanda
	var kotak: Rect2 = tanda.code_rect(main.state.lines[0])
	for z: GameState.Zone in main.state.zones:
		var pusat: Vector2 = main.map_view.screen_of(z.tile)
		check(not kotak.has_point(pusat), "kode %s menutupi zona %d" % [kotak, z.id])
	await _tutup(main)


func test_saran_trayek_rugi() -> void:
	var main: Main = await _dengan_dua_trayek()
	var id: int = main.state.lines[0].id
	_lewati_hari(main, LineHint.HARI - 1, func(line: GameState.Line) -> void: line.income = 0)
	check(not main.line_hint.visible, "belum lama merugi")
	_lewati_hari(main, 1, func(line: GameState.Line) -> void: line.income = 0)
	check(main.line_hint.visible, "saran harus tampil")
	var teks: String = _semua_teks(main.line_hint)
	check(teks.contains(UiTheme.line_name(main.state.lines[0])) and teks.contains("merugi"), teks)
	check(teks.contains("armada") or teks.contains("tarif"), "harus menyebut yang bisa dilakukan: " + teks)
	await _periksa(main, Vector2i(1280, 720), "saran")
	check(main.map_area(false).grow(0.5).encloses(Rect2(main.line_hint.position, main.line_hint.size)),
			"saran tidak boleh menutupi kontrol: %s" % main.line_hint.get_rect())
	main.commands.pick_tool(GameState.Mode.BUS)
	check(not main.line_hint.visible, "saran menyingkir saat menggambar")
	main.commands.cancel_tool()
	check(main.line_hint.visible, "lalu kembali")
	_tekan(main, "Lihat trayek", main.line_hint)
	check(main.commands.selected_line().id == id and not main.line_hint.visible, "panel trayek harus terbuka")
	main.commands.clear_selection()
	_lewati_hari(main, LineHint.JEDA - 1, func(line: GameState.Line) -> void: line.income = 0)
	check(not main.line_hint.visible, "tidak boleh langsung berulang")
	_lewati_hari(main, 1, func(line: GameState.Line) -> void: line.income = 0)
	check(main.line_hint.visible and _semua_teks(main.line_hint).contains(
			UiTheme.line_name(main.state.lines[1])), "berikutnya trayek yang lain")
	_tekan(main, "Mengerti", main.line_hint)
	_lewati_hari(main, 2 * LineHint.JEDA, func(line: GameState.Line) -> void: line.income = 0)
	check(not main.line_hint.visible, "tidak diulang setelah dimengerti")
	main.start_new(6)
	check(main.line_hint.known.has(LineHint.Kind.RUGI) and not main.line_hint.known.has(LineHint.Kind.PENUH),
			"diingat di permainan berikutnya, tetapi hanya masalah itu")
	await _tutup(main)


## Saran harus cocok dengan penyebabnya: ramai, sepi, atau terlalu jarang lewat.
func test_saran_rugi_sesuai_penyebab() -> void:
	for kasus: Array in [
			[4, 100_000, ["Naikkan tarif"], ["armada"]],
			[4, 0, ["sepi", "Kurangi armada", "halte"], ["arif"]],
			[1, 0, ["sepi", "menunggu", "Tambah armada", "halte"], ["arif"]]]:
		var main: Main = await _dengan_dua_trayek()
		main.state.lines[0].fleet = kasus[0]
		_lewati_hari(main, LineHint.HARI, func(line: GameState.Line) -> void:
			line.income = 0
			line.riders = kasus[1])
		var teks: String = _semua_teks(main.line_hint)
		for kata: String in kasus[2]:
			check(teks.contains(kata), "harus menyebut %s: %s" % [kata, teks])
		for kata: String in kasus[3]:
			check(not teks.contains(kata), "tidak boleh menyebut %s: %s" % [kata, teks])
		await _periksa(main, Vector2i(1280, 720), "saran rugi")
		await _tutup(main)


func test_saran_trayek_penuh() -> void:
	var main: Main = await _dengan_dua_trayek()
	var g: GameState.Group = main.state.groups[0]
	g.lines = PackedInt32Array([main.state.lines[0].id])
	g.carried = 0.5
	var penuh: Callable = func(line: GameState.Line) -> void:
		line.income = 2 * line.cost
		line.riders = 100_000
	_lewati_hari(main, LineHint.HARI, penuh)
	var teks: String = _semua_teks(main.line_hint)
	check(main.line_hint.visible and teks.contains("penuh") and teks.contains("Tambah armada")
			and teks.contains("tarif"), teks)
	main.state.lines[0].fleet = Balance.MAX_FLEET
	main.refresh()
	teks = _semua_teks(main.line_hint)
	check(teks.contains("Naikkan tarif") and not teks.contains("Tambah armada"), "armada tidak bisa ditambah: " + teks)
	g.carried = 1.0
	_lewati_hari(main, 1, penuh)
	check(not main.line_hint.visible, "saran hilang setelah tidak penuh")
	await _tutup(main)


func _dengan_dua_trayek() -> Main:
	var main: Main = await _buka()
	main.start_new(5)
	main.state.cash = 1_000_000_000_000
	_buka_trayek(main, GameState.Mode.ANGKOT)
	main.set_speed(1)
	ok(Lines.open(main.state, GameState.Mode.ANGKOT, PackedInt32Array([14 * L + 14, 14 * L + 27])))
	main.commands.clear_selection()
	for g: GameState.Group in main.state.groups:
		g.carried = 1.0
	return main


## Meniru hari yang lewat tanpa simulasi. `atur` mengisi hasil tiap trayek hari itu.
func _lewati_hari(main: Main, n: int, atur: Callable) -> void:
	for i: int in n:
		main.state.day += 1
		for line: GameState.Line in main.state.lines:
			line.opened_day = -10
			line.cost = Lines.daily_cost(line)
			atur.call(line)
		main.line_hint.observe(main.state)
	main.refresh()


func test_batas_tahun_di_bilah_atas() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	check(_semua_teks(main.top_bar).contains("Th 1 / 10"), "batas waktu harus terlihat: " + _semua_teks(main.top_bar))
	main.state.day = Balance.MAX_DAYS
	main.refresh()
	check(_semua_teks(main.top_bar).contains("Th 10 / 10"), "tahun tidak boleh melewati batas: " + _semua_teks(main.top_bar))
	await _tutup(main)


func test_cara_bermain() -> void:
	for ukuran: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		tree.root.size = ukuran
		var main: Main = await _buka()
		main.start_new(5)
		main.open_menu()
		await _periksa(main, ukuran, "menu dengan cara bermain")
		_tekan(main, "Cara bermain", main.dialogs)
		var teks: String = _semua_teks(main.dialogs)
		for isi: String in ["%d%%" % roundi(Balance.WIN_SHARE * 100.0), "rata-rata %d hari" % Balance.HISTORY_DAYS,
				"10 tahun", "Kas minus %d hari" % Balance.BANKRUPT_DAYS, "%d%%" % roundi(Balance.JAM_SPEED * 100.0),
				"Terakhir", "ruang kendaraan lain berkurang", "Gabungkan bus dan kereta",
				"Angkot", "Bus", "Kereta", "Jalur", "arif", "%d kendaraan" % Balance.MAX_FLEET,
				Rupiah.short(Balance.MONTHLY_SUBSIDY)]:
			check(teks.contains(isi), "aturan harus memuat %s: %s" % [isi, teks])
		await _periksa(main, ukuran, "cara bermain")
		for kartu: Node in main.dialogs.find_children("*", "PanelContainer", true, false):
			var kotak: Rect2 = (kartu as Control).get_global_rect()
			check(Rect2(Vector2.ZERO, ukuran).grow(-12.0).encloses(kotak), "kartu harus muat di layar: %s" % kotak)
		main.go_back()
		check(_teks_tombol(main.dialogs).has("Lanjut bermain"), "kembali ke menu jeda")
		main.go_back()
		check(not main.dialogs.visible, "lalu kembali bermain")
		await _tutup(main)


func test_layar_kalah_memberi_saran() -> void:
	var s: GameState = Game.create(1)
	for hasil: GameState.Result in [GameState.Result.KAS_HABIS, GameState.Result.MACET_TOTAL, GameState.Result.WAKTU_HABIS]:
		s.result = hasil
		var teks: String = Dialogs.ending(s)[1]
		check(teks.contains("Lain kali"), "harus ada saran: " + teks)


func test_hitungan_mundur_kas_menjeda() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	main.state.cash = -1_000_000_000_000
	main.set_speed(4)
	main._process(1.0)
	check(main.state.day == 1 and main.state.period == 0, "langkah berikutnya tidak boleh jalan: hari %d" % main.state.day)
	check(main.speed == 0 and main.dialogs.visible, "waktu harus berhenti saat kas mulai minus")
	var teks: String = _semua_teks(main.dialogs)
	check(teks.contains("Kas minus") and teks.contains("Jual armada") and teks.contains("naikkan tarif")
			and teks.contains("%d hari" % (Balance.BANKRUPT_DAYS - 1)), "sebab, tindakan, dan sisa hari: " + teks)
	await _periksa(main, Vector2i(1280, 720), "hitungan mundur")
	main.go_back()
	main.set_speed(4)
	main._process(1.0)
	check(main.speed == 4 and not main.dialogs.visible, "tidak menjeda lagi di hari kedua")
	await _tutup(main)


func test_hitungan_mundur_macet_menjeda() -> void:
	var main: Main = await _buka()
	for permainan: int in 2:
		main.start_new(5)
		_macetkan(main)
		main.set_speed(4)
		main._process(1.0)
		check(main.state.jam_days == 1 and main.speed == 0, "berhenti di hari macet pertama, permainan %d" % permainan)
		var teks: String = _semua_teks(main.dialogs)
		check(teks.contains("macet") and teks.contains("%d%%" % roundi(Balance.JAM_SPEED * 100.0))
				and teks.contains("bus") and teks.contains("%d hari" % (Balance.JAM_DAYS - 1)), teks)
		main.go_back()
		# Macet yang putus lalu mulai lagi tidak menjeda tiap kali.
		main.state.jam_days = 0
		main.set_speed(1)
		main._process(1.0)
		check(main.state.jam_days == 1 and main.speed == 1, "kedipan tidak menjeda")
		main.state.jam_days = 9
		main._process(1.0)
		check(main.state.jam_days == 10 and main.speed == 0 and main.dialogs.visible, "berhenti lagi di hari ke-10")
		main.go_back()
	await _tutup(main)


func _macetkan(main: Main) -> void:
	for g: GameState.Group in main.state.groups:
		g.trips *= 50.0


func test_kas_dan_macet_mulai_bersamaan() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_macetkan(main)
	main.state.cash = -1_000_000_000_000
	main.set_speed(4)
	main._process(1.0)
	var teks: String = _semua_teks(main.dialogs)
	check(teks.contains("Kas minus") and teks.contains("macet"), "kedua sebab harus disebut: " + teks)
	await _periksa(main, Vector2i(1280, 720), "dua hitungan mundur")
	await _tutup(main)


func test_penjelasan_benar_saat_jeda() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	var g: GameState.Group = _buka_trayek_petunjuk(main)
	main.commands.select_zone(g.from)
	var isi: String = SaveStore.to_text(main.state)
	var teks: String = _semua_teks(main.zone_panel)
	check(teks.contains("Dengan angkutan umum") and not teks.contains("tidak ada trayek"), "trayek baru: " + teks)
	check(_kelompok_tampil(main, g).transit_cost >= 0.0, "lapisan permintaan harus tahu trayek baru")
	main.commands.set_layer(MapOverlay.Layer.PERMINTAAN)
	await tree.process_frame
	check(SaveStore.to_text(main.state) == isi, "melihat tidak boleh mengubah permainan")
	main.commands.select_line(main.state.lines[0].id)
	main.commands.edit_stops()
	main.commands.confirm()
	main.commands.select_zone(g.from)
	teks = _semua_teks(main.zone_panel)
	check(not teks.contains("tidak ada trayek"), "disimpan tanpa perubahan: " + teks)
	# Dimuat lagi sebelum waktu berjalan.
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	_tekan(main, "Lanjutkan")
	main.commands.select_zone(g.from)
	teks = _semua_teks(main.zone_panel)
	check(not teks.contains("tidak ada trayek"), "setelah dimuat: " + teks)
	main.commands.select_line(main.state.lines[0].id)
	main.commands.ask_remove()
	_tekan(main, "Hapus trayek", main.dialogs)
	main.commands.select_zone(g.from)
	teks = _semua_teks(main.zone_panel)
	check(teks.contains("tidak ada trayek"), "trayek dihapus: " + teks)
	_jalankan(main, 2 * Balance.REFRESH_SLOTS)
	check(_kelompok_tampil(main, g) == main.state.groups[_nomor(main, g)], "setelah semua rute dihitung ulang memakai data simulasi")
	await _tutup(main)


## Kelompok yang sama di permainan yang mungkin sudah dimuat ulang.
func _nomor(main: Main, g: GameState.Group) -> int:
	for i: int in main.state.groups.size():
		if main.state.groups[i].from == g.from and main.state.groups[i].to == g.to:
			return i
	return -1


## Kelompok yang dipakai lapisan permintaan.
func _kelompok_tampil(main: Main, g: GameState.Group) -> GameState.Group:
	return main.map_view._data.forecast.groups(main.state)[_nomor(main, g)]


## Membuka trayek yang diminta petunjuk, dari rumah ke tujuan terbesarnya.
func _buka_trayek_petunjuk(main: Main) -> GameState.Group:
	var s: GameState = main.state
	var dari: int = Hint.zones_for(s, Hint.Step.HALTE_RUMAH)[0]
	var ke: int = Hint.zones_for(s, Hint.Step.HALTE_TUJUAN)[0]
	main.commands.pick_tool(GameState.Mode.ANGKOT)
	main.commands.tap_tile(s.zones[dari].tile)
	main.commands.tap_tile(s.zones[ke].tile)
	main.commands.confirm()
	check(s.lines.size() == 1, "trayek petunjuk harus terbuka")
	for g: GameState.Group in s.groups:
		if g.from == dari and g.to == ke:
			return g
	return null


func test_saran_tidak_untuk_trayek_berhenti() -> void:
	for kasus: String in ["armada 0", "banjir", "demo"]:
		var main: Main = await _dengan_dua_trayek()
		var line: GameState.Line = main.state.lines[0]
		_lewati_hari(main, LineHint.HARI, func(l: GameState.Line) -> void: l.income = 0)
		check(main.line_hint.visible, "saran harus tampil dulu")
		# Trayek kedua juga berhenti, jadi tidak ada saran pengganti.
		match kasus:
			"armada 0":
				for l: GameState.Line in main.state.lines:
					ok(Lines.set_fleet(main.state, l.id, 0))
			"banjir":
				Events.start(main.state, GameState.EventKind.BANJIR)
				for l: GameState.Line in main.state.lines:
					main.state.events[-1].tiles.append(l.path[0])
			"demo":
				Events.start(main.state, GameState.EventKind.DEMO)
		check(not Transit.is_running(main.state, line), "%s harus menghentikan trayek" % kasus)
		main.refresh()
		check(not main.line_hint.visible, "%s: %s" % [kasus, _semua_teks(main.line_hint)])
		await _tutup(main)
	# Yang berhenti dilewati, yang masih jalan tetap disarankan.
	var main: Main = await _dengan_dua_trayek()
	_lewati_hari(main, LineHint.HARI - 1, func(l: GameState.Line) -> void: l.income = 0)
	main.state.day += 1
	main.line_hint.observe(main.state)
	ok(Lines.set_fleet(main.state, main.state.lines[0].id, 0))
	main.refresh()
	var teks: String = _semua_teks(main.line_hint)
	check(main.line_hint.visible and teks.contains(UiTheme.line_name(main.state.lines[1])), "trayek kedua: " + teks)
	await _tutup(main)


## Penumpang transit yang tertahan di trayek lain bisa membuat trayek sepi terhitung penuh.
func test_saran_penuh_harus_ramai() -> void:
	var main: Main = await _dengan_dua_trayek()
	var g: GameState.Group = main.state.groups[0]
	g.lines = PackedInt32Array([main.state.lines[0].id])
	g.carried = 0.5
	_lewati_hari(main, LineHint.HARI, func(l: GameState.Line) -> void:
		l.income = 0
		l.riders = 3)
	var teks: String = _semua_teks(main.line_hint)
	check(teks.contains("sepi") and not teks.contains("penuh") and not teks.contains("arif"), teks)
	await _tutup(main)


func test_saran_satu_kereta_sepi() -> void:
	var main: Main = await _dengan_dua_trayek()
	main.state.lines[0].mode = GameState.Mode.KERETA
	_lewati_hari(main, LineHint.HARI, func(l: GameState.Line) -> void:
		l.income = 0
		l.riders = 0)
	var teks: String = _semua_teks(main.line_hint)
	check(teks.contains("Kereta") and teks.contains("halte") and not teks.contains("armada"), teks)
	await _tutup(main)


func test_satu_nama_zona_dan_halte() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	for z: GameState.Zone in main.state.zones:
		main.commands.select_zone(z.id)
		var g: GameState.Group = ZonePanel.largest_group(main.state.groups, z.id)
		if g == null:
			continue
		var harapan: String = "%s ke %s." % [UiTheme.ZONA_NAMA[main.state.zones[g.from].kind], UiTheme.ZONA_NAMA[main.state.zones[g.to].kind]]
		check(_semua_teks(main.zone_panel).contains(harapan), "%s: %s" % [harapan, _semua_teks(main.zone_panel)])
	main.commands.pick_tool(GameState.Mode.KERETA)
	check(not _semua_teks(main.draft_bar).to_lower().contains("stasiun"), "satu istilah: " + _semua_teks(main.draft_bar))
	await _tutup(main)


func test_jari_tertinggal_saat_ke_layar_awal() -> void:
	tree.root.size = Vector2i(1280, 720)
	var main: Main = await _buka()
	main.start_new(5)
	await tree.process_frame
	_sentuh(0, Vector2(900, 500), true)
	check(main.map_touch._jari.size() == 1, "jari harus menyentuh peta")
	main.open_menu()
	_tekan(main, "Simpan dan ke layar awal", main.dialogs)
	_tekan(main, "Lanjutkan")
	await tree.process_frame
	main.commands.pick_tool(GameState.Mode.BUS)
	var titik: Vector2 = main.map_view.screen_of(9 * L + 9)
	_sentuh(1, titik, true)
	_sentuh(1, titik, false)
	check(main.commands.tool.stops.size() == 1, "ketukan di permainan berikutnya harus diterima")
	await _tutup(main)


func test_tinggalkan_menyimpan_sekali() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	for perubahan: String in ["langkah", "perintah"]:
		if perubahan == "langkah":
			main.set_speed(1)
			main._process(0.25)
		else:
			_buka_trayek(main, GameState.Mode.BUS)
		_hapus()
		main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(FileAccess.file_exists(SIMPANAN), "%s: harus tersimpan" % perubahan)
		_hapus()
		main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check(not FileAccess.file_exists(SIMPANAN), "%s: tidak perlu disimpan dua kali" % perubahan)
	main._simpan.path = "user://tidak_ada/x.json"
	main.commands.change_fleet(1)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	main._simpan.path = SIMPANAN
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(FileAccess.file_exists(SIMPANAN), "yang gagal harus dicoba lagi")
	await _tutup(main)


## Permainan yang dimuat ulang harus berjalan persis sama dengan yang tidak pernah ditutup.
func test_sesi_dimuat_di_layar_kedua() -> void:
	var main: Main = await _buka()
	main.start_new(5)
	_buka_trayek(main, GameState.Mode.ANGKOT)
	main.commands.pick_tool(GameState.Mode.BUS)
	main.commands.tap_tile(14 * L + 14)
	main.commands.tap_tile(14 * L + 24)
	main.commands.confirm()
	check(main.state.lines.size() == 2, "dua trayek: %d" % main.state.lines.size())
	_jalankan(main, 30)
	main.commands.select_line(main.state.lines[1].id)
	main.commands.change_fleet(2)
	main.commands.change_fare(1000)
	main.commands.edit_stops()
	main.commands.undo()
	main.commands.tap_tile(18 * L + 14)
	main.commands.confirm()
	_jalankan(main, 10)
	main.commands.select_line(main.state.lines[0].id)
	main.commands.ask_remove()
	_tekan(main, "Hapus trayek", main.dialogs)
	check(main.state.lines.size() == 1, "satu trayek dihapus")
	_jalankan(main, 5)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var kedua: Main = load("res://ui/main.tscn").instantiate()
	kedua.save_path = SIMPANAN
	kedua.settings_path = SETELAN
	tree.root.add_child(kedua)
	await tree.process_frame
	_tekan(kedua, "Lanjutkan")
	check(SaveStore.to_text(kedua.state) == SaveStore.to_text(main.state), "sama setelah dimuat")
	# Melihat-lihat hanya di salah satunya.
	kedua.commands.select_zone(0)
	kedua.commands.set_layer(MapOverlay.Layer.PERMINTAAN)
	for layar: Main in [main, kedua]:
		_jalankan(layar, 150)
	check(main.state.day > 40, "waktu harus berjalan: hari %d" % main.state.day)
	check(SaveStore.to_text(kedua.state) == SaveStore.to_text(main.state), "sama setelah melangkah")
	kedua.queue_free()
	await _tutup(main)


func _jalankan(main: Main, langkah: int) -> void:
	main.set_speed(1)
	for i: int in langkah:
		main._process(0.25)
	main.set_speed(0)


## Simulasi menghitung ulang rute bergiliran, jadi rute baru butuh beberapa langkah.
func test_penjelasan_tetap_benar_setelah_melangkah() -> void:
	for benih: int in [1, 2, 3]:
		var hasil: Array[String] = []
		for dengan_panel: bool in [true, false]:
			var main: Main = await _buka()
			main.start_new(benih)
			var g: GameState.Group = _buka_trayek_petunjuk(main)
			main.commands.clear_selection()
			if dengan_panel:
				main.commands.select_zone(g.from)
			for i: int in 4 * Balance.REFRESH_SLOTS:
				_jalankan(main, 1)
				if dengan_panel:
					var teks: String = _semua_teks(main.zone_panel)
					check(not teks.contains("tidak ada trayek"), "seed %d langkah %d: %s" % [benih, i + 1, teks])
			hasil.append(SaveStore.to_text(main.state))
			await _tutup(main)
		check(hasil[0] == hasil[1], "seed %d: panel tidak boleh mengubah permainan" % benih)


func test_layar_menyala_hanya_saat_berjalan() -> void:
	var main: Main = await _buka()
	main._process(0.0)
	check(not main.keeps_screen_on, "layar awal boleh tidur")
	main.start_new(5)
	main.set_speed(4)
	main._process(0.0)
	check(main.keeps_screen_on, "waktu berjalan")
	main.open_menu()
	main._process(0.0)
	check(not main.keeps_screen_on, "menu jeda boleh tidur")
	main.go_back()
	main._process(0.0)
	check(main.keeps_screen_on, "berjalan lagi")
	main.show_start()
	main._process(0.0)
	check(not main.keeps_screen_on, "kembali ke layar awal")
	await _tutup(main)


func test_peringatan_kas_tidak_berulang() -> void:
	var main: Main = await _buka()
	for permainan: int in 2:
		main.start_new(5)
		main.state.cash = -1_000_000_000_000
		main.set_speed(1)
		main._process(1.0)
		check(main.state.negative_days == 1 and main.dialogs.visible, "minus pertama menjeda, permainan %d" % permainan)
		main.go_back()
		# Kas sempat plus lalu minus lagi.
		main.state.negative_days = 0
		main.set_speed(1)
		main._process(1.0)
		check(main.state.negative_days == 1 and main.speed == 1 and not main.dialogs.visible, "minus lagi tidak menjeda")
		main.state.negative_days = 9
		main._process(1.0)
		check(main.state.negative_days == 10 and main.speed == 0 and main.dialogs.visible, "berhenti lagi di hari ke-10")
		check(_semua_teks(main.dialogs).contains("%d hari" % (Balance.BANKRUPT_DAYS - 10)), "sisa hari")
		main.go_back()
	await _tutup(main)
