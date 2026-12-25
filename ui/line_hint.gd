class_name LineHint extends PanelContainer
## Saran saat sebuah trayek lama penuh atau lama merugi: apa yang terjadi dan apa yang bisa
## dilakukan. Tidak pernah menghalangi sentuhan selain tombolnya. Tiap trayek hanya disarankan
## sekali per masalah, berjarak minimal JEDA hari, dan "Mengerti" menghentikannya seterusnya.

signal line_requested(id: int)
signal understood(kind: Kind)

enum Kind { PENUH, RUGI }

const LEBAR := 440.0
## Masalah harus bertahan sekian hari berturut-turut, supaya konser sehari tidak dihitung.
const HARI := 10
## Hari paling sedikit di antara dua saran.
const JEDA := 60
## Bagian kursi terisi yang membuat trayek dianggap ramai.
const _RAMAI := 0.5

## Masalah yang sudah dimengerti pemain, sebagai Kind -> true.
var known := {}

var _teks: Label
var _trayek: int = 0
var _jenis: Kind
## Id trayek -> hari berturut-turut bermasalah, diurutkan sesuai Kind.
var _beruntun: Dictionary[int, PackedInt32Array] = {}
var _penuh_hari_ini := {}
## Saran yang sudah pernah tampil, sebagai Vector2i(id trayek, Kind).
var _pernah := {}
var _tunggu_hari: int


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.TINTA, 20, Color.WHITE, Vector2(18, 12)))
	var kolom := VBoxContainer.new()
	add_child(kolom)
	_teks = Kit.paragraph("", LEBAR - 36.0, Color.WHITE)
	kolom.add_child(_teks)
	var baris := HBoxContainer.new()
	kolom.add_child(baris)
	baris.add_child(Kit.button("Mengerti", _mengerti))
	baris.add_child(Kit.button("Lihat trayek", _lihat))
	for tombol: Button in baris.get_children():
		tombol.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Melupakan permainan sebelumnya.
func reset() -> void:
	_trayek = 0
	_beruntun.clear()
	_penuh_hari_ini.clear()
	_pernah.clear()
	_tunggu_hari = 0
	visible = false


## Dipanggil setelah tiap langkah simulasi.
func observe(s: GameState) -> void:
	_penuh_hari_ini.merge(Demand.full_lines(s))
	if s.period != 0:
		return
	var lambat: PackedFloat64Array = Roads.slowdowns(s)
	var baru: Dictionary[int, PackedInt32Array] = {}
	for line: GameState.Line in s.lines:
		var hitung := PackedInt32Array([0, 0])
		# Hari pembukaan belum utuh, dan trayek yang berhenti sudah dijelaskan panelnya.
		if s.day - line.opened_day > 1 and Transit.is_running(s, line):
			var lama: PackedInt32Array = _beruntun.get(line.id, hitung)
			# Penumpang yang tertahan di trayek lain bisa membuat trayek sepi terhitung penuh.
			if _penuh_hari_ini.has(line.id) and _ramai(line, Transit.headway(s, line, lambat)):
				hitung[Kind.PENUH] = lama[Kind.PENUH] + 1
			if line.income < line.cost:
				hitung[Kind.RUGI] = lama[Kind.RUGI] + 1
		baru[line.id] = hitung
	_beruntun = baru
	_penuh_hari_ini.clear()


## Memilih saran yang perlu tampil. Mengembalikan false jika tidak ada.
func pick(s: GameState) -> bool:
	if _trayek > 0 and (not _beruntun.has(_trayek) or _beruntun[_trayek][_jenis] == 0
			or not _berjalan(s, _trayek)):
		_tutup(s.day)
	if _trayek == 0 and s.day >= _tunggu_hari:
		for kind: Kind in [Kind.RUGI, Kind.PENUH]:
			for id: int in _beruntun:
				if _trayek == 0 and not known.has(kind) and _beruntun[id][kind] >= HARI \
						and not _pernah.has(Vector2i(id, kind)) and _berjalan(s, id):
					_trayek = id
					_jenis = kind
	if _trayek == 0:
		return false
	_tunggu_hari = s.day + JEDA
	var isi: String = _saran(s, Lines.find(s, _trayek))
	if _teks.text != isi:
		_teks.text = isi
		reset_size()
	return true


func _saran(s: GameState, line: GameState.Line) -> String:
	var nama: String = UiTheme.line_name(line)
	var penuh: bool = _beruntun[line.id][Kind.PENUH] > 0
	if _jenis == Kind.PENUH:
		if line.fleet < Balance.MAX_FLEET:
			return "%s penuh terus, sebagian orang kembali naik motor. Tambah armada atau naikkan tarif." % nama
		return "%s penuh terus dengan armada terbanyak. Naikkan tarif, atau buka trayek lain di dekatnya." % nama
	if penuh:
		return "%s merugi padahal penuh. Naikkan tarif supaya biayanya tertutup." % nama
	var jarak: float = Transit.headway(s, line)
	if _ramai(line, jarak):
		return "%s merugi padahal ramai. Naikkan tarif sedikit demi sedikit." % nama
	if line.fleet == 1 and line.mode == GameState.Mode.KERETA:
		# Kereta kedua terlalu mahal untuk trayek yang sepi.
		return "%s merugi karena sepi. Ubah haltenya ke tempat yang lebih ramai." % nama
	if line.fleet == 1:
		return "%s merugi karena sepi: orang menunggu %d menit. Tambah armada atau ubah haltenya." % [
				nama, roundi(jarak / 2.0)]
	return "%s merugi karena sepi. Kurangi armada atau ubah haltenya." % nama


## Benar jika trayeknya masih ada dan tidak berhenti karena armada 0, banjir, atau demo.
static func _berjalan(s: GameState, id: int) -> bool:
	var line: GameState.Line = Lines.find(s, id)
	return line != null and Transit.is_running(s, line)


## Benar jika kursi yang lewat kemarin terisi cukup banyak. `jarak` adalah headway dalam menit.
static func _ramai(line: GameState.Line, jarak: float) -> bool:
	var kursi: float = 2.0 * Balance.PERIOD_MINUTES * Balance.PERIODS_PER_DAY / jarak \
			* Balance.VEHICLE_CAPACITY[line.mode]
	return line.riders >= _RAMAI * kursi


func _tutup(hari: int) -> void:
	_pernah[Vector2i(_trayek, _jenis)] = true
	_trayek = 0
	_tunggu_hari = hari + JEDA
	visible = false


func _mengerti() -> void:
	known[_jenis] = true
	_tutup(_tunggu_hari - JEDA)
	understood.emit(_jenis)


func _lihat() -> void:
	var id: int = _trayek
	_tutup(_tunggu_hari - JEDA)
	line_requested.emit(id)
