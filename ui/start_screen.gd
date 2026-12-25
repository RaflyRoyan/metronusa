class_name StartScreen extends Control
## Layar awal: judul di atas peta jalur, dengan tiap pilihan sebagai stasiun.

signal continue_pressed
signal new_pressed

const _BIRU := Color("0062cc")
const _MERAH := Color("d4213d")
const _HIJAU := Color("00804a")
const _KIRI := 100.0

var _pilihan := VBoxContainer.new()
var _catatan: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var judul: Label = Kit.label("Metronusa", 96, UiTheme.TINTA, 800)
	judul.position = Vector2(_KIRI, 70)
	add_child(judul)
	var sub: Label = Kit.label("Atur angkot, bus, dan kereta kotamu", 32, UiTheme.TINTA_REDUP)
	sub.position = Vector2(_KIRI + 6, 206)
	add_child(sub)
	_pilihan.position = Vector2(_KIRI + 70, 300)
	_pilihan.add_theme_constant_override("separation", 44)
	add_child(_pilihan)
	_catatan = Kit.label("", UiTheme.TEKS, UiTheme.PERINGATAN)
	_catatan.position = Vector2(_KIRI + 70, 610)
	add_child(_catatan)
	resized.connect(queue_redraw)


## `lanjut` adalah permainan tersimpan, atau null. `rusak` berarti simpanannya tidak terbaca.
func open(lanjut: GameState, rusak: bool) -> void:
	for anak: Node in _pilihan.get_children():
		_pilihan.remove_child(anak)
		anak.queue_free()
	if lanjut != null:
		_stasiun("Lanjutkan", continue_pressed.emit, "Utama")
	_stasiun("Permainan baru", new_pressed.emit, "Utama" if lanjut == null else "")
	_catatan.text = "Simpanan lama tidak bisa dibuka." if rusak else ""
	if lanjut != null:
		_catatan.text = "Tersimpan: %s, kas %s" % [TopBar.date_text(lanjut.day), Rupiah.short(lanjut.cash)]
	_catatan.add_theme_color_override("font_color", UiTheme.PERINGATAN if rusak else UiTheme.TINTA_REDUP)
	queue_redraw()
	Kit.fade_in(self)


func _stasiun(teks: String, aksi: Callable, gaya: String) -> void:
	var b: Button = Kit.button(teks, aksi, gaya)
	b.custom_minimum_size.x = 380
	b.add_theme_font_size_override("font_size", 32)
	_pilihan.add_child(b)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.TANAH)
	var kanan: float = size.x
	# Sungai dan jalan samar di belakang jalur.
	draw_polyline(_bulat([Vector2(kanan * 0.5, -40), Vector2(kanan * 0.62, 300), Vector2(kanan * 0.86, 460),
			Vector2(kanan * 0.9, 800)]), UiTheme.AIR, 90.0, true)
	for i: int in 7:
		var x: float = kanan * 0.58 + i * 110.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.65), 9.0)
		draw_line(Vector2(kanan * 0.58, 60 + i * 105.0), Vector2(kanan, 60 + i * 105.0), Color(1, 1, 1, 0.65), 9.0)
	# Jalur merah menghubungkan stasiun pilihan, lalu keluar ke peta.
	var x0: float = _KIRI + 20.0
	_jalur(_MERAH, [Vector2(x0, 270), Vector2(x0, 660), Vector2(kanan * 0.64, 660), Vector2(kanan * 0.78, 480),
			Vector2(kanan + 40, 480)])
	_jalur(_BIRU, [Vector2(kanan * 0.58, 165), Vector2(kanan * 0.68, 165), Vector2(kanan * 0.78, 330),
			Vector2(kanan * 0.78, 760)])
	_jalur(_HIJAU, [Vector2(kanan + 40, 165), Vector2(kanan * 0.88, 165), Vector2(kanan * 0.78, 270),
			Vector2(kanan * 0.64, 270), Vector2(kanan * 0.64, 760)])
	for titik: Vector2 in [Vector2(kanan * 0.58, 165), Vector2(kanan * 0.88, 165), Vector2(kanan * 0.90, 480)]:
		_halte(titik, 13.0)
	for titik: Vector2 in [Vector2(kanan * 0.78, 480), Vector2(kanan * 0.64, 660)]:
		_halte(titik, 19.0)
	for i: int in _pilihan.get_child_count():
		_halte(Vector2(x0, 300 + 48 + i * 140.0), 17.0)


func _jalur(warna: Color, titik: Array[Vector2]) -> void:
	var garis: PackedVector2Array = _bulat(titik)
	draw_polyline(garis, Color.WHITE, 24.0, true)
	draw_polyline(garis, warna, 15.0, true)


func _halte(titik: Vector2, jari: float) -> void:
	draw_circle(titik, jari, UiTheme.TINTA, true, -1.0, true)
	draw_circle(titik, jari - 5.0, Color.WHITE, true, -1.0, true)


static func _bulat(titik: Array[Vector2]) -> PackedVector2Array:
	var hasil := PackedVector2Array([titik[0]])
	for i: int in range(1, titik.size() - 1):
		var ini: Vector2 = titik[i]
		var a: Vector2 = ini.move_toward(titik[i - 1], 46.0)
		var b: Vector2 = ini.move_toward(titik[i + 1], 46.0)
		for j: int in 9:
			var t: float = j / 8.0
			hasil.append(a.lerp(ini, t).lerp(ini.lerp(b, t), t))
	hasil.append(titik[titik.size() - 1])
	return hasil
