class_name LineTool extends RefCounted
## Alat menggambar: trayek baru, ubah halte trayek lama, atau jalur khusus bus. Tidak menyentuh
## layar. `mode` memakai GameState.Mode, ditambah JALUR dan NONE.

const NONE := -1
const JALUR := 3
## Ketukan menempel ke jalan terbuka terdekat dalam jarak ini (Manhattan, petak).
const SNAP := 2

var mode: int = NONE
## Halte yang sudah diketuk. Untuk JALUR berarti titik-titik jalurnya.
var stops: PackedInt32Array
## Petak yang dilalui sejauh ini.
var path: PackedInt32Array
## Harga jika dikonfirmasi sekarang.
var cost: int
## Trayek yang sedang diubah haltenya, atau 0 untuk trayek baru.
var line_id: int
## Alasan ketukan terakhir ditolak.
var reason: String
## Benar jika JALUR akan mencabut jalur, karena semua petaknya sudah berjalur khusus.
var removing: bool

## `path` setelah tiap halte. Lalu lintas mengubah rute seluruhnya, jadi mundur harus memakai rute
## lama dan bukan potongan rute baru.
var _rute: Array[PackedInt32Array] = []
var _harga: PackedInt64Array
var _cabut: PackedByteArray


func start(new_mode: int) -> void:
	cancel()
	mode = new_mode


## Mengubah halte trayek yang ada, dimulai dari halte sekarang.
func edit(s: GameState, line: GameState.Line) -> void:
	start(line.mode)
	line_id = line.id
	for i: int in line.stops.size():
		var awal := line.stops.slice(0, i + 1)
		stops = awal
		var rute: PackedInt32Array = Lines.route(s, mode, awal)
		# Halte lama yang kebanjiran tidak punya rute. Jalur lamanya tetap ditampilkan.
		path = line.path.duplicate() if rute.is_empty() else rute
		_catat(s)


## Menambah halte di petak yang diketuk. Jika ditolak, `reason` berisi alasannya.
func tap(s: GameState, tile: int) -> bool:
	reason = ""
	if mode == NONE:
		return false
	if tile < 0 or tile >= s.road.size():
		reason = "Di luar kota"
		return false
	var petak: int = tile if mode == GameState.Mode.KERETA else snap(s, tile)
	if petak < 0:
		reason = "Terlalu jauh dari jalan"
		return false
	if not stops.is_empty() and stops[stops.size() - 1] == petak:
		reason = "Titik ini sudah dipilih"
		return false
	var baru: PackedInt32Array = stops.duplicate()
	baru.append(petak)
	var rute: PackedInt32Array = Lines.route(s, _moda_rute(), baru)
	if rute.is_empty():
		reason = "Tidak ada jalan yang menghubungkan halte"
		return false
	stops = baru
	path = rute
	_catat(s)
	return true


func undo() -> void:
	reason = ""
	if stops.is_empty():
		return
	for daftar: Variant in [stops, _rute, _harga, _cabut]:
		daftar.resize(daftar.size() - 1)
	_pulihkan()


func cancel() -> void:
	mode = NONE
	line_id = 0
	reason = ""
	for daftar: Variant in [stops, _rute, _harga, _cabut]:
		daftar.clear()
	_pulihkan()


## Menjalankan perintahnya. "" jika berhasil dan alat selesai, atau alasan penolakan.
func confirm(s: GameState) -> String:
	var alasan: String
	if mode == JALUR:
		alasan = "Jalur butuh minimal 2 titik" if stops.size() < 2 \
				else Lines.set_bus_lane(s, path, not removing)
	elif line_id > 0:
		alasan = Lines.set_stops(s, line_id, stops)
	else:
		alasan = Lines.open(s, mode, stops)
	if alasan == "":
		cancel()
	return alasan


## Petak jalan terbuka terdekat dari `tile`, atau -1 jika lebih jauh dari SNAP.
static func snap(s: GameState, tile: int) -> int:
	var lebar: int = Balance.MAP_SIZE
	var terdekat: int = -1
	var jarak: int = SNAP + 1
	for y: int in range(-SNAP, SNAP + 1):
		for x: int in range(-SNAP, SNAP + 1):
			var jauh: int = absi(x) + absi(y)
			var kolom: int = tile % lebar + x
			var calon: int = tile + y * lebar + x
			if jauh >= jarak or kolom < 0 or kolom >= lebar or calon < 0 or calon >= s.road.size():
				continue
			if s.road[calon] == 1 and not Roads.is_closed(s, calon):
				terdekat = calon
				jarak = jauh
	return terdekat


func _moda_rute() -> int:
	return GameState.Mode.BUS if mode == JALUR else mode


func _catat(s: GameState) -> void:
	var semua_berjalur: bool = false
	var biaya: int = 0
	if stops.size() >= 2:
		if mode == JALUR:
			var baru := {}
			for petak: int in path:
				if s.bus_lane[petak] == 0:
					baru[petak] = true
			biaya = baru.size() * Balance.BUS_LANE_PRICE
			semua_berjalur = baru.is_empty()
		elif line_id > 0:
			biaya = Lines.quote_change(s, Lines.find(s, line_id), stops)
		else:
			biaya = Lines.quote(s, mode, stops)
	_rute.append(path)
	_harga.append(biaya)
	_cabut.append(1 if semua_berjalur else 0)
	_pulihkan()


func _pulihkan() -> void:
	var n: int = stops.size()
	path = _rute[n - 1] if n > 0 else PackedInt32Array()
	cost = _harga[n - 1] if n > 0 else 0
	removing = n > 0 and _cabut[n - 1] == 1
