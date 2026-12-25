class_name ZonePanel extends PanelContainer
## Alasan pilihan perjalanan kelompok terbesar di satu zona.

signal closed

const LEBAR := 420.0

var _papan := PanelContainer.new()
var _nama: Label
var _jumlah: Label
var _alasan: Label


func _ready() -> void:
	custom_minimum_size.x = LEBAR
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(16, 12)))
	var kolom := VBoxContainer.new()
	add_child(kolom)
	var kepala := HBoxContainer.new()
	kolom.add_child(kepala)
	_papan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala.add_child(_papan)
	_nama = Kit.label("", UiTheme.ANGKA, UiTheme.TINTA, 800)
	_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kepala.add_child(_nama)
	kepala.add_child(Kit.icon_button(preload("res://ui/ikon/tutup.svg"), "Tutup panel", closed.emit, "Polos"))
	_jumlah = Kit.paragraph("", LEBAR - 32.0, UiTheme.TINTA_REDUP)
	kolom.add_child(_jumlah)
	_alasan = Kit.paragraph("", LEBAR - 32.0)
	kolom.add_child(_alasan)


## `groups` adalah kelompok warga dengan rute terbaru, lihat Forecast.
func show_zone(s: GameState, id: int, groups: Array[GameState.Group]) -> void:
	var z: GameState.Zone = s.zones[id]
	for anak: Node in _papan.get_children():
		_papan.remove_child(anak)
		anak.queue_free()
	_papan.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ZONA[z.kind], 14, Color.TRANSPARENT, Vector2(10, 10)))
	_papan.add_child(Kit.picture(UiTheme.ZONA_IKON[z.kind], 40, Color.WHITE))
	_nama.text = UiTheme.ZONA_NAMA[z.kind]
	var g: GameState.Group = largest_group(groups, id)
	if g == null:
		_jumlah.text = "Belum ada perjalanan di sini."
		_alasan.text = ""
		return
	_jumlah.text = "Perjalanan terbanyak: %s orang per hari" % Rupiah.full(roundi(g.trips)).trim_prefix("Rp ")
	# Tiap kalimat di barisnya sendiri supaya motor dan angkutan umum mudah dibandingkan.
	_alasan.text = Demand.explain(s, g).replace(". ", ".\n")
	reset_size()


## Kelompok dengan perjalanan terbanyak yang berasal dari atau menuju zona ini, atau null.
static func largest_group(groups: Array[GameState.Group], zone: int) -> GameState.Group:
	var hasil: GameState.Group = null
	for g: GameState.Group in groups:
		if (g.from == zone or g.to == zone) and (hasil == null or g.trips > hasil.trips):
			hasil = g
	return hasil
