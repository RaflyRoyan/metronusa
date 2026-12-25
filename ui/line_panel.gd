class_name LinePanel extends PanelContainer
## Rincian trayek terpilih: armada, tarif, penumpang, untung atau rugi, ubah, dan hapus.

signal fleet_changed(tambah: int)
signal fare_changed(tambah: int)
signal edit_pressed
signal remove_pressed
signal closed

const LEBAR := 420.0
## Jarak isi ke tepi panel.
const _SISI := 14.0
## Lebar nilai di antara tombol kurang dan tambah.
const _NILAI := LEBAR - 2.0 * (_SISI + UiTheme.SENTUH + UiTheme.SELA)
## Perubahan tarif sekali tekan, dalam rupiah.
const _LANGKAH_TARIF := 500
## Menahan tombol tarif mengulang perubahan setelah jeda ini, dalam detik.
const _TAHAN := 0.45
const _ULANG := 0.09

var _kode: Label
var _nama: Label
var _armada: Label
var _jual: Label
var _beli: Label
var _tarif: Label
var _penumpang: Label
var _laba: Label
var _tahan: int = 0
var _sisa_tahan: float


func _ready() -> void:
	custom_minimum_size.x = LEBAR
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(_SISI, 8)))
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 6)
	add_child(kolom)

	var kepala := HBoxContainer.new()
	kolom.add_child(kepala)
	_kode = Kit.label("", UiTheme.ANGKA, Color.WHITE, 800)
	_kode.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala.add_child(_kode)
	_nama = Kit.label("", UiTheme.JUDUL, UiTheme.TINTA, 800)
	_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kepala.add_child(_nama)
	kepala.add_child(Kit.icon_button(preload("res://ui/ikon/tutup.svg"), "Tutup panel", closed.emit, "Polos"))

	_armada = Kit.label("", UiTheme.JUDUL, UiTheme.TINTA, 800)
	_pengatur(kolom, "Armada", _armada, fleet_changed.emit.bind(-1), fleet_changed.emit.bind(1))
	# Harga jual di bawah tombol kurang dan harga beli di bawah tombol tambah.
	var harga := HBoxContainer.new()
	kolom.add_child(harga)
	_jual = Kit.label("", UiTheme.TEKS, UiTheme.TINTA_REDUP)
	_beli = Kit.label("", UiTheme.TEKS, UiTheme.TINTA_REDUP)
	_beli.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for teks: Label in [_jual, _beli]:
		teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		harga.add_child(teks)
	_tarif = Kit.label("", UiTheme.JUDUL, UiTheme.TINTA, 800)
	var tombol: Array[Button] = _pengatur(kolom, "Tarif", _tarif, Callable(), Callable())
	for i: int in 2:
		var arah: int = -1 if i == 0 else 1
		tombol[i].button_down.connect(_mulai_tahan.bind(arah))
		tombol[i].button_up.connect(func() -> void: _tahan = 0)

	_penumpang = Kit.label("", UiTheme.TEKS, UiTheme.TINTA, 700)
	_laba = Kit.label("", UiTheme.TEKS, UiTheme.TINTA, 700)
	var catatan := VBoxContainer.new()
	catatan.add_theme_constant_override("separation", 0)
	catatan.add_child(_penumpang)
	catatan.add_child(_laba)
	kolom.add_child(catatan)

	var aksi := HBoxContainer.new()
	aksi.add_theme_constant_override("separation", 8)
	kolom.add_child(aksi)
	aksi.add_child(Kit.button("Ubah halte", edit_pressed.emit))
	aksi.add_child(Kit.button("Hapus trayek", remove_pressed.emit, "BahayaSepi"))
	for b: Button in aksi.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func show_line(s: GameState, line: GameState.Line) -> void:
	_kode.text = UiTheme.line_code(line)
	_kode.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.line_color(line), 12, Color.TRANSPARENT, Vector2(12, 4)))
	var isi: float = LEBAR - 2.0 * _SISI
	Kit.fit_text(_nama, UiTheme.line_name(line), isi - UiTheme.SENTUH - 2.0 * UiTheme.SELA
			- _kode.get_combined_minimum_size().x, UiTheme.JUDUL)
	Kit.fit_text(_armada, str(line.fleet), _NILAI, UiTheme.JUDUL)
	Kit.fit_text(_tarif, Rupiah.full(line.fare), _NILAI, UiTheme.JUDUL)
	var setengah: float = (isi - UiTheme.SELA) / 2.0
	Kit.fit_text(_jual, "Jual %s" % Rupiah.short(Lines.refund(line.mode, 1)), setengah, UiTheme.TEKS)
	Kit.fit_text(_beli, "Beli %s" % Rupiah.short(Balance.VEHICLE_PRICE[line.mode]), setengah, UiTheme.TEKS)
	for teks: Label in [_penumpang, _laba]:
		teks.clip_text = true
		teks.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var laba: int = line.income - line.cost
	_laba.add_theme_color_override("font_color", UiTheme.TINTA)
	var henti: String = _stopped(s, line)
	if henti != "":
		_penumpang.text = henti
		_penumpang.add_theme_color_override("font_color", UiTheme.BAHAYA)
	else:
		_penumpang.add_theme_color_override("font_color", UiTheme.TINTA)
		_penumpang.text = "%s orang/hari" % Rupiah.full(line.riders).trim_prefix("Rp ")
		if _penuh(s, line):
			_penumpang.text += ", penuh"
	if s.day == line.opened_day:
		_penumpang.text = henti if henti != "" else "Hasil muncul setelah 1 hari"
		_laba.text = "Biaya %s/hari" % Rupiah.short(Lines.daily_cost(line))
		return
	_laba.text = "%s %s/hari" % ["Rugi" if laba < 0 else "Untung", Rupiah.short(absi(laba))]
	_laba.add_theme_color_override("font_color", UiTheme.BAHAYA if laba < 0 else UiTheme.UNTUNG)


