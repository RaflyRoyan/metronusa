class_name SaveStore extends RefCounted
## Simpan dan muat satu permainan sebagai JSON, dengan satu cadangan `<path>.bak`.
##
## Pecahan disimpan sebagai byte aslinya dalam heksadesimal, karena angka desimal di JSON
## bisa bergeser pada digit terakhir saat dibaca Godot.

const VERSION := 1
const DEFAULT_PATH := "user://metronusa.json"

const _PETAK := Balance.MAP_SIZE * Balance.MAP_SIZE
## Bilangan bulat terbesar yang masih utuh sebagai angka JSON.
const _BULAT_MAKS := 9007199254740991
## Batas atas pecahan, supaya jumlah dan pangkatnya di simulasi tidak menjadi tak hingga.
const _PECAHAN_MAKS := 1e12
## Id trayek disimpan di PackedInt32Array.
const _ID_MAKS := 0x7FFFFFFF
## Batas ukuran zona. Kota sungguhan tidak sampai seribu, dan pada batas ini jumlah perjalanan
## semua zona masih jauh di bawah _PECAHAN_MAKS.
const _UKURAN_MAKS := 1e6
## Kelonggaran galat pembulatan untuk nilai yang batasnya 1.
const _SATU := 1.000001

enum _Jenis { BULAT, PECAHAN, BYTE, PECAHAN_BANYAK, BULAT_BANYAK }

## Aturan tiap bidang: [jenis, minimum, maksimum, jumlah minimum, jumlah maksimum].
const _STATE := {
	"rng": [_Jenis.BULAT, 0, 0xFFFFFFFF],
	"day": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"period": [_Jenis.BULAT, 0, Balance.PERIODS_PER_DAY - 1],
	"cash": [_Jenis.BULAT, -_BULAT_MAKS, _BULAT_MAKS],
	"road": [_Jenis.BYTE],
	"low": [_Jenis.BYTE],
	"bus_lane": [_Jenis.BYTE],
	"next_line_id": [_Jenis.BULAT, 1, _ID_MAKS],
	"road_load": [_Jenis.PECAHAN_BANYAK, 0.0, _PECAHAN_MAKS, _PETAK, _PETAK],
	"share_history": [_Jenis.PECAHAN_BANYAK, 0.0, _SATU, 0, Balance.HISTORY_DAYS],
	"avg_speed": [_Jenis.PECAHAN, 0.0, _SATU],
	"transit_trips_today": [_Jenis.PECAHAN, 0.0, _PECAHAN_MAKS],
	"trips_today": [_Jenis.PECAHAN, 0.0, _PECAHAN_MAKS],
	"speed_today": [_Jenis.PECAHAN, 0.0, Balance.PERIODS_PER_DAY * _SATU],
	"negative_days": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"jam_days": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"result": [_Jenis.BULAT, 0, GameState.Result.WAKTU_HABIS],
}
const _ZONE := {
	"id": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"tile": [_Jenis.BULAT, 0, _PETAK - 1],
	"kind": [_Jenis.BULAT, 0, GameState.ZoneKind.SEKOLAH],
	# Ukuran mendekati nol membuat pembagian daya tarik tujuan menjadi nol per nol.
	"size": [_Jenis.PECAHAN, 0.000001, _UKURAN_MAKS],
}
const _LINE := {
	"id": [_Jenis.BULAT, 1, _ID_MAKS],
	"mode": [_Jenis.BULAT, 0, GameState.Mode.KERETA],
	"stops": [_Jenis.BULAT_BANYAK, 0, _PETAK - 1, 2, _BULAT_MAKS],
	"path": [_Jenis.BULAT_BANYAK, 0, _PETAK - 1, 2, _BULAT_MAKS],
	"fleet": [_Jenis.BULAT, 0, Balance.MAX_FLEET],
	"fare": [_Jenis.BULAT, 0, Balance.MAX_FARE],
	"opened_day": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"riders": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"income": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"riders_today": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"income_today": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"cost": [_Jenis.BULAT, 0, _BULAT_MAKS],
}
## Biaya -1.0 berarti tidak tersedia.
const _GROUP := {
	"from": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"to": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"trips": [_Jenis.PECAHAN, 0.0, _PECAHAN_MAKS],
	"share": [_Jenis.PECAHAN, 0.0, _SATU],
	"motor_cost": [_Jenis.PECAHAN, -1.0, _PECAHAN_MAKS],
	"transit_cost": [_Jenis.PECAHAN, -1.0, _PECAHAN_MAKS],
	"fare": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"lines": [_Jenis.BULAT_BANYAK, 1, _ID_MAKS, 0, _BULAT_MAKS],
	"motor_path": [_Jenis.BULAT_BANYAK, 0, _PETAK - 1, 0, _BULAT_MAKS],
	"carried": [_Jenis.PECAHAN, 0.0, _SATU],
}
const _EVENT := {
	"kind": [_Jenis.BULAT, 0, GameState.EventKind.DEMO],
	"start_day": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"end_day": [_Jenis.BULAT, 0, _BULAT_MAKS],
	"tiles": [_Jenis.BULAT_BANYAK, 0, _PETAK - 1, 0, _BULAT_MAKS],
	"zone": [_Jenis.BULAT, -1, _BULAT_MAKS],
}


