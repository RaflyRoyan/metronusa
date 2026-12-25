class_name MapOverlay extends Node2D
## Petak banjir dan lapisan data: kemacetan, permintaan, dan kepadatan halte.

enum Layer { MATI, KEMACETAN, PERMINTAAN, HALTE }

## Perlambatan (kali waktu normal) mulai tiap tingkat kemacetan.
const TINGKAT: Array[float] = [1.5, 2.5, 5.0]
## Arus terbesar yang digambar, supaya peta tetap terbaca.
const _ARUS := 45

var layer: Layer = Layer.MATI
var forecast := Forecast.new()
var _state: GameState


func show_state(s: GameState) -> void:
	_state = s
	queue_redraw()


func set_layer(baru: Layer) -> void:
	layer = baru
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	_banjir()
	match layer:
		Layer.KEMACETAN:
			_kemacetan()
		Layer.PERMINTAAN:
			_permintaan()
		Layer.HALTE:
			_kepadatan()


func _banjir() -> void:
	for e: GameState.Event in _state.events:
		if e.kind != GameState.EventKind.BANJIR or not e.berlaku(_state.day):
			continue
		for tile: int in e.tiles:
			var kotak := Rect2(MapGeometry.center(tile) - Vector2(17, 17), Vector2(34, 34))
			draw_rect(kotak, Color("3f86a3"))
		for tile: int in e.tiles:
			var p: Vector2 = MapGeometry.center(tile)
			for y: float in [-6.0, 6.0]:
				draw_polyline(PackedVector2Array([p + Vector2(-11, y), p + Vector2(-5.5, y - 5), p + Vector2(0, y),
						p + Vector2(5.5, y - 5), p + Vector2(11, y)]), Color.WHITE, 2.5, true)


## Makin parah makin gelap dan makin tebal, dan yang terparah diberi silang.
func _kemacetan() -> void:
	var n: int = Balance.MAP_SIZE
	var tingkat := PackedInt32Array()
	tingkat.resize(n * n)
	for tile: int in n * n:
		if _state.road[tile] == 0 or Roads.is_closed(_state, tile):
			continue
		var lambat: float = Roads.tile_minutes(_state, tile, Roads.MOTOR) / Balance.MOTOR_MINUTES
		for i: int in TINGKAT.size():
			if lambat >= TINGKAT[i]:
				tingkat[tile] = i + 1
	for level: int in range(1, TINGKAT.size() + 1):
		var tebal: float = 6.0 + 5.0 * level
		for tile: int in n * n:
			if tingkat[tile] < level:
				continue
			var p: Vector2 = MapGeometry.center(tile)
			for arah: int in [1, n]:
				var lain: int = tile + arah
				if lain < n * n and (arah == n or lain % n > 0) and tingkat[lain] >= level:
					draw_line(p, MapGeometry.center(lain), UiTheme.MACET[level - 1], tebal)
			draw_rect(Rect2(p - Vector2.ONE * tebal / 2.0, Vector2.ONE * tebal), UiTheme.MACET[level - 1])
	for tile: int in n * n:
		if tingkat[tile] == TINGKAT.size():
			var p: Vector2 = MapGeometry.center(tile)
			draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Color.WHITE, 2.5, true)
			draw_line(p + Vector2(5, -5), p + Vector2(-5, 5), Color.WHITE, 2.5, true)


## Arus rumah ke tujuan. Utuh berarti sudah terhubung angkutan umum, putus-putus berarti belum.
func _permintaan() -> void:
	var arus: Array[GameState.Group] = forecast.groups(_state).duplicate()
	arus.sort_custom(func(a: GameState.Group, b: GameState.Group) -> bool: return a.trips > b.trips)
	arus.resize(mini(arus.size(), _ARUS))
	if arus.is_empty():
		return
	var terbesar: float = maxf(1.0, arus[0].trips)
	for g: GameState.Group in arus:
		var a: Vector2 = MapGeometry.center(_state.zones[g.from].tile)
		var b: Vector2 = MapGeometry.center(_state.zones[g.to].tile)
		var puncak: Vector2 = (a + b) / 2.0 + (b - a).orthogonal() * 0.18
		var tebal: float = lerpf(1.5, 9.0, g.trips / terbesar)
		var titik := PackedVector2Array()
		for i: int in 17:
			var t: float = i / 16.0
			titik.append(a.lerp(puncak, t).lerp(puncak.lerp(b, t), t))
		if g.transit_cost >= 0.0:
			draw_polyline(titik, Color(UiTheme.TERSAMBUNG, 0.75), tebal, true)
		else:
			for i: int in range(0, 16, 2):
				draw_line(titik[i], titik[i + 1], Color(UiTheme.BELUM_TERSAMBUNG, 0.75), tebal, true)


func _kepadatan() -> void:
	var beban: Dictionary[int, StopLoad.Beban] = StopLoad.count(_state)
	var terbesar: float = 1.0
	for b: StopLoad.Beban in beban.values():
		terbesar = maxf(terbesar, b.orang)
	for tile: int in beban:
		var b: StopLoad.Beban = beban[tile]
		var p: Vector2 = MapGeometry.center(tile)
		var jari: float = 8.0 + 30.0 * sqrt(b.orang / terbesar)
		var warna: Color = UiTheme.MACET[2] if b.penuh else UiTheme.TERSAMBUNG
		draw_circle(p, jari, Color(warna, 0.55), true, -1.0, true)
		draw_circle(p, jari, warna, false, 3.0, true)
		if b.penuh:
			draw_line(p + Vector2(0, -8), p + Vector2(0, 2), Color.WHITE, 4.0)
			draw_circle(p + Vector2(0, 8), 2.5, Color.WHITE)
