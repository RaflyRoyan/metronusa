class_name MapLines extends Node2D
## Trayek, halte, dan rancangan yang sedang digambar. Digambar ulang hanya saat berubah.

## Diurutkan sesuai GameState.Mode.
const _LEBAR: Array[float] = [8.0, 10.5, 13.0]

var selected: int = 0

var _lines: Array[GameState.Line] = []
var _garis: Dictionary[int, PackedVector2Array] = {}
## Geseran tiap trayek, supaya kendaraan mengikuti garisnya.
var offsets: Dictionary[int, Vector2] = {}
var _mati: Dictionary[int, bool] = {}
var _tool: LineTool


func show_state(s: GameState) -> void:
	_lines = s.lines.duplicate()
	offsets = MapGeometry.offsets(_lines)
	_garis.clear()
	_mati.clear()
	for line: GameState.Line in _lines:
		_garis[line.id] = MapGeometry.polyline(line.path, offsets[line.id])
		_mati[line.id] = not Transit.is_running(s, line)
	queue_redraw()


func select(id: int) -> void:
	selected = id
	queue_redraw()


## Rancangan yang sedang digambar, atau null.
func show_draft(alat: LineTool) -> void:
	_tool = alat
	queue_redraw()


func offset(id: int) -> Vector2:
	return offsets.get(id, Vector2.ZERO)


## Id trayek dalam jarak `batas` dari titik dunia, dari yang terdekat.
func near(titik: Vector2, batas: float) -> PackedInt32Array:
	var jarak: Array[Vector2] = []
	for id: int in _garis:
		var jauh: float = MapGeometry.distance_to(titik, _garis[id])
		if jauh <= batas:
			jarak.append(Vector2(jauh, id))
	jarak.sort()
	var hasil := PackedInt32Array()
	for data: Vector2 in jarak:
		hasil.append(int(data.y))
	return hasil


func _draw() -> void:
	var menggambar: bool = _tool != null
	for line: GameState.Line in _lines:
		if line.id == selected or (menggambar and _tool.line_id == line.id):
			continue
		_trayek(line, 0.35 if menggambar or selected > 0 else 1.0)
	_halte(menggambar)
	for line: GameState.Line in _lines:
		if line.id == selected and not menggambar:
			_trayek(line, 1.0)
			for tile: int in line.stops:
				_titik(MapGeometry.center(tile) + offset(line.id), 10.0, UiTheme.line_color(line))
	if menggambar:
		_rancangan()


func _trayek(line: GameState.Line, alpha: float) -> void:
	var garis: PackedVector2Array = _garis[line.id]
	var lebar: float = _LEBAR[line.mode] + (3.0 if line.id == selected else 0.0)
	var warna := Color(UiTheme.line_color(line), alpha)
	draw_polyline(garis, Color(1, 1, 1, alpha), lebar + 5.0, true)
	if _mati[line.id]:
		# Trayek yang tidak jalan tampak sebagai garis kosong.
		draw_polyline(garis, warna, lebar, true)
		draw_polyline(garis, Color(1, 1, 1, alpha), lebar - 4.0, true)
		return
	draw_polyline(garis, warna, lebar, true)
	if line.mode == GameState.Mode.KERETA:
		for i: int in range(1, line.path.size()):
			var a: Vector2 = MapGeometry.center(line.path[i - 1]) + offset(line.id)
			var b: Vector2 = MapGeometry.center(line.path[i]) + offset(line.id)
			draw_line(a.lerp(b, 0.3), a.lerp(b, 0.7), Color(1, 1, 1, alpha), 4.5)


## Halte bersama digambar sebagai kapsul putih melintasi semua trayeknya.
func _halte(redup: bool) -> void:
	var petak: Dictionary[int, Array] = {}
	for line: GameState.Line in _lines:
		if redup and _tool.line_id == line.id:
			continue
		for tile: int in line.stops:
			petak.get_or_add(tile, []).append(line)
	var alpha: float = 0.45 if redup or selected > 0 else 1.0
	for tile: int in petak:
		var daftar: Array = petak[tile]
		var awal: Vector2 = offset(daftar[0].id)
		var akhir: Vector2 = awal
		for line: GameState.Line in daftar:
			awal = awal.min(offset(line.id))
			akhir = akhir.max(offset(line.id))
		var pusat: Vector2 = MapGeometry.center(tile)
		var warna: Color = UiTheme.line_color(daftar[0]) if daftar.size() == 1 else UiTheme.TINTA
		if awal.is_equal_approx(akhir):
			_titik(pusat + awal, 8.5 if daftar.size() == 1 else 10.0, warna, alpha)
			continue
		for lapis: int in 2:
			var jari: float = 10.0 - lapis * 3.0
			var isi := Color(Color.WHITE if lapis == 1 else warna, alpha)
			draw_line(pusat + awal, pusat + akhir, isi, jari * 2.0, true)
			draw_circle(pusat + awal, jari, isi, true, -1.0, true)
			draw_circle(pusat + akhir, jari, isi, true, -1.0, true)


func _titik(titik: Vector2, jari: float, warna: Color, alpha: float = 1.0) -> void:
	draw_circle(titik, jari, Color(warna, alpha), true, -1.0, true)
	draw_circle(titik, jari - 3.2, Color(1, 1, 1, alpha), true, -1.0, true)


func _rancangan() -> void:
	if _tool.stops.is_empty():
		return
	var warna: Color = UiTheme.TINTA
	if _tool.line_id > 0:
		warna = UiTheme.id_color(_tool.line_id)
	if _tool.path.size() >= 2:
		var garis: PackedVector2Array = MapGeometry.polyline(_tool.path)
		draw_polyline(garis, Color.WHITE, 21.0, true)
		draw_polyline(garis, warna, 13.0, true)
	for i: int in _tool.stops.size():
		var titik: Vector2 = MapGeometry.center(_tool.stops[i])
		_titik(titik, 16.0 if i == _tool.stops.size() - 1 else 12.0, warna)