func _process(delta: float) -> void:
	if _tahan == 0 or not is_visible_in_tree():
		_tahan = 0
		return
	_sisa_tahan -= delta
	if _sisa_tahan <= 0.0:
		_sisa_tahan = _ULANG
		fare_changed.emit(_tahan * _LANGKAH_TARIF)


func _mulai_tahan(arah: int) -> void:
	_tahan = arah
	_sisa_tahan = _TAHAN
	fare_changed.emit(arah * _LANGKAH_TARIF)


## Alasan trayek tidak berjalan, atau "".
static func _stopped(s: GameState, line: GameState.Line) -> String:
	if Transit.is_running(s, line):
		return ""
	if line.fleet <= 0:
		return "Berhenti: tanpa armada"
	if line.mode == GameState.Mode.ANGKOT and Events.is_active(s, GameState.EventKind.DEMO):
		return "Berhenti: sopir berdemo"
	return "Berhenti: jalan kebanjiran"


static func _penuh(s: GameState, line: GameState.Line) -> bool:
	return s.groups.any(func(g: GameState.Group) -> bool: return g.carried < 1.0 and g.lines.has(line.id))


func _pengatur(kolom: VBoxContainer, judul: String, nilai: Label, kurang: Callable,
		tambah: Callable) -> Array[Button]:
	var baris := HBoxContainer.new()
	kolom.add_child(baris)
	var b_kurang: Button = Kit.icon_button(preload("res://ui/ikon/kurang.svg"), "Kurangi " + judul, kurang)
	var b_tambah: Button = Kit.icon_button(preload("res://ui/ikon/tambah.svg"), "Tambah " + judul, tambah)
	var tengah := VBoxContainer.new()
	tengah.add_theme_constant_override("separation", -4)
	tengah.alignment = BoxContainer.ALIGNMENT_CENTER
	tengah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.add_child(b_kurang)
	baris.add_child(tengah)
	baris.add_child(b_tambah)
	for teks: Label in [Kit.label(judul, UiTheme.TEKS, UiTheme.TINTA_REDUP), nilai]:
		teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tengah.add_child(teks)
	return [b_kurang, b_tambah]
