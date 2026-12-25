class_name Dialogs extends Control
## Kartu di tengah layar untuk konfirmasi, menu jeda, dan akhir permainan. Waktu berhenti
## selama kartu terlihat.

const _LEBAR := 640.0

## Dipanggil saat tombol kembali ditekan.
var _kembali: Callable
var _kartu: PanelContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var tabir := ColorRect.new()
	tabir.color = UiTheme.TABIR
	tabir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tabir)
	tabir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## `tombol` berisi [teks, Callable, gaya]. Tiap tombol menutup kartu sebelum aksinya jalan.
func open(judul: String, isi: String, tombol: Array[Array], kembali: Callable = Callable(),
		tegak: bool = false) -> void:
	_buang()
	_kembali = kembali
	var tengah := CenterContainer.new()
	tengah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tengah)
	tengah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kartu = PanelContainer.new()
	_kartu.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.KERTAS, 24, Color.TRANSPARENT, Vector2(32, 26)))
	tengah.add_child(_kartu)
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 18)
	_kartu.add_child(kolom)
	var kepala: Label = Kit.label(judul, 42, UiTheme.TINTA, 800)
	kepala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kolom.add_child(kepala)
	if isi != "":
		kolom.add_child(Kit.paragraph(isi, _LEBAR, UiTheme.TINTA))
	var wadah: BoxContainer = VBoxContainer.new() if tegak else HBoxContainer.new()
	kolom.add_child(wadah)
	for data: Array in tombol:
		var b: Button = Kit.button(data[0], _pilih.bind(data[1]), data[2])
		b.custom_minimum_size.x = _LEBAR if tegak else 0.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wadah.add_child(b)
	Kit.fade_in(self)


func close() -> void:
	visible = false
	_buang()


func go_back() -> void:
	_pilih(_kembali)


func _pilih(aksi: Callable) -> void:
	close()
	if aksi.is_valid():
		aksi.call()


func _buang() -> void:
	if _kartu != null:
		var tengah: Node = _kartu.get_parent()
		remove_child(tengah)
		tengah.queue_free()
		_kartu = null


## Judul dan isi layar akhir, termasuk penyebabnya.
static func ending(s: GameState) -> Array[String]:
	var porsi: int = floori(Demand.share(s) * 100.0 + 0.000001)
	var target: int = roundi(Balance.WIN_SHARE * 100.0)
	var catatan: String = "\n\nAngkutan umum %d%%, %d trayek, %s." % [
			porsi, s.lines.size(), TopBar.date_text(s.day)]
	match s.result:
		GameState.Result.MENANG:
			return ["Kota ini bergerak bersama", "%d%% warga kini naik angkutan umum. Targetmu tercapai." % porsi + catatan]
		GameState.Result.KAS_HABIS:
			return ["Kas habis", "Kas minus %d hari berturut-turut.%s" % [Balance.BANKRUPT_DAYS, _paling_rugi(s)] + catatan]
		GameState.Result.MACET_TOTAL:
			return ["Kota macet total", "Laju jalan di bawah %d%% kecepatan normal selama %d hari berturut-turut. Terlalu banyak warga masih naik motor." % [
					roundi(Balance.JAM_SPEED * 100.0), Balance.JAM_DAYS] + catatan]
	@warning_ignore("integer_division")
	var tahun: int = Balance.MAX_DAYS / (12 * Balance.DAYS_PER_MONTH)
	return ["Waktu habis", "%d tahun berlalu, tetapi angkutan umum belum mencapai %d%%." % [tahun, target] + catatan]


static func _paling_rugi(s: GameState) -> String:
	var terburuk: GameState.Line = null
	for line: GameState.Line in s.lines:
		if terburuk == null or line.income - line.cost < terburuk.income - terburuk.cost:
			terburuk = line
	if terburuk == null or terburuk.income >= terburuk.cost:
		return ""
	return " %s paling merugi, %s per hari." % [
			UiTheme.line_name(terburuk), Rupiah.short(terburuk.cost - terburuk.income)]
