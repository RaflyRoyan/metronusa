class_name LayerMenu extends VBoxContainer
## Pilihan lapisan peta dan keterangan gambarnya.

signal layer_picked(layer: MapOverlay.Layer)

const _NAMA: Array[String] = ["Kemacetan", "Permintaan", "Kepadatan halte"]

var open: bool:
	get:
		return _pilihan.visible

var _pilihan := PanelContainer.new()
var _keterangan := PanelContainer.new()
var _isi := HBoxContainer.new()


## Contoh garis atau lingkaran di keterangan.
class Contoh extends Control:
	var warna: Color
	var tebal: float = 8.0
	var bentuk: String = "garis"

	func _init(w: Color, t: float, b: String = "garis") -> void:
		warna = w
		tebal = t
		bentuk = b
		custom_minimum_size = Vector2(44, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y: float = size.y / 2.0
		match bentuk:
			"garis", "silang":
				draw_line(Vector2(0, y), Vector2(44, y), warna, tebal)
				if bentuk == "silang":
					draw_line(Vector2(16, y - 6), Vector2(28, y + 6), Color.WHITE, 3.0, true)
					draw_line(Vector2(28, y - 6), Vector2(16, y + 6), Color.WHITE, 3.0, true)
			"putus":
				for x: int in [0, 16, 32]:
					draw_line(Vector2(x, y), Vector2(x + 11, y), warna, tebal)
			"bulat", "seru":
				draw_circle(Vector2(22, y), tebal, warna, true, -1.0, true)
				if bentuk == "seru":
					draw_line(Vector2(22, y - 8), Vector2(22, y + 2), Color.WHITE, 3.5)
					draw_circle(Vector2(22, y + 7), 2.2, Color.WHITE)


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pilihan.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(4, 4)))
	_pilihan.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(_pilihan)
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 4)
	_pilihan.add_child(kolom)
	for i: int in _NAMA.size():
		var b: Button = Kit.button(_NAMA[i], layer_picked.emit.bind(i + 1), "Polos")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 260
		kolom.add_child(b)
	_keterangan.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_keterangan.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(16, 4)))
	add_child(_keterangan)
	_isi.add_theme_constant_override("separation", 14)
	_keterangan.add_child(_isi)
	_pilihan.visible = false
	_keterangan.visible = false


func toggle(buka: bool) -> void:
	if buka:
		Kit.fade_in(_pilihan)
	else:
		_pilihan.visible = false


func show_layer(layer: MapOverlay.Layer) -> void:
	_pilihan.visible = false
	_keterangan.visible = layer != MapOverlay.Layer.MATI
	for anak: Node in _isi.get_children():
		_isi.remove_child(anak)
		anak.queue_free()
	match layer:
		MapOverlay.Layer.KEMACETAN:
			_contoh(UiTheme.MACET[0], 11, "garis", "Padat")
			_contoh(UiTheme.MACET[1], 16, "garis", "Macet")
			_contoh(UiTheme.MACET[2], 21, "silang", "Macet parah")
		MapOverlay.Layer.PERMINTAAN:
			_contoh(UiTheme.TERSAMBUNG, 7, "garis", "Terhubung angkutan umum")
			_contoh(UiTheme.BELUM_TERSAMBUNG, 7, "putus", "Belum")
		MapOverlay.Layer.HALTE:
			_contoh(UiTheme.TERSAMBUNG, 13, "bulat", "Ramai")
			_contoh(UiTheme.MACET[2], 16, "seru", "Ada yang tidak terangkut")
	_isi.add_child(Kit.icon_button(preload("res://ui/ikon/tutup.svg"), "Matikan lapisan",
			layer_picked.emit.bind(MapOverlay.Layer.MATI), "Polos"))


func _contoh(warna: Color, tebal: float, bentuk: String, teks: String) -> void:
	var gambar := Contoh.new(warna, tebal, bentuk)
	gambar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_isi.add_child(gambar)
	_isi.add_child(Kit.label(teks))
