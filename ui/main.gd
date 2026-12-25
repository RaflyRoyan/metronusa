class_name Main extends Control
## Putaran permainan: waktu, simpanan, tata letak, dan perpindahan layar.

const _TEPI := 12.0
## Hitungan mundur kekalahan menghentikan waktu lagi setelah sekian hari berturut-turut.
const _HARI_LAGI := 10

var save_path: String = SaveStore.DEFAULT_PATH
var settings_path: String = "user://setelan.cfg"
var state: GameState
var speed: int = 0
## Layar HP dijaga menyala. Nilai awalnya sama dengan bawaan Godot.
var keeps_screen_on: bool = true

@onready var map_view: MapView = $Peta
@onready var map_touch: MapTouch = $Sentuhan
@onready var chrome: Control = $Bingkai
@onready var top_bar: TopBar = $Bingkai/BilahAtas
@onready var status_strip: StatusStrip = $Bingkai/Status
@onready var tool_bar: ToolBar = $Bingkai/Alat
@onready var layer_menu: LayerMenu = $Bingkai/Lapisan
@onready var line_panel: LinePanel = $Bingkai/PanelTrayek
@onready var zone_panel: ZonePanel = $Bingkai/PanelZona
@onready var draft_bar: DraftBar = $Bingkai/BilahGambar
@onready var hint: Hint = $Bingkai/Petunjuk
@onready var line_hint: LineHint = $Bingkai/SaranTrayek
@onready var toast: Toast = $Bingkai/Pesan
@onready var dialogs: Dialogs = $Kartu
@onready var start_screen: StartScreen = $LayarAwal
@onready var commands: Commands = $Perintah

var _jam := Clock.new()
var _simpan := Autosave.new()
## Rute warga untuk panel dan lapisan peta.
var forecast := Forecast.new()
## Pemain sudah tahu simpanan gagal, jadi tidak diperingatkan lagi sampai berhasil.
var _tahu_gagal: bool
## Kas minus dan macet total sudah pernah menghentikan waktu di permainan ini.
var _tahu_minus: bool
var _tahu_macet: bool
## Kejadian yang sudah diberitahukan, sebagai [jenis, hari mulai].
var _diketahui: Array = []
var _tepi_aman := Vector4.ZERO
var _sejak_tepi: float


func _ready() -> void:
	theme = UiTheme.make()
	_simpan.path = save_path
	commands.setup(self)
	map_view.set_forecast(forecast)
	map_touch.panned.connect(map_view.pan)
	map_touch.zoomed.connect(map_view.zoom_at)
	top_bar.speed_picked.connect(set_speed)
	top_bar.menu_pressed.connect(open_menu)
	hint.skipped.connect(_selesai_petunjuk)
	line_hint.line_requested.connect(commands.select_line)
	line_hint.understood.connect(func(kind: LineHint.Kind) -> void: _ingat("saran_%d" % kind))
	start_screen.new_pressed.connect(_minta_baru)
	start_screen.continue_pressed.connect(func() -> void: _masuk(SaveStore.load_game(save_path)))
	resized.connect(arrange)
	show_start()


func _process(delta: float) -> void:
	_sejak_tepi += delta
	if _sejak_tepi > 0.5:
		_sejak_tepi = 0.0
		# Memutar HP ke sisi sebaliknya memindahkan poni tanpa mengubah ukuran layar.
		if SafeArea.current(size) != _tepi_aman:
			arrange()
	_atur_layar_menyala()
	if state == null:
		return
	# Kendaraan di peta ikut berhenti selama kartu terbuka.
	map_view.set_speed(0 if dialogs.visible else speed)
	if not dialogs.visible and state.result == GameState.Result.MAIN:
		var langkah: int = _jam.advance(delta, speed)
		if langkah > 0:
			_melangkah(langkah)
	_simpan.tick(delta, state)
	_lapor_simpan()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_ditinggalkan()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_ditinggalkan()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			go_back()


func start_new(benih: int) -> void:
	_masuk(Game.create(benih))
	_simpan.flush(state)
	_lapor_simpan()


