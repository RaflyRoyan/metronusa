extends "res://tests/test_case.gd"

const ANGKOT := GameState.Mode.ANGKOT
const BUS := GameState.Mode.BUS
const KERETA := GameState.Mode.KERETA
const BERKAS := "user://tes_simpan.json"


static func _petak(x: int, y: int) -> int:
	return y * 32 + x


static func _hex(nilai: float) -> String:
	return PackedFloat64Array([nilai]).to_byte_array().hex_encode()


func _bersihkan() -> void:
	for berkas: String in [BERKAS, BERKAS + ".bak", BERKAS + ".tmp"]:
		if FileAccess.file_exists(berkas) or DirAccess.dir_exists_absolute(berkas):
			DirAccess.remove_absolute(berkas)


func _tulis(path: String, isi: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(isi)
	f.close()


## Permainan di tengah hari dengan tiga trayek, jalur bus, banjir, konser, dan demo.
func _ramai() -> GameState:
	var s := Game.create(7)
	s.cash = 1_000_000_000_000
	for data: Array in [[ANGKOT, 14], [BUS, 29], [KERETA, 9]]:
		var alasan := Lines.open(s, data[0],
				PackedInt32Array([_petak(4, data[1]), _petak(14, data[1])]))
		check(alasan == "", "trayek harus terbuka: %s" % alasan)
	check(Lines.set_bus_lane(s, s.lines[1].path, true) == "", "jalur bus")
	for i: int in 102:
		Game.step(s)
	Events.start(s, GameState.EventKind.BANJIR)
	Events.start(s, GameState.EventKind.KONSER)
	Events.start(s, GameState.EventKind.DEMO)
	Game.step(s)
	check(s.period != 0, "harus di tengah hari")
	s.negative_days = 2
	s.jam_days = 3
	return s


static func _bidang(o: Object) -> Array:
	return o.get_property_list().filter(func(p: Dictionary) -> bool:
		return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(
		func(p: Dictionary) -> String: return p.name)


## Objek diubah menjadi Dictionary lewat daftar properti, supaya bidang baru ikut terbanding.
static func _polos(v: Variant) -> Variant:
	if v is Object:
		var hasil := {}
		for nama: String in _bidang(v):
			hasil[nama] = _polos(v.get(nama))
		return hasil
	if v is Array:
		return v.map(_polos)
	return v


func test_semua_bidang_disimpan() -> void:
	var s := _ramai()
	# Bidang yang masih bernilai bawaan di keadaan ramai.
	s.result = GameState.Result.MENANG
	s.lines[0].opened_day = 5
	s.groups[0].carried = 0.5
	var data: Dictionary = JSON.parse_string(SaveStore.to_text(s))
	var muat := SaveStore.from_text(SaveStore.to_text(s))
	check(muat != null, "harus bisa dimuat")
	if muat == null:
		return
	var contoh: Array = [
		[GameState.new(), [s], [data], [muat]],
		[GameState.Zone.new(), s.zones, data.zones, muat.zones],
		[GameState.Line.new(), s.lines, data.lines, muat.lines],
		[GameState.Group.new(), s.groups, data.groups, muat.groups],
		[GameState.Event.new(), s.events, data.events, muat.events],
	]
	for c: Array in contoh:
		var nama_bidang := _bidang(c[0])
		check(c[1].size() == c[3].size(), "jumlah objek")
		for i: int in c[1].size():
			for nama: String in nama_bidang:
				check(c[2][i].has(nama), "bidang tidak disimpan: %s" % nama)
				check(_polos(c[1][i].get(nama)) == _polos(c[3][i].get(nama)), "bidang berubah: %s" % nama)
		# Tanpa nilai selain bawaan, bidang yang lupa dimuat tidak akan ketahuan.
		for nama: String in nama_bidang:
			check(c[1].any(func(o: Object) -> bool: return _polos(o.get(nama)) != _polos(c[0].get(nama))),
					"keadaan uji belum mengisi bidang %s" % nama)


func test_lanjut_sama_persis() -> void:
	_bersihkan()
	var s := _ramai()
	check(SaveStore.save(s, BERKAS), "simpan")
	var muat := SaveStore.load_game(BERKAS)
	check(muat != null, "muat")
	if muat != null:
		for i: int in 100:
			Game.step(s)
			Game.step(muat)
		check(SaveStore.to_text(muat) == SaveStore.to_text(s), "harus sama persis")
		check(_polos(muat) == _polos(s), "state harus sama persis")
	_bersihkan()


func test_permainan_panjang_tetap_sah() -> void:
	var s := _ramai()
	for hari: int in 720:
		Game.end_day(s) if hari % 3 > 0 else Game.step(s)
		if hari % 30 == 0 and SaveStore.from_text(SaveStore.to_text(s)) == null:
			check(false, "simpanan sah ditolak pada hari %d" % s.day)
			return
	var baru := Game.create(1)
	check(SaveStore.from_text(SaveStore.to_text(baru)) != null, "permainan baru")


func test_simpanan_rusak() -> void:
	var sah: String = SaveStore.to_text(_ramai())
	for teks: String in ["", "{", "null", "[]", "1", "\"x\"", "{}", sah.left(sah.length() / 2)]:
		check(SaveStore.from_text(teks) == null, "harus null: %s" % teks.left(20))

	# Setiap bidang: dihapus atau salah tipe.
	var data: Dictionary = JSON.parse_string(sah)
	var objek: Array = [data, data.zones[0], data.lines[0], data.groups[0], data.events[0]]
	for o: Dictionary in objek:
		for kunci: String in o.keys():
			var asli: Variant = o[kunci]
			o.erase(kunci)
			check(SaveStore.from_text(JSON.stringify(data)) == null, "tanpa %s" % kunci)
			for salah: Variant in [true, null, {}, "zz"]:
				o[kunci] = salah
				check(SaveStore.from_text(JSON.stringify(data)) == null, "%s = %s" % [kunci, salah])
			o[kunci] = asli
	check(SaveStore.from_text(JSON.stringify(data)) != null, "data utuh harus sah")

	var nan_peta: String = _hex(NAN) + String(data.road_load).substr(16)
	var kasus: Array = [
		[data, "version", 2], [data, "road", "00"], [data, "low", String(data.low) + "00"],
		[data, "bus_lane", "02" + String(data.bus_lane).substr(2)], [data, "road_load", nan_peta],
		[data, "road_load", _hex(0.0)], [data, "avg_speed", _hex(INF)], [data, "avg_speed", _hex(NAN)],
		[data, "period", 4], [data, "period", -1], [data, "day", 1.5], [data, "cash", 1e300],
		[data, "result", 5], [data, "rng", -1], [data, "zones", []], [data, "zones", [1]],
		[data, "next_line_id", 1], [data.zones[0], "id", 1], [data.zones[0], "tile", 1024],
		[data.zones[0], "kind", 4], [data.zones[0], "size", _hex(0.0)], [data.zones[0], "size", _hex(1e9)],
		[data.lines[0], "mode", 3],
		[data.lines[0], "id", 2], [data.lines[0], "stops", [1]], [data.lines[0], "stops", [0, 1023]],
		[data.lines[0], "path", []], [data.lines[0], "path", [-1, 0]], [data.lines[0], "fleet", Balance.MAX_FLEET + 1],
		[data.groups[0], "from", 25], [data.groups[0], "to", -1], [data.groups[0], "lines", [99]],
		[data.groups[0], "motor_path", [1024]], [data.groups[0], "motor_path", ["1"]],
		[data.groups[0], "trips", _hex(-1.0)], [data.events[0], "kind", 4],
		[data.events[0], "zone", 25], [data.events[0], "tiles", [1024]],
	]
	for k: Array in kasus:
		var asli: Variant = k[0][k[1]]
		k[0][k[1]] = k[2]
		check(SaveStore.from_text(JSON.stringify(data)) == null, "%s = %s" % [k[1], str(k[2]).left(30)])
		k[0][k[1]] = asli


## Angka yang diubah sembarangan boleh diterima, asalkan permainan tetap bisa berjalan.
func test_rusak_tidak_membuat_crash() -> void:
	var sah: String = SaveStore.to_text(_ramai())
	var diterima := 0
	for nilai: int in [-1, 0, 1, 3, 1023]:
		var data: Dictionary = JSON.parse_string(sah)
		for o: Dictionary in [data, data.zones[13], data.lines[0], data.groups[0], data.events[0]]:
			for kunci: String in o.keys():
				var asli: Variant = o[kunci]
				if not (asli is float or asli is Array) or (asli is Array and asli.is_empty()):
					continue
				if asli is Array:
					if asli[0] is Dictionary:
						continue
					o[kunci] = asli.duplicate()
					o[kunci][-1] = nilai
				else:
					o[kunci] = nilai
				var s := SaveStore.from_text(JSON.stringify(data))
				if s != null:
					diterima += 1
					for i: int in 6:
						Game.step(s)
				o[kunci] = asli
	check(diterima > 0, "sebagian perubahan harus tetap sah")


func test_cadangan() -> void:
	_bersihkan()
	check(SaveStore.load_game(BERKAS) == null, "belum ada simpanan")
	var s := Game.create(7)
	check(SaveStore.save(s, BERKAS), "simpan 1")
	s.cash = 111
	check(SaveStore.save(s, BERKAS), "simpan 2")
	check(SaveStore.load_game(BERKAS).cash == 111, "berkas utama")
	check(not FileAccess.file_exists(BERKAS + ".tmp"), "berkas sementara harus hilang")

	_tulis(BERKAS, "{")
	check(SaveStore.load_game(BERKAS).cash == Balance.START_CASH, "pakai cadangan")
	# Berkas utama rusak tidak boleh menimpa cadangan yang baik.
	s.cash = 222
	check(SaveStore.save(s, BERKAS), "simpan 3")
	check(SaveStore.from_text(FileAccess.get_file_as_string(BERKAS + ".bak")).cash
			== Balance.START_CASH, "cadangan baik harus bertahan")
	check(SaveStore.load_game(BERKAS).cash == 222, "berkas utama baru")

	# Byte sampah tidak boleh memunculkan error.
	var f := FileAccess.open(BERKAS, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0, 255, 254, 123, 0, 200]))
	f.close()
	check(SaveStore.load_game(BERKAS).cash == Balance.START_CASH, "sampah: pakai cadangan")
	DirAccess.remove_absolute(BERKAS)
	check(SaveStore.load_game(BERKAS).cash == Balance.START_CASH, "utama hilang: pakai cadangan")
	_tulis(BERKAS + ".bak", "null")
	check(SaveStore.load_game(BERKAS) == null, "keduanya tidak sah")
	_bersihkan()


