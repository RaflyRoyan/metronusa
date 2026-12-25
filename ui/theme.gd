class_name UiTheme extends RefCounted
## Warna, huruf, dan gaya semua kontrol. Dasar warnanya tinta tua di atas kertas hangat,
## supaya warna trayek menjadi yang paling mencolok di layar.

const TINTA := Color("16233a")
const TINTA_REDUP := Color("4a566a")
const KERTAS := Color("fdfcf7")
const KERTAS_TEKAN := Color("e3e5da")
const GARIS := Color("d3d7ca")
const BAHAYA := Color("a61b1b")
const BAHAYA_MUDA := Color("fbe4e0")
const PERINGATAN := Color("6b4600")
const PERINGATAN_MUDA := Color("ffecb8")
const UNTUNG := Color("0b6340")
const TABIR := Color(0.055, 0.09, 0.15, 0.62)

const TANAH := Color("e3e8da")
const SAWAH := Color("d5e1c3")
const AIR := Color("b3d2dc")
const DATARAN_RENDAH := Color("cfdccb")
const TEPI_AIR := Color("9cc0cc")
const JALAN := Color("ffffff")
const TEPI_JALAN := Color("c3c9bb")

## Warna zona sengaja kusam. Diurutkan sesuai GameState.ZoneKind.
const ZONA: Array[Color] = [
	Color("8a5340"), Color("46587a"), Color("77601c"), Color("4c6a45"),
]
## Warna trayek: cukup gelap untuk teks putih, cukup pekat untuk menonjol di peta.
const TRAYEK: Array[Color] = [
	Color("d4213d"), Color("0062cc"), Color("00804a"), Color("8a2fc9"), Color("cf4a06"),
	Color("007d8c"), Color("c5127d"), Color("4a7a00"), Color("3b3fb0"), Color("9a5b00"),
	Color("0079b8"), Color("8e1230"), Color("6d6a00"), Color("7a3ea8"), Color("6b3b22"),
	Color("00665c"),
]
## Tingkat kemacetan: makin parah makin gelap, jadi terbaca tanpa membedakan rona.
const MACET: Array[Color] = [Color("e9b949"), Color("cf6a1a"), Color("6d0f2c")]
const TERSAMBUNG := Color("0062cc")
const BELUM_TERSAMBUNG := Color("b34a00")

const TEKS := 26
const ANGKA := 34
const JUDUL := 38
## Ukuran sentuh terkecil: 48 dp pada HP setinggi 360 dp.
const SENTUH := 96.0
const SELA := 12
const LAMA := 0.18

const _HURUF: FontFile = preload("res://ui/font/PlusJakartaSans.ttf")
const ZONA_IKON: Array[Texture2D] = [
	preload("res://ui/ikon/rumah.svg"), preload("res://ui/ikon/kantor.svg"),
	preload("res://ui/ikon/pasar.svg"), preload("res://ui/ikon/sekolah.svg"),
]
const MODA_IKON: Array[Texture2D] = [
	preload("res://ui/ikon/angkot.svg"), preload("res://ui/ikon/bus.svg"),
	preload("res://ui/ikon/kereta.svg"), preload("res://ui/ikon/jalur.svg"),
]
const KEJADIAN_IKON: Array[Texture2D] = [
	preload("res://ui/ikon/banjir.svg"), preload("res://ui/ikon/konser.svg"),
	preload("res://ui/ikon/mudik.svg"), preload("res://ui/ikon/demo.svg"),
]
const ZONA_NAMA: Array[String] = ["Permukiman", "Perkantoran", "Pasar", "Sekolah"]
const MODA_NAMA: Array[String] = ["Angkot", "Bus", "Kereta", "Jalur"]


static func line_color(line: GameState.Line) -> Color:
	return id_color(line.id)


static func id_color(id: int) -> Color:
	return TRAYEK[(id - 1) % TRAYEK.size()]


static func line_name(line: GameState.Line) -> String:
	return "%s %d" % [MODA_NAMA[line.mode], line.id]


## Kode pendek di peta, misalnya "B3".
static func line_code(line: GameState.Line) -> String:
	return MODA_NAMA[line.mode].left(1) + str(line.id)


## Huruf dengan ketebalan 200 sampai 800.
static func font(tebal: int) -> Font:
	var huruf := FontVariation.new()
	huruf.base_font = _HURUF
	huruf.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): tebal}
	return huruf


static func box(warna: Color, radius: int = 16, tepi: Color = Color.TRANSPARENT,
		isi: Vector2 = Vector2(16, 8)) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = warna
	gaya.set_corner_radius_all(radius)
	if tepi.a > 0.0:
		gaya.set_border_width_all(2)
		gaya.border_color = tepi
	gaya.content_margin_left = isi.x
	gaya.content_margin_right = isi.x
	gaya.content_margin_top = isi.y
	gaya.content_margin_bottom = isi.y
	return gaya


static func make() -> Theme:
	var tema := Theme.new()
	tema.default_font = font(600)
	tema.default_font_size = TEKS
	tema.set_color("font_color", "Label", TINTA)
	tema.set_constant("line_spacing", "Label", 2)
	tema.set_stylebox("panel", "PanelContainer", box(KERTAS, 20, GARIS, Vector2(16, 16)))
	for wadah: String in ["HBoxContainer", "VBoxContainer"]:
		tema.set_constant("separation", wadah, SELA)

	_button(tema, "Button", KERTAS, GARIS, TINTA, KERTAS_TEKAN)
	tema.set_font("font", "Button", font(700))
	tema.set_constant("h_separation", "Button", 10)
	tema.set_constant("icon_max_width", "Button", 44)
	_variation(tema, "Utama", TINTA, TINTA, KERTAS, Color("34466a"))
	_variation(tema, "Bahaya", BAHAYA, BAHAYA, KERTAS, Color("7a1010"))
	_variation(tema, "BahayaSepi", KERTAS, GARIS, BAHAYA, BAHAYA_MUDA)
	# Tombol tanpa tepi untuk di dalam panel. Terpilih berarti dibalik menjadi tinta penuh.
	_variation(tema, "Polos", Color(KERTAS, 0.0), Color.TRANSPARENT, TINTA, KERTAS_TEKAN)
	return tema


static func _variation(tema: Theme, nama: String, latar: Color, tepi: Color, teks: Color,
		tekan: Color) -> void:
	tema.set_type_variation(nama, "Button")
	_button(tema, nama, latar, tepi, teks, tekan)


static func _button(tema: Theme, nama: String, latar: Color, tepi: Color, teks: Color,
		tekan: Color) -> void:
	var isi := Vector2(14, 6)
	tema.set_stylebox("normal", nama, box(latar, 16, tepi, isi))
	tema.set_stylebox("hover", nama, box(latar, 16, tepi, isi))
	tema.set_stylebox("pressed", nama, box(tekan, 16, tepi, isi))
	tema.set_stylebox("disabled", nama, box(KERTAS_TEKAN, 16, GARIS, isi))
	var fokus: StyleBoxFlat = box(Color.TRANSPARENT, 16, TERSAMBUNG, isi)
	fokus.draw_center = false
	tema.set_stylebox("focus", nama, fokus)
	for keadaan: String in ["", "_hover", "_pressed", "_focus", "_hover_pressed"]:
		tema.set_color("font%s_color" % keadaan, nama, teks)
		tema.set_color("icon%s_color" % ("_normal" if keadaan == "" else keadaan), nama, teks)
	tema.set_color("font_disabled_color", nama, TINTA_REDUP)
	tema.set_color("icon_disabled_color", nama, TINTA_REDUP)
