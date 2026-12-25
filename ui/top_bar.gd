class_name TopBar extends Control
## Kas, tanggal, porsi angkutan umum, kecepatan, dan tombol menu.

signal speed_picked(speed: int)
signal menu_pressed

const TINGGI := 104.0
## Batas permainan dalam tahun.
@warning_ignore("integer_division")
const TAHUN_MAKS: int = Balance.MAX_DAYS / (12 * Balance.DAYS_PER_MONTH)
const _SPEEDS: Array[int] = [0, 1, 2, 4]
const _BULAN: Array[String] = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep",
		"Okt", "Nov", "Des"]

var _kas: Label
var _laba: Label
var _tanggal: Label
var _tahun: Label
var _porsi: Label
var _batang := ShareBar.new()
var _tombol: Dictionary[int, Button] = {}
var _perubahan: Label
var _tween: Tween


## Batang porsi angkutan umum dengan garis target menang.
class ShareBar extends Control:
	var nilai: float:
		set(v):
			nilai = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(130, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(UiTheme.box(UiTheme.KERTAS_TEKAN, 9), Rect2(Vector2.ZERO, size))
		var isi: float = clampf(nilai, 0.0, 1.0) * size.x
		if isi > 2.0:
			draw_style_box(UiTheme.box(UiTheme.TERSAMBUNG, 9), Rect2(0, 0, maxf(isi, 18.0), size.y))
		var target: float = Balance.WIN_SHARE * size.x
		draw_line(Vector2(target, -5), Vector2(target, size.y + 5), UiTheme.TINTA, 4.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(20, 8)))
	info.custom_minimum_size.y = TINGGI
	add_child(info)
	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 26)
	info.add_child(baris)
	_kas = Kit.label("", UiTheme.ANGKA, UiTheme.TINTA, 800)
	_laba = Kit.label("", UiTheme.TEKS, UiTheme.TINTA_REDUP)
	_kolom(baris, [_kas, _laba], 200)
	_tanggal = Kit.label("", UiTheme.ANGKA, UiTheme.TINTA, 800)
	_tahun = Kit.label("", UiTheme.TEKS, UiTheme.TINTA_REDUP)
	_kolom(baris, [_tanggal, _tahun], 122)
	_porsi = Kit.label("", UiTheme.TEKS, UiTheme.TINTA, 800)
	var angka := HBoxContainer.new()
	angka.add_child(_batang)
	angka.add_child(_porsi)
	_kolom(baris, [Kit.label("Angkutan umum", UiTheme.TEKS, UiTheme.TINTA_REDUP), angka], 280)

	var kendali := PanelContainer.new()
	kendali.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(4, 4)))
	add_child(kendali)
	kendali.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	kendali.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var tombol := HBoxContainer.new()
	tombol.add_theme_constant_override("separation", 4)
	kendali.add_child(tombol)
	for kecepatan: int in _SPEEDS:
		var pilih: Callable = speed_picked.emit.bind(kecepatan)
		var b: Button = Kit.icon_button(preload("res://ui/ikon/jeda.svg"), "Jeda", pilih, "Polos") \
				if kecepatan == 0 else Kit.button("%dx" % kecepatan, pilih, "Polos")
		_tombol[kecepatan] = b
		tombol.add_child(b)
	tombol.add_child(Kit.icon_button(preload("res://ui/ikon/menu.svg"), "Menu", menu_pressed.emit, "Polos"))

	_perubahan = Kit.label("", UiTheme.TEKS, Color.WHITE, 800)
	_perubahan.visible = false
	add_child(_perubahan)


func play_button() -> Button:
	return _tombol[1]


func show_speed(speed: int) -> void:
	for kecepatan: int in _tombol:
		Kit.set_active(_tombol[kecepatan], kecepatan == speed)


func show_state(s: GameState) -> void:
	_kas.text = Rupiah.short(s.cash)
	_kas.add_theme_color_override("font_color", UiTheme.BAHAYA if s.cash < 0 else UiTheme.TINTA)
	var laba: int = 0
	for line: GameState.Line in s.lines:
		laba += line.income - line.cost
	_laba.text = "Kas" if s.lines.is_empty() else Rupiah.signed(laba) + "/hari"
	_laba.add_theme_color_override("font_color", UiTheme.BAHAYA if laba < 0 else UiTheme.TINTA_REDUP)
	var tanggal: Vector3i = date(s.day)
	_tanggal.text = "%d %s" % [tanggal.x, _BULAN[tanggal.y - 1]]
	_tahun.text = "Th %d / %d" % [mini(tanggal.z, TAHUN_MAKS), TAHUN_MAKS]
	var porsi: float = Demand.share(s)
	_batang.nilai = porsi
	_porsi.text = "%d%% / %d%%" % [floori(porsi * 100.0 + 0.000001), roundi(Balance.WIN_SHARE * 100.0)]


## Menampilkan uang yang baru keluar atau masuk karena perintah pemain.
func flash_cash(selisih: int) -> void:
	if selisih == 0:
		return
	_perubahan.text = Rupiah.signed(selisih)
	_perubahan.add_theme_stylebox_override("normal", UiTheme.box(
			UiTheme.BAHAYA if selisih < 0 else UiTheme.UNTUNG, 10, Color.TRANSPARENT, Vector2(10, 1)))
	# Menutupi baris untung harian sebentar, jadi tidak ada tombol yang tertutup.
	_perubahan.global_position = _laba.global_position - Vector2(10, 1)
	_perubahan.reset_size()
	_perubahan.modulate.a = 1.0
	_perubahan.visible = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(1.4)
	_tween.tween_property(_perubahan, "modulate:a", 0.0, UiTheme.LAMA)
	_tween.tween_callback(_perubahan.hide)


## Tanggal, bulan, dan tahun permainan, semuanya mulai dari 1.
static func date(hari: int) -> Vector3i:
	@warning_ignore("integer_division")
	var bulan: int = hari / Balance.DAYS_PER_MONTH
	@warning_ignore("integer_division")
	return Vector3i(hari % Balance.DAYS_PER_MONTH + 1, bulan % 12 + 1, bulan / 12 + 1)


static func date_text(hari: int) -> String:
	var t: Vector3i = date(hari)
	return "%d %s tahun %d" % [t.x, _BULAN[t.y - 1], t.z]


func _kolom(baris: HBoxContainer, isi: Array[Control], lebar: float) -> void:
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 0)
	kolom.alignment = BoxContainer.ALIGNMENT_CENTER
	kolom.custom_minimum_size.x = lebar
	baris.add_child(kolom)
	for anak: Control in isi:
		kolom.add_child(anak)
