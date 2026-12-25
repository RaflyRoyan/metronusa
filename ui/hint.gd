class_name Hint extends Control
## Petunjuk permainan pertama. Langkahnya mengikuti keadaan permainan, jadi pemain bebas
## mengerjakannya dengan urutan sendiri. Tidak pernah menghalangi sentuhan selain tombolnya.

signal skipped

enum Step { PILIH_ALAT, HALTE_RUMAH, HALTE_TUJUAN, BUKA, PUTAR }

const LEBAR := 420.0
const _TEKS: Array[String] = [
	"Buat %d%% warga naik angkutan umum. Mulai dengan mengetuk Angkot.",
	"Ketuk jalan di dekat rumah yang berkedip.",
	"Sekarang ketuk jalan di dekat tujuan yang berkedip.",
	"Tekan Buka trayek. Boleh tambah halte lain dulu.",
	"Trayek siap. Tekan 1x untuk menjalankan kota.",
]

var _gelembung := PanelContainer.new()
var _cincin := Panel.new()
var _isi: Label
var _nomor: Label
var _waktu: float


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var garis: StyleBoxFlat = UiTheme.box(Color.TRANSPARENT, 20, UiTheme.TINTA)
	garis.draw_center = false
	garis.set_border_width_all(6)
	_cincin.add_theme_stylebox_override("panel", garis)
	_cincin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cincin)
	_gelembung.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.TINTA, 20, Color.WHITE, Vector2(18, 12)))
	add_child(_gelembung)
	var kolom := VBoxContainer.new()
	_gelembung.add_child(kolom)
	_isi = Kit.paragraph("", LEBAR - 36.0, Color.WHITE)
	kolom.add_child(_isi)
	var baris := HBoxContainer.new()
	kolom.add_child(baris)
	_nomor = Kit.label("", UiTheme.TEKS, Color("c9d1de"))
	_nomor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.add_child(_nomor)
	baris.add_child(Kit.button("Lewati", skipped.emit))


static func step_of(s: GameState, alat: LineTool) -> Step:
	if alat.mode != LineTool.NONE:
		return [Step.HALTE_RUMAH, Step.HALTE_TUJUAN, Step.BUKA][mini(alat.stops.size(), 2)]
	return Step.PILIH_ALAT if s.lines.is_empty() else Step.PUTAR


## `sasaran` adalah tombol yang ditunjuk, atau null. `pojok` adalah letak gelembung.
func show_step(step: Step, sasaran: Control, pojok: Vector2) -> void:
	_isi.text = _TEKS[step]
	if step == Step.PILIH_ALAT:
		_isi.text = _TEKS[step] % roundi(Balance.WIN_SHARE * 100.0)
	_nomor.text = "%d dari %d" % [step + 1, _TEKS.size()]
	_gelembung.reset_size()
	_gelembung.position = pojok
	_cincin.visible = sasaran != null
	if sasaran != null:
		var kotak: Rect2 = sasaran.get_global_rect().grow(5.0)
		_cincin.global_position = kotak.position
		_cincin.size = kotak.size


## Tinggi gelembung saat ini, untuk menaruhnya di atas sebuah tombol.
func bubble_height() -> float:
	return _gelembung.get_combined_minimum_size().y


func _process(delta: float) -> void:
	if not visible or Kit.reduce_motion():
		return
	_waktu += delta
	_cincin.modulate.a = 0.65 + 0.35 * sin(_waktu * 5.0)


## Zona yang berkedip di langkah ini: asal lalu tujuan perjalanan terbanyak di kota.
static func zones_for(s: GameState, step: Step) -> PackedInt32Array:
	if (step != Step.HALTE_RUMAH and step != Step.HALTE_TUJUAN) or s.groups.is_empty():
		return PackedInt32Array()
	var terbesar: GameState.Group = s.groups[0]
	for g: GameState.Group in s.groups:
		if g.trips > terbesar.trips:
			terbesar = g
	return PackedInt32Array([terbesar.from if step == Step.HALTE_RUMAH else terbesar.to])