func set_speed(baru: int) -> void:
	speed = baru
	_jam = Clock.new()
	map_view.set_speed(speed)
	top_bar.show_speed(speed)
	_perbarui_petunjuk()


## HP boleh meredup dan tidur selama waktu tidak berjalan.
func _atur_layar_menyala() -> void:
	var menyala: bool = state != null and speed > 0 and not dialogs.visible
	if menyala != keeps_screen_on:
		keeps_screen_on = menyala
		DisplayServer.screen_set_keep_on(menyala)


## Menampilkan state terbaru di semua bagian layar.
func refresh() -> void:
	map_view.refresh()
	top_bar.show_state(state)
	status_strip.show_state(state)
	commands.refresh()
	_umumkan_kejadian()
	_perbarui_saran()
	if state.result != GameState.Result.MAIN and not dialogs.visible:
		_akhir()


## Menjalankan satu perintah, lalu menampilkan akibatnya atau alasan penolakannya di dekat
## `titik`. Mengembalikan true jika berhasil.
func run_command(aksi: Callable, titik: Vector2) -> bool:
	var kas: int = state.cash
	var alasan: String = aksi.call()
	if alasan != "":
		refuse(alasan, titik)
		return false
	toast.visible = false
	forecast.mark()
	_simpan.request()
	refresh()
	top_bar.flash_cash(state.cash - kas)
	return true


func refuse(alasan: String, titik: Vector2) -> void:
	toast.show_near(alasan, titik - chrome.position, map_area(false), true)


## Bagian peta yang tidak tertutup, dalam koordinat layar atau bingkai.
func map_area(layar: bool = true) -> Rect2:
	var kiri: float = tool_bar.position.x + ToolBar.LEBAR + _TEPI
	var kanan: float = chrome.size.x - _TEPI
	if line_panel.visible or zone_panel.visible:
		kanan -= LinePanel.LEBAR + _TEPI
	var atas: float = _TEPI + TopBar.TINGGI + _TEPI
	var bawah: float = chrome.size.y - _TEPI
	if draft_bar.visible:
		bawah = draft_bar.position.y - _TEPI
	var hasil := Rect2(kiri, atas, kanan - kiri, bawah - atas)
	hasil.position += chrome.position if layar else Vector2.ZERO
	return hasil


## Menaruh semua bagian layar di dalam area aman.
func arrange() -> void:
	_tepi_aman = SafeArea.current(size)
	chrome.position = Vector2(_tepi_aman.x, _tepi_aman.y)
	chrome.size = size - chrome.position - Vector2(_tepi_aman.z, _tepi_aman.w)
	var luas: Vector2 = chrome.size
	var atas: float = _TEPI + TopBar.TINGGI + _TEPI
	top_bar.position = Vector2(_TEPI, _TEPI)
	top_bar.size = Vector2(luas.x - 2.0 * _TEPI, TopBar.TINGGI)
	tool_bar.position = Vector2(_TEPI, atas)
	var kiri: float = _TEPI + ToolBar.LEBAR + _TEPI
	draft_bar.size = Vector2(luas.x - kiri - _TEPI, 0.0)
	draft_bar.position = Vector2(kiri, luas.y - _TEPI - draft_bar.get_combined_minimum_size().y)
	for panel: Control in [line_panel, zone_panel]:
		panel.position = Vector2(luas.x - _TEPI - LinePanel.LEBAR, atas)
	var bebas: Rect2 = map_area(false)
	status_strip.position = bebas.position
	status_strip.size = Vector2(bebas.size.x, 0.0)
	layer_menu.position = Vector2(kiri, bebas.position.y)
	layer_menu.size = Vector2(bebas.size.x, bebas.size.y)
	toast.keep_inside(bebas)
	map_view.free_area = Rect2(chrome.position + Vector2(kiri, atas), Vector2(luas.x - kiri - _TEPI, luas.y - atas - _TEPI))
	if is_node_ready():
		_perbarui_petunjuk()
		_perbarui_saran()


