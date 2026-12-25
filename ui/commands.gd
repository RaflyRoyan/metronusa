class_name Commands extends Node
## Tindakan pemain: alat gambar, pilihan di peta, dan perintah trayek. Semua perubahan
## permainan lewat Lines, lalu hasilnya dilaporkan ke Main.

var main: Main
var tool := LineTool.new()

var _trayek: int = 0
var _zona: int = -1
var _layer: MapOverlay.Layer = MapOverlay.Layer.MATI


func setup(pemilik: Main) -> void:
	main = pemilik
	main.map_touch.tapped.connect(tap)
	main.tool_bar.tool_picked.connect(pick_tool)
	main.tool_bar.layers_pressed.connect(toggle_layers)
	main.layer_menu.layer_picked.connect(set_layer)
	main.draft_bar.confirm_pressed.connect(confirm)
	main.draft_bar.undo_pressed.connect(undo)
	main.draft_bar.cancel_pressed.connect(cancel_tool)
	main.line_panel.fleet_changed.connect(change_fleet)
	main.line_panel.fare_changed.connect(change_fare)
	main.line_panel.edit_pressed.connect(edit_stops)
	main.line_panel.remove_pressed.connect(ask_remove)
	main.line_panel.closed.connect(clear_selection)
	main.zone_panel.closed.connect(clear_selection)


## Melepas semua alat, pilihan, dan lapisan untuk permainan baru.
func reset() -> void:
	tool.cancel()
	_trayek = 0
	_zona = -1
	set_layer(MapOverlay.Layer.MATI)


## Menekan alat yang sedang aktif berarti membatalkannya.
func pick_tool(mode: int) -> void:
	var sama: bool = tool.mode == mode and tool.line_id == 0
	clear_selection()
	main.layer_menu.toggle(false)
	if sama:
		cancel_tool()
		return
	tool.start(mode)
	_tampilkan()


func tap(titik: Vector2) -> void:
	main.layer_menu.toggle(false)
	if tool.mode != LineTool.NONE:
		tap_tile(main.map_view.tile_at(titik), titik)
		return
	main.map_view.ripple(titik, true)
	var zona: int = main.map_view.zone_at(titik, 0.0)
	var dekat: PackedInt32Array = main.map_view.lines_at(titik)
	if zona < 0 and not dekat.is_empty():
		# Ketukan berulang di trayek yang bertumpuk berpindah ke trayek berikutnya.
		select_line(dekat[(dekat.find(_trayek) + 1) % dekat.size()])
		return
	if zona < 0:
		zona = main.map_view.zone_at(titik, 26.0)
	if zona >= 0:
		select_zone(zona)
	else:
		clear_selection()


## Menambah halte pada alat yang aktif. `titik` adalah letak sentuhan di layar.
func tap_tile(tile: int, titik: Vector2 = Vector2.INF) -> void:
	var letak: Vector2 = titik if titik.is_finite() else main.map_view.screen_of(tile)
	var diterima: bool = tool.tap(main.state, tile)
	main.map_view.ripple(letak, diterima)
	if not diterima:
		main.refuse(tool.reason, letak)
	_tampilkan()


func undo() -> void:
	tool.undo()
	_tampilkan()


func cancel_tool() -> void:
	tool.cancel()
	_tampilkan()


func confirm() -> void:
	var s: GameState = main.state
	if tool.mode == LineTool.NONE:
		return
	var memicu: bool = tool.mode != LineTool.JALUR and tool.stops.size() >= 2 and tool.cost <= s.cash \
			and not Events.is_active(s, GameState.EventKind.DEMO) and Events.triggers_demo(s, tool.mode, tool.stops)
	if not memicu:
		_jalankan_alat()
		return
	main.dialogs.open("Sopir angkot akan berdemo",
			"Trayek ini mengambil penumpang angkot. Semua angkot berhenti %d hari." % Balance.DEMO_DAYS,
			[["Kembali", Callable(), ""],
			["Tetap buka" if tool.line_id == 0 else "Tetap simpan", _jalankan_alat, "Utama"]])


func selected_line() -> GameState.Line:
	return Lines.find(main.state, _trayek) if main.state != null else null


func select_line(id: int) -> void:
	tool.cancel()
	_trayek = id
	_zona = -1
	_tampilkan()
	main.map_view.reveal(selected_line().path, main.map_area())


func select_zone(id: int) -> void:
	tool.cancel()
	_trayek = 0
	_zona = id
	_tampilkan()
	main.map_view.reveal(PackedInt32Array([main.state.zones[id].tile]), main.map_area())


