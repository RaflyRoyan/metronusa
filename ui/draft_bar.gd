class_name DraftBar extends PanelContainer
## Bilah bawah saat menggambar: biaya, urungkan, batal, dan konfirmasi.

signal confirm_pressed
signal undo_pressed
signal cancel_pressed

var _judul: Label
var _rincian: Label
var _buka: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 20, UiTheme.GARIS, Vector2(8, 8)))
	var baris := HBoxContainer.new()
	add_child(baris)
	var jarak := MarginContainer.new()
	jarak.add_theme_constant_override("margin_left", 12)
	jarak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.add_child(jarak)
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 0)
	kolom.alignment = BoxContainer.ALIGNMENT_CENTER
	jarak.add_child(kolom)
	_judul = Kit.label("", UiTheme.ANGKA, UiTheme.TINTA, 800)
	_rincian = Kit.label("", UiTheme.TEKS, UiTheme.TINTA_REDUP)
	kolom.add_child(_judul)
	kolom.add_child(_rincian)
	baris.add_child(Kit.button("Batal", cancel_pressed.emit, "", preload("res://ui/ikon/tutup.svg")))
	baris.add_child(Kit.button("Urungkan", undo_pressed.emit, "", preload("res://ui/ikon/urungkan.svg")))
	_buka = Kit.button("Buka trayek", confirm_pressed.emit, "Utama", preload("res://ui/ikon/centang.svg"))
	_buka.custom_minimum_size.x = 250
	baris.add_child(_buka)


func confirm_button() -> Button:
	return _buka


func show_tool(s: GameState, alat: LineTool) -> void:
	var n: int = alat.stops.size()
	var jalur: bool = alat.mode == LineTool.JALUR
	if jalur:
		_buka.text = "Cabut jalur" if alat.removing else "Buat jalur"
	else:
		_buka.text = "Buka trayek" if alat.line_id == 0 else "Simpan halte"
	if n < 2:
		_judul.text = ("Ketuk awal jalur" if n == 0 else "Ketuk akhir jalur") if jalur \
				else ("Ketuk halte pertama" if n == 0 else "Ketuk halte berikutnya")
		_rincian.text = "%d petak dari jalan masih menempel" % LineTool.SNAP if alat.mode != GameState.Mode.KERETA \
				else "Halte kereta boleh di mana saja"
		_judul.add_theme_color_override("font_color", UiTheme.TINTA)
		return
	_judul.text = "Biaya " + Rupiah.short(alat.cost)
	_judul.add_theme_color_override("font_color", UiTheme.BAHAYA if alat.cost > s.cash else UiTheme.TINTA)
	if jalur:
		_rincian.text = "Uang tidak kembali" if alat.removing else "%d petak khusus bus" % alat.path.size()
	elif alat.cost > s.cash:
		_rincian.text = "Kas hanya " + Rupiah.short(s.cash)
	else:
		_rincian.text = "%d halte, %d petak" % [n, alat.path.size()]