static func to_text(s: GameState) -> String:
	var data: Dictionary = _pack(s, _STATE)
	data["version"] = VERSION
	data["zones"] = s.zones.map(func(z: GameState.Zone) -> Dictionary: return _pack(z, _ZONE))
	data["lines"] = s.lines.map(func(l: GameState.Line) -> Dictionary: return _pack(l, _LINE))
	data["groups"] = s.groups.map(func(g: GameState.Group) -> Dictionary: return _pack(g, _GROUP))
	data["events"] = s.events.map(func(e: GameState.Event) -> Dictionary: return _pack(e, _EVENT))
	return JSON.stringify(data, "", true, true)


## null jika teks bukan simpanan yang sah.
static func from_text(text: String) -> GameState:
	# parse() milik objek JSON tidak mencetak error mesin, berbeda dari JSON.parse_string().
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	var versi: Variant = data.get("version")
	if not versi is float or versi != VERSION:
		return null
	var s := GameState.new()
	if not _unpack(data, s, _STATE) \
			or not _unpack_list(data.get("zones"), s.zones, GameState.Zone, _ZONE) \
			or not _unpack_list(data.get("lines"), s.lines, GameState.Line, _LINE) \
			or not _unpack_list(data.get("groups"), s.groups, GameState.Group, _GROUP) \
			or not _unpack_list(data.get("events"), s.events, GameState.Event, _EVENT) \
			or not _consistent(s):
		return null
	return s