func show_start() -> void:
	state = null
	set_speed(0)
	dialogs.close()
	chrome.visible = false
	map_touch.visible = false
	var tersimpan: GameState = SaveStore.load_game(save_path)
	var rusak: bool = tersimpan == null and FileAccess.file_exists(save_path)
	if tersimpan != null and tersimpan.result != GameState.Result.MAIN:
		tersimpan = null
	start_screen.open(tersimpan, rusak)


func open_menu() -> void:
	dialogs.open("Jeda", "", [
			["Lanjut bermain", Callable(), "Utama"],
			["Cara bermain", open_rules, ""],
			["Permainan baru", _minta_baru, ""],
			["Simpan dan ke layar awal", _simpan_dan_keluar, ""]], Callable(), true)


func open_rules() -> void:
	dialogs.open_content("Cara bermain", Rules.content(state), [["Kembali", open_menu, "Utama"]], open_menu)


## Tombol kembali Android: batalkan alat, tutup panel, lalu menu jeda.
func go_back() -> void:
	if dialogs.visible:
		dialogs.go_back()
	elif start_screen.visible:
		get_tree().quit()
	elif not commands.go_back():
		open_menu()


func _minta_baru() -> void:
	var mulai: Callable = func() -> void: start_new(randi())
	var lama: GameState = state if state != null else SaveStore.load_game(save_path)
	if lama == null or lama.result != GameState.Result.MAIN:
		mulai.call()
		return
	dialogs.open("Mulai kota baru?", "Permainan yang tersimpan (%s) akan diganti." % TopBar.date_text(lama.day), [
			["Kembali", Callable(), ""], ["Mulai baru", mulai, "Bahaya"]])


func _masuk(s: GameState) -> void:
	if s == null:
		show_start()
		return
	state = s
	_tahu_minus = false
	_tahu_macet = false
	# Simpanan bisa dibuat setelah perintah tetapi sebelum waktu berjalan.
	forecast.mark()
	_diketahui = s.events.map(func(e: GameState.Event) -> Array: return [e.kind, e.start_day])
	dialogs.close()
	start_screen.visible = false
	toast.visible = false
	chrome.visible = true
	map_touch.visible = true
	hint.visible = s.lines.is_empty() and not _teringat("selesai")
	line_hint.reset()
	for kind: LineHint.Kind in LineHint.Kind.values():
		if _teringat("saran_%d" % kind):
			line_hint.known[kind] = true
	map_view.point_at(PackedInt32Array())
	commands.reset()
	arrange()
	map_view.show_state(s)
	set_speed(0)
	refresh()


func _melangkah(langkah: int) -> void:
	@warning_ignore("integer_division")
	var bulan: int = state.day / Balance.DAYS_PER_MONTH
	var kas: bool = false
	var macet: bool = false
	for i: int in langkah:
		var minus: int = state.negative_days
		var lama: int = state.jam_days
		Game.step(state)
		line_hint.observe(state)
		forecast.step()
		kas = _perlu_diperingatkan(minus, state.negative_days, _tahu_minus)
		macet = _perlu_diperingatkan(lama, state.jam_days, _tahu_macet)
		if kas or macet:
			break
	_tahu_minus = _tahu_minus or kas
	_tahu_macet = _tahu_macet or macet
	@warning_ignore("integer_division")
	if state.day / Balance.DAYS_PER_MONTH != bulan:
		_simpan.request()
	refresh()
	if (kas or macet) and state.result == GameState.Result.MAIN:
		_peringatkan_kalah(kas, macet)


## Benar pada hitungan mundur pertama, lalu hanya jika hitungannya sampai _HARI_LAGI, supaya kas
## atau laju di sekitar batas tidak menghentikan waktu berulang kali.
static func _perlu_diperingatkan(lama: int, kini: int, tahu: bool) -> bool:
	return kini != lama and (kini == _HARI_LAGI or (kini == 1 and not tahu))


