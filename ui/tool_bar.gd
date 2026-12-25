class_name ToolBar extends PanelContainer
## Alat di sisi kiri: tiga moda, jalur khusus, dan lapisan peta.

signal tool_picked(mode: int)
signal layers_pressed

const LEBAR := 132.0

var _tombol: Dictionary[int, Button] = {}
var _lapisan: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(4, 4)))
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 8)
	add_child(kolom)
	for mode: int in UiTheme.MODA_NAMA.size():
		_tombol[mode] = _alat(kolom, UiTheme.MODA_NAMA[mode], UiTheme.MODA_IKON[mode], tool_picked.emit.bind(mode))
	_lapisan = _alat(kolom, "Lapisan", preload("res://ui/ikon/lapisan.svg"), layers_pressed.emit)


func tool_button(mode: int) -> Button:
	return _tombol[mode]


func show_active(mode: int, lapisan: bool) -> void:
	for m: int in _tombol:
		Kit.set_active(_tombol[m], m == mode)
	Kit.set_active(_lapisan, lapisan)


func _alat(kolom: VBoxContainer, teks: String, gambar: Texture2D, aksi: Callable) -> Button:
	var b := Alat.new(teks, gambar)
	b.pressed.connect(aksi)
	kolom.add_child(b)
	return b


## Tombol dengan ikon di atas namanya.
class Alat extends Button:
	var _gambar: TextureRect
	var _nama: Label

	func _init(teks: String, gambar: Texture2D) -> void:
		accessibility_name = teks
		custom_minimum_size = Vector2(LEBAR - 8.0, UiTheme.SENTUH)
		focus_mode = Control.FOCUS_NONE
		var isi := VBoxContainer.new()
		isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isi.alignment = BoxContainer.ALIGNMENT_CENTER
		isi.add_theme_constant_override("separation", 0)
		add_child(isi)
		isi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_gambar = Kit.picture(gambar, 44, UiTheme.TINTA)
		isi.add_child(_gambar)
		_nama = Kit.label(teks, UiTheme.TEKS, UiTheme.TINTA, 700)
		_nama.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		isi.add_child(_nama)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and _nama != null:
			var warna: Color = get_theme_color("font_color")
			_gambar.modulate = warna
			_nama.add_theme_color_override("font_color", warna)