func clear_selection() -> void:
	_trayek = 0
	_zona = -1
	_tampilkan()
	main.map_view.restore()


func change_fleet(tambah: int) -> void:
	var line: GameState.Line = selected_line()
	if line != null:
		_perintah(Lines.set_fleet.bind(main.state, line.id, line.fleet + tambah), 150.0)


func change_fare(tambah: int) -> void:
	var line: GameState.Line = selected_line()
	if line != null:
		_perintah(Lines.set_fare.bind(main.state, line.id, line.fare + tambah), 260.0)


func edit_stops() -> void:
	var line: GameState.Line = selected_line()
	if line == null:
		return
	clear_selection()
	tool.edit(main.state, line)
	_tampilkan()


func ask_remove() -> void:
	var line: GameState.Line = selected_line()
	if line == null:
		return
	var isi: String = "%d kendaraan dijual %s. Biaya halte%s tidak kembali." % [line.fleet,
			Rupiah.short(Lines.refund(line.mode, line.fleet)),
			" dan rel" if line.mode == GameState.Mode.KERETA else ""]
	if line.mode == GameState.Mode.ANGKOT:
		isi += " Sopir akan berdemo: semua angkot berhenti %d hari." % Balance.DEMO_DAYS
	main.dialogs.open("Hapus %s?" % UiTheme.line_name(line), isi, [
			["Kembali", Callable(), ""],
			["Hapus trayek", _hapus.bind(line.id), "Bahaya"]])


func toggle_layers() -> void:
	main.layer_menu.toggle(not main.layer_menu.open)
	_tampilkan()


func set_layer(layer: MapOverlay.Layer) -> void:
	_layer = layer if layer != _layer else MapOverlay.Layer.MATI
	main.map_view.set_layer(_layer)
	main.layer_menu.show_layer(_layer)
	_tampilkan()


## Menutup satu hal yang terbuka. Mengembalikan false jika tidak ada.
func go_back() -> bool:
	if tool.mode != LineTool.NONE:
		cancel_tool()
	elif main.layer_menu.open:
		toggle_layers()
	elif _trayek > 0 or _zona >= 0:
		clear_selection()
	else:
		return false
	return true


## Memperbarui isi panel setelah simulasi melangkah.
func refresh() -> void:
	var line: GameState.Line = selected_line()
	if line != null:
		main.line_panel.show_line(main.state, line)
	elif _zona >= 0:
		main.zone_panel.show_zone(main.state, _zona, main.forecast.groups(main.state))
	if tool.mode != LineTool.NONE:
		main.draft_bar.show_tool(main.state, tool)


func _jalankan_alat() -> void:
	var id: int = tool.line_id
	var baru: bool = tool.mode != LineTool.JALUR and id == 0
	var titik: Vector2 = main.draft_bar.confirm_button().get_global_rect().position + Vector2(110, 0)
	if not main.run_command(func() -> String: return tool.confirm(main.state), titik):
		return
	if baru:
		id = main.state.lines[main.state.lines.size() - 1].id
	if id > 0:
		select_line(id)
	else:
		_tampilkan()


func _hapus(id: int) -> void:
	if main.run_command(Lines.remove.bind(main.state, id), Vector2(main.size.x / 2.0, 300.0)):
		clear_selection()


## Perintah dari panel trayek. `y` adalah tinggi barisnya di panel, untuk letak pesan.
func _perintah(aksi: Callable, y: float) -> void:
	main.run_command(aksi, main.line_panel.global_position + Vector2(-10.0, y))
	refresh()


func _tampilkan() -> void:
	if main.state == null:
		return
	var menggambar: bool = tool.mode != LineTool.NONE
	_ubah_terlihat(main.draft_bar, menggambar)
	_ubah_terlihat(main.line_panel, selected_line() != null)
	_ubah_terlihat(main.zone_panel, _zona >= 0)
	main.tool_bar.show_active(tool.mode if tool.line_id == 0 else LineTool.NONE,
			main.layer_menu.open or _layer != MapOverlay.Layer.MATI)
	main.map_view.select(_trayek, _zona)
	main.map_view.show_draft(tool if menggambar else null)
	refresh()
	main.arrange()


func _ubah_terlihat(kontrol: Control, terlihat: bool) -> void:
	if terlihat and not kontrol.visible:
		Kit.fade_in(kontrol)
	elif not terlihat:
		kontrol.visible = false