## Menghentikan waktu saat hitungan mundur kekalahan mulai, karena pada 4x sisanya hanya beberapa detik.
func _peringatkan_kalah(kas: bool, macet: bool) -> void:
	set_speed(0)
	var teks: Array[String] = Dialogs.countdown(state, kas, macet)
	dialogs.open(teks[0], teks[1], [["Mengerti", Callable(), "Utama"]])


func _ditinggalkan() -> void:
	if state == null:
		return
	set_speed(0)
	_simpan.flush_changes(state)
	_lapor_simpan()


## Memberi tahu sekali saat simpanan mulai gagal, bukan tiap percobaan.
func _lapor_simpan() -> void:
	if _simpan.failing and not _tahu_gagal:
		_peringatkan_simpan()
	_tahu_gagal = _simpan.failing


func _peringatkan_simpan() -> void:
	toast.show_near("Permainan tidak bisa disimpan. Periksa ruang HP.", Vector2(size.x / 2.0, 0), map_area(false), true)


## Keluar hanya jika tersimpan, karena layar awal membuang permainan yang sedang berjalan.
func _simpan_dan_keluar() -> void:
	if _simpan.flush(state):
		_tahu_gagal = false
		show_start()
		return
	_tahu_gagal = true
	_peringatkan_simpan()


func _akhir() -> void:
	set_speed(0)
	_simpan.flush(state)
	_lapor_simpan()
	var teks: Array[String] = Dialogs.ending(state)
	dialogs.open(teks[0], teks[1], [
			["Ke layar awal", show_start, ""], ["Permainan baru", _minta_baru, "Utama"]], show_start)


func _umumkan_kejadian() -> void:
	var kini: Array = []
	for e: GameState.Event in state.events:
		kini.append([e.kind, e.start_day])
		if _diketahui.has([e.kind, e.start_day]):
			continue
		var area: Rect2 = map_area(false)
		toast.show_near(StatusStrip.announcement(state, e), Vector2(area.get_center().x, area.position.y + 150.0), area, false)
	_diketahui = kini


func _perbarui_petunjuk() -> void:
	if not hint.visible or state == null:
		return
	var step: Hint.Step = Hint.step_of(state, commands.tool)
	map_view.point_at(Hint.zones_for(state, step))
	if step == Hint.Step.PUTAR and speed > 0:
		_selesai_petunjuk()
		return
	var area: Rect2 = map_area(false)
	var pojok := Vector2(area.end.x - Hint.LEBAR, area.position.y)
	var sasaran: Control = null
	match step:
		Hint.Step.PILIH_ALAT:
			sasaran = tool_bar.tool_button(GameState.Mode.ANGKOT)
			pojok = area.position
		Hint.Step.BUKA:
			sasaran = draft_bar.confirm_button()
			pojok.y = area.end.y - hint.bubble_height()
		Hint.Step.PUTAR:
			sasaran = top_bar.play_button()
			pojok.y = area.end.y - hint.bubble_height()
	hint.show_step(step, sasaran, pojok)


## Saran trayek hanya tampil saat peta kosong, di pojok yang tidak dipakai kontrol lain.
func _perbarui_saran() -> void:
	if state == null:
		return
	var luang: bool = not hint.visible and not line_panel.visible and not zone_panel.visible \
			and not draft_bar.visible and not layer_menu.open and state.result == GameState.Result.MAIN
	if not luang or not line_hint.pick(state):
		line_hint.visible = false
		return
	line_hint.position = map_area(false).end - line_hint.get_combined_minimum_size()
	if not line_hint.visible:
		Kit.fade_in(line_hint)


## Benar jika pemain sudah menyelesaikan atau menutup petunjuk ini, di permainan mana pun.
func _teringat(kunci: String) -> bool:
	var setelan := ConfigFile.new()
	return setelan.load(settings_path) == OK and setelan.get_value("petunjuk", kunci, false)


func _ingat(kunci: String) -> void:
	var setelan := ConfigFile.new()
	setelan.load(settings_path)
	setelan.set_value("petunjuk", kunci, true)
	setelan.save(settings_path)


func _selesai_petunjuk() -> void:
	hint.visible = false
	map_view.point_at(PackedInt32Array())
	_ingat("selesai")
