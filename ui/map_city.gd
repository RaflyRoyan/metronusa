class_name MapCity extends Node2D
## Bangunan, jalan, dan jalur khusus bus. Digambar ulang saat kota tumbuh atau jalur berubah.

const _T := MapGeometry.TILE
const LEBAR_JALAN := 19.0
const _TEPI := 4.0

var _state: GameState


func show_state(s: GameState) -> void:
	_state = s
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	_bangunan()
	var ruas: Array[Rect2] = _ruas_jalan()
	for kotak: Rect2 in ruas:
		draw_rect(kotak.grow(_TEPI), UiTheme.TEPI_JALAN)
	for kotak: Rect2 in ruas:
		draw_rect(kotak, UiTheme.JALAN)
	_jalur_khusus()


## Deretan petak jalan yang bersambung digabung menjadi satu kotak panjang.
func _ruas_jalan() -> Array[Rect2]:
	var n: int = Balance.MAP_SIZE
	var hasil: Array[Rect2] = []
	for tegak: bool in [false, true]:
		for a: int in n:
			var awal: int = -1
			for b: int in n + 1:
				var tile: int = b * n + a if tegak else a * n + b
				var jalan: bool = b < n and _state.road[tile] == 1
				if jalan and awal < 0:
					awal = b
				elif not jalan and awal >= 0:
					if b - awal > 1:
						var dari := Vector2(a, awal) if tegak else Vector2(awal, a)
						var ke := Vector2(a, b - 1) if tegak else Vector2(b - 1, a)
						var kotak := Rect2((dari + Vector2(0.5, 0.5)) * _T, (ke - dari) * _T)
						hasil.append(kotak.grow(LEBAR_JALAN / 2.0))
					awal = -1
	return hasil


func _bangunan() -> void:
	var n: int = Balance.MAP_SIZE
	var ukuran_awal: float = 0.0
	var ukuran: float = 0.0
	for z: GameState.Zone in _state.zones:
		ukuran_awal += Balance.ZONE_SIZE[z.kind]
		ukuran += z.size
	var tumbuh: float = clampf(ukuran / maxf(1.0, ukuran_awal), 0.5, 2.0)
	var pohon := PackedVector2Array()
	for tile: int in n * n:
		if _state.road[tile] == 1 or _state.low[tile] == 1:
			continue
		var zona: GameState.Zone = _zona_dekat(tile)
		var padat: float = 0.9 if zona != null else 0.42
		var warna := Color("d5dac9")
		if zona != null:
			warna = UiTheme.TANAH.lerp(UiTheme.ZONA[zona.kind], 0.26)
		var pojok := Vector2(tile % n, floorf(tile / float(n))) * _T
		var acak: float = MapGround.acak(tile, 3)
		if acak > padat * tumbuh:
			# Sebagian lahan kosong menjadi pohon.
			if acak > 0.8:
				pohon.append(pojok + Vector2(10, 12))
				pohon.append(pojok + Vector2(21, 20))
			continue
		if MapGround.acak(tile, 5) < 0.45:
			draw_rect(Rect2(pojok + Vector2(4, 6), Vector2(24, 20)), warna)
		else:
			var belah: float = 9.0 + 6.0 * MapGround.acak(tile, 7)
			draw_rect(Rect2(pojok + Vector2(4, 4), Vector2(belah, 24)), warna)
			draw_rect(Rect2(pojok + Vector2(belah + 7.0, 4), Vector2(21.0 - belah, 15)), warna)
	_pohon(pohon)


## Semua pohon dalam satu jaring segitiga, karena ratusan lingkaran terpisah berat di HP murah.
func _pohon(pusat: PackedVector2Array) -> void:
	const SISI := 10
	if pusat.is_empty():
		return
	var titik := PackedVector2Array()
	var urutan := PackedInt32Array()
	for p: Vector2 in pusat:
		var awal: int = titik.size()
		for i: int in SISI:
			titik.append(p + Vector2.from_angle(TAU * i / SISI) * 5.5)
		for i: int in range(1, SISI - 1):
			urutan.append_array([awal, awal + i, awal + i + 1])
	RenderingServer.canvas_item_add_triangle_array(
			get_canvas_item(), urutan, titik, PackedColorArray([Color("c0d2ac")]))


func _zona_dekat(tile: int) -> GameState.Zone:
	for z: GameState.Zone in _state.zones:
		if Transit.distance(z.tile, tile) <= 2:
			return z
	return null


## Jalur khusus: pita merah bata dengan panah, seperti jalur bus kota.
func _jalur_khusus() -> void:
	var n: int = Balance.MAP_SIZE
	for tile: int in _state.bus_lane.size():
		if _state.bus_lane[tile] == 0:
			continue
		var pusat: Vector2 = MapGeometry.center(tile)
		for geser: int in [1, n]:
			var lain: int = tile + geser
			if lain >= n * n or (geser == 1 and lain % n == 0) or _state.bus_lane[lain] == 0:
				continue
			draw_line(pusat, MapGeometry.center(lain), Color("c98d7b"), LEBAR_JALAN - 2.0)
		draw_rect(Rect2(pusat - Vector2.ONE * (LEBAR_JALAN - 2.0) / 2.0, Vector2.ONE * (LEBAR_JALAN - 2.0)),
				Color("c98d7b"))
	for tile: int in _state.bus_lane.size():
		if _state.bus_lane[tile] == 1:
			var pusat: Vector2 = MapGeometry.center(tile)
			draw_colored_polygon(PackedVector2Array([pusat + Vector2(0, -4.5), pusat + Vector2(4.5, 0),
					pusat + Vector2(0, 4.5), pusat + Vector2(-4.5, 0)]), Color.WHITE)