## Ditulis ke berkas sementara dulu, lalu simpanan lama menjadi cadangan. false jika gagal,
## dan simpanan lama tetap bisa dimuat.
static func save(s: GameState, path: String = DEFAULT_PATH) -> bool:
	var sementara: String = path + ".tmp"
	var cadangan: String = path + ".bak"
	var text: String = to_text(s)
	# Keadaan yang tidak bisa dimuat lagi tidak boleh menggantikan simpanan yang baik.
	if from_text(text) == null:
		return false
	var file := FileAccess.open(sementara, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	# FileAccess tidak melaporkan kegagalan menulis ke disk, jadi isinya dibaca ulang.
	if FileAccess.get_file_as_bytes(sementara) != text.to_utf8_buffer():
		DirAccess.remove_absolute(sementara)
		return false
	# Berkas utama yang rusak tidak boleh menimpa cadangan yang baik.
	var dicadangkan: bool = _load(path) != null \
			and DirAccess.rename_absolute(path, cadangan) == OK
	if DirAccess.rename_absolute(sementara, path) == OK:
		return true
	if dicadangkan:
		DirAccess.rename_absolute(cadangan, path)
	DirAccess.remove_absolute(sementara)
	return false


## Berkas utama, atau cadangannya, atau null jika tidak ada yang sah.
static func load_game(path: String = DEFAULT_PATH) -> GameState:
	var s: GameState = _load(path)
	return s if s != null else _load(path + ".bak")


static func _load(path: String) -> GameState:
	if not FileAccess.file_exists(path):
		return null
	var isi: PackedByteArray = FileAccess.get_file_as_bytes(path)
	# Simpanan hanya berisi ASCII. Byte lain disaring supaya tidak memunculkan error mesin.
	for byte: int in isi:
		if byte == 0 or byte > 127:
			return null
	return from_text(isi.get_string_from_ascii())


static func _pack(objek: Object, aturan: Dictionary) -> Dictionary:
	var data := {}
	for nama: String in aturan:
		var nilai: Variant = objek.get(nama)
		match aturan[nama][0]:
			_Jenis.PECAHAN:
				data[nama] = PackedFloat64Array([nilai]).to_byte_array().hex_encode()
			_Jenis.PECAHAN_BANYAK:
				data[nama] = (nilai as PackedFloat64Array).to_byte_array().hex_encode()
			_Jenis.BYTE:
				data[nama] = (nilai as PackedByteArray).hex_encode()
			_:
				data[nama] = nilai
	return data


static func _unpack_list(data: Variant, hasil: Array, kelas: GDScript, aturan: Dictionary) -> bool:
	if not data is Array:
		return false
	for isi: Variant in data:
		var objek: Object = kelas.new()
		if not isi is Dictionary or not _unpack(isi, objek, aturan):
			return false
		hasil.append(objek)
	return true


## false jika ada bidang yang hilang, salah tipe, atau di luar batas.
static func _unpack(data: Dictionary, objek: Object, aturan: Dictionary) -> bool:
	for nama: String in aturan:
		var syarat: Array = aturan[nama]
		var mentah: Variant = data.get(nama)
		var nilai: Variant = null
		match syarat[0]:
			_Jenis.BULAT:
				if _is_int(mentah, syarat[1], syarat[2]):
					nilai = int(mentah)
			_Jenis.BULAT_BANYAK:
				if mentah is Array and mentah.size() >= syarat[3] and mentah.size() <= syarat[4] \
						and mentah.all(func(v: Variant) -> bool: return _is_int(v, syarat[1], syarat[2])):
					nilai = PackedInt32Array(mentah)
			_Jenis.BYTE:
				if _is_hex(mentah, _PETAK, _PETAK):
					var byte: PackedByteArray = String(mentah).hex_decode()
					if byte.count(0) + byte.count(1) == _PETAK:
						nilai = byte
			_Jenis.PECAHAN:
				if _is_hex(mentah, 8, 8):
					var angka: float = String(mentah).hex_decode().decode_double(0)
					if _in_range(angka, syarat[1], syarat[2]):
						nilai = angka
			_Jenis.PECAHAN_BANYAK:
				if _is_hex(mentah, syarat[3] * 8, syarat[4] * 8) and String(mentah).length() % 16 == 0:
					var angka: PackedFloat64Array = \
							String(mentah).hex_decode().to_float64_array()
					if Array(angka).all(
							func(v: float) -> bool: return _in_range(v, syarat[1], syarat[2])):
						nilai = angka
		if nilai == null:
			return false
		objek.set(nama, nilai)
	return true


static func _is_int(v: Variant, minimum: int, maksimum: int) -> bool:
	return v is float and _in_range(v, minimum, maksimum) and v == floorf(v)


static func _in_range(v: float, minimum: float, maksimum: float) -> bool:
	return is_finite(v) and v >= minimum and v <= maksimum


## Teks heksadesimal yang mewakili `minimum` sampai `maksimum` byte.
static func _is_hex(v: Variant, minimum: int, maksimum: int) -> bool:
	if not v is String:
		return false
	var teks: String = v
	if teks.length() % 2 != 0 or teks.length() < minimum * 2 or teks.length() > maksimum * 2:
		return false
	# is_valid_hex_number() menerima tanda di depan, sedangkan hex_decode() tidak.
	return teks.is_empty() or (teks.is_valid_hex_number() and not teks[0] in "+-")


## Rujukan antarbidang yang dipakai simulasi sebagai indeks atau pembagi.
static func _consistent(s: GameState) -> bool:
	for i: int in s.zones.size():
		if s.zones[i].id != i:
			return false
	# Konser memilih zona tujuan secara acak, jadi harus ada paling sedikit satu.
	if not s.zones.any(
			func(z: GameState.Zone) -> bool: return z.kind != GameState.ZoneKind.RUMAH):
		return false
	var trayek := {}
	for line: GameState.Line in s.lines:
		if trayek.has(line.id) or line.id >= s.next_line_id or not _is_route(line):
			return false
		trayek[line.id] = true
	for g: GameState.Group in s.groups:
		if g.from >= s.zones.size() or g.to >= s.zones.size() \
				or not _is_cost(g.motor_cost) or not _is_cost(g.transit_cost) \
				or not Array(g.lines).all(func(id: int) -> bool: return trayek.has(id)):
			return false
	return s.events.all(func(e: GameState.Event) -> bool: return e.zone < s.zones.size())


## Petak berurutan di path harus bersebelahan, dan semua halte dilewati sesuai urutannya.
static func _is_route(line: GameState.Line) -> bool:
	for i: int in range(1, line.path.size()):
		if Transit.distance(line.path[i - 1], line.path[i]) != 1:
			return false
	var posisi: int = 0
	for halte: int in line.stops:
		posisi = line.path.find(halte, posisi)
		if posisi < 0:
			return false
	return true


static func _is_cost(biaya: float) -> bool:
	return biaya == -1.0 or biaya >= 0.0
