class_name MapMarkers extends Control
## Ikon zona, kode trayek, dan tanda sentuhan. Ukurannya tetap di layar, jadi digambar ulang
## hanya saat kamera atau isinya berubah.

const _LAMA_RIAK := 0.35

var view: MapView
var selected_zone: int = -1

var _state: GameState
var _riak: Array[Dictionary] = []
## Zona yang ditunjuk petunjuk pemula.
var _tunjuk: PackedInt32Array
var _denyut: float
var _huruf: Font = UiTheme.font(800)


func show_state(s: GameState) -> void:
	_state = s
	queue_redraw()


func select(zone: int) -> void:
	selected_zone = zone
	queue_redraw()


func point_at(zones: PackedInt32Array) -> void:
	if _tunjuk != zones:
		_tunjuk = zones
		queue_redraw()


## Cincin singkat di tempat sentuhan. Ditolak ditandai silang.
func ripple(titik: Vector2, diterima: bool) -> void:
	_riak.append({"titik": titik, "umur": 0.0, "diterima": diterima})
	queue_redraw()


func radius(z: GameState.Zone) -> float:
	var besar: float = sqrt(z.size / Balance.ZONE_SIZE[z.kind])
	return clampf(view.zoom * 20.0, 15.0, 30.0) * clampf(besar, 1.0, 1.35)


func _process(delta: float) -> void:
	if _riak.is_empty() and _tunjuk.is_empty():
		return
	_denyut += delta
	for r: Dictionary in _riak:
		r.umur += delta
	_riak = _riak.filter(func(r: Dictionary) -> bool: return r.umur < _LAMA_RIAK)
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	for z: GameState.Zone in _state.zones:
		_zona(z)
	for line: GameState.Line in _state.lines:
		_kode(line)
	for e: GameState.Event in _state.events:
		if e.kind == GameState.EventKind.KONSER and e.berlaku(_state.day):
			var z: GameState.Zone = _state.zones[e.zone]
			var titik: Vector2 = view.screen_of(z.tile) + Vector2(radius(z), -radius(z)) * 0.9
			draw_circle(titik, 17.0, Color.WHITE, true, -1.0, true)
			draw_circle(titik, 15.0, UiTheme.TRAYEK[6], true, -1.0, true)
			_ikon(UiTheme.KEJADIAN_IKON[GameState.EventKind.KONSER], titik, 20.0)
	for r: Dictionary in _riak:
		_gambar_riak(r)


## Bentuk papan membedakan jenis zona: rumah bulat, kantor persegi, pasar belah ketupat,
## sekolah segi enam.
func _zona(z: GameState.Zone) -> void:
	var titik: Vector2 = view.screen_of(z.tile)
	var jari: float = radius(z)
	if not get_rect().grow(jari * 2.0).has_point(titik):
		return
	if _tunjuk.has(z.id):
		var besar: float = jari + 9.0 + 5.0 * sin(_denyut * 5.0)
		draw_circle(titik, besar, UiTheme.TINTA, false, 4.0, true)
	if z.id == selected_zone:
		_papan(z.kind, titik, jari + 8.0, UiTheme.TINTA)
	_papan(z.kind, titik, jari + 3.0, Color.WHITE)
	_papan(z.kind, titik, jari, UiTheme.ZONA[z.kind])
	_ikon(UiTheme.ZONA_IKON[z.kind], titik, jari * 1.2)


func _papan(kind: GameState.ZoneKind, titik: Vector2, jari: float, warna: Color) -> void:
	match kind:
		GameState.ZoneKind.RUMAH:
			draw_circle(titik, jari, warna, true, -1.0, true)
		GameState.ZoneKind.KANTOR:
			draw_style_box(UiTheme.box(warna, 5), Rect2(titik - Vector2.ONE * jari * 0.92, Vector2.ONE * jari * 1.84))
		GameState.ZoneKind.PASAR:
			_segi(titik, jari * 1.25, 4, warna)
		GameState.ZoneKind.SEKOLAH:
			_segi(titik, jari * 1.12, 6, warna)


func _segi(titik: Vector2, jari: float, sisi: int, warna: Color) -> void:
	var sudut := PackedVector2Array()
	for i: int in sisi:
		sudut.append(titik + Vector2.UP.rotated(TAU * i / sisi) * jari)
	draw_colored_polygon(sudut, warna)
	sudut.append(sudut[0])
	draw_polyline(sudut, warna, 1.5, true)


## Tempat kode trayek: di bawah halte awalnya, atau di atas jika di bawah ada zona. Digeser
## supaya dua trayek dari halte yang sama tidak menumpuk.
func code_rect(line: GameState.Line) -> Rect2:
	var urutan: int = 0
	for lain: GameState.Line in _state.lines:
		if lain.id < line.id and lain.stops[0] == line.stops[0]:
			urutan += 1
	var lebar: float = _huruf.get_string_size(
			UiTheme.line_code(line), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0
	var halte: Vector2 = view.screen_of(line.stops[0])
	var bawah := Rect2(halte + Vector2(-lebar / 2.0, 12.0 + urutan * 28.0), Vector2(lebar, 26.0))
	for z: GameState.Zone in _state.zones:
		if bawah.grow(radius(z) * 0.5).has_point(view.screen_of(z.tile)):
			return Rect2(bawah.position - Vector2(0, 50.0 + urutan * 56.0), bawah.size)
	return bawah


func _kode(line: GameState.Line) -> void:
	var teks: String = UiTheme.line_code(line)
	var kotak: Rect2 = code_rect(line)
	draw_style_box(UiTheme.box(Color.WHITE, 9), kotak.grow(2.0))
	draw_style_box(UiTheme.box(UiTheme.line_color(line), 7), kotak)
	draw_string(_huruf, kotak.position + Vector2(7.0, 20.0), teks, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


func _ikon(gambar: Texture2D, titik: Vector2, sisi: float) -> void:
	draw_texture_rect(gambar, Rect2(titik - Vector2.ONE * sisi / 2.0, Vector2.ONE * sisi), false)


func _gambar_riak(r: Dictionary) -> void:
	var t: float = r.umur / _LAMA_RIAK
	if r.diterima:
		draw_circle(r.titik, lerpf(14.0, 40.0, t), Color(UiTheme.TINTA, 0.7 * (1.0 - t)), false, 5.0, true)
		return
	var warna := Color(UiTheme.BAHAYA, 1.0 - t * t)
	for arah: Vector2 in [Vector2(13, 13), Vector2(13, -13)]:
		draw_line(r.titik - arah, r.titik + arah, Color(1, 1, 1, warna.a), 11.0, true)
		draw_line(r.titik - arah, r.titik + arah, warna, 6.0, true)