func test_simpanan_tidak_bisa_dimuat() -> void:
	_bersihkan()
	var s := Game.create(7)
	check(SaveStore.save(s, BERKAS), "simpan 1")
	s.cash = 111
	check(SaveStore.save(s, BERKAS), "simpan 2")
	s.avg_speed = NAN
	check(not SaveStore.save(s, BERKAS), "keadaan tidak sah harus ditolak")
	check(SaveStore.load_game(BERKAS).cash == 111, "berkas utama utuh")
	check(SaveStore.from_text(FileAccess.get_file_as_string(BERKAS + ".bak")).cash
			== Balance.START_CASH, "cadangan utuh")
	check(not FileAccess.file_exists(BERKAS + ".tmp"), "tidak ada berkas sementara")
	_bersihkan()


## Id trayek disimpan di PackedInt32Array, jadi id di atas 32 bit akan terpotong.
func test_id_trayek_terbesar() -> void:
	var data: Dictionary = JSON.parse_string(SaveStore.to_text(_ramai()))
	var lama: float = data.lines[0].id
	for g: Dictionary in data.groups:
		g.lines = g.lines.filter(func(id: float) -> bool: return id != lama)
	for kasus: Array in [[0x7FFFFFFE, true], [0x7FFFFFFF + 1, false]]:
		data.lines[0].id = kasus[0]
		data.next_line_id = kasus[0] + 1
		check((SaveStore.from_text(JSON.stringify(data)) != null) == kasus[1], "id %d" % kasus[0])


func test_gagal_mengganti_nama() -> void:
	_bersihkan()
	var s := Game.create(7)
	check(SaveStore.save(s, BERKAS), "simpan 1")
	check(SaveStore.save(s, BERKAS), "simpan 2")
	# Folder di tempat berkas utama membuat langkah terakhir gagal.
	DirAccess.remove_absolute(BERKAS)
	DirAccess.make_dir_absolute(BERKAS)
	s.cash = 111
	check(not SaveStore.save(s, BERKAS), "harus gagal")
	check(not FileAccess.file_exists(BERKAS + ".tmp"), "berkas sementara harus dibersihkan")
	var muat := SaveStore.load_game(BERKAS)
	check(muat != null and muat.cash == Balance.START_CASH, "cadangan harus tetap bisa dimuat")
	_bersihkan()


func test_gagal_menulis() -> void:
	_bersihkan()
	var s := Game.create(7)
	check(SaveStore.save(s, BERKAS), "simpan")
	# Folder di tempat berkas sementara membuat penulisan gagal.
	DirAccess.make_dir_absolute(BERKAS + ".tmp")
	s.cash = 111
	check(not SaveStore.save(s, BERKAS), "harus gagal")
	check(SaveStore.load_game(BERKAS).cash == Balance.START_CASH, "simpanan lama utuh")
	_bersihkan()
	check(not SaveStore.save(s, "user://tidak_ada/x.json"), "folder tidak ada")
