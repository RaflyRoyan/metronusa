class_name MapGround extends Node2D
## Tanah, sawah, sungai, dan laut. Digambar sekali saja per permainan.

const _T := MapGeometry.TILE
## Tanah digambar jauh melewati kota, supaya tepi layar tidak pernah kosong.
const _LUAR := 40

var _low: PackedByteArray


func show_state(s: GameState) -> void:
	_low = s.low
	queue_redraw()


func _draw() -> void:
	if _low.is_empty():
		return
	var n: int = Balance.MAP_SIZE
	draw_rect(Rect2(-_LUAR * _T, -_LUAR * _T, (n + 2 * _LUAR) * _T, (n + 2 * _LUAR) * _T), UiTheme.TANAH)
	_sawah(n)
	_sungai(n)
	_laut(n)


## Petak sawah berpematang di luar kota.
func _sawah(n: int) -> void:
	for y: int in range(-_LUAR, n + 2, 4):
		for x: int in range(-_LUAR, n + _LUAR, 5):
			if (x > -5 and x < n and y > -4) or acak(x, y) > 0.62:
				continue
			var asal := Vector2(x, y) * _T + Vector2(acak(y, x), acak(x + 9, y)) * _T
			var kotak := Rect2(asal, Vector2(4.4, 3.4) * _T)
			# Semuanya kotak, supaya kartu grafis menggambarnya sekali jalan.
			draw_rect(kotak, UiTheme.SAWAH)
			for i: int in range(1, 4):
				var tepi: float = kotak.position.y + kotak.size.y * i / 4.0
				draw_rect(Rect2(kotak.position.x, tepi - 1.5, kotak.size.x, 3.0), UiTheme.TANAH)


## Dataran rendah yang bisa banjir terlihat sedikit lebih basah, lalu sungainya mengalir di tengah.
func _sungai(n: int) -> void:
	var basah: StyleBoxFlat = UiTheme.box(UiTheme.DATARAN_RENDAH, 14)
	for daerah: Rect2i in CityMap.SUNGAI:
		draw_style_box(basah, Rect2(Vector2(daerah.position) * _T, Vector2(daerah.size) * _T).grow(9.0))
	var alur := Curve2D.new()
	var titik: Array[Vector2] = [Vector2(-_LUAR, CityMap.SUNGAI[0].get_center().y)]
	for daerah: Rect2i in CityMap.SUNGAI:
		titik.append(Vector2(daerah.position) + Vector2(daerah.size) / 2.0)
	titik.append(Vector2(titik[titik.size() - 1].x + 0.5, n + 3.0))
	for i: int in titik.size():
		var arah := Vector2.ZERO
		if i > 0 and i < titik.size() - 1:
			arah = (titik[i + 1] - titik[i - 1]).limit_length(6.0) * _T / 6.0
		alur.add_point(titik[i] * _T, -arah, arah)
	var garis: PackedVector2Array = alur.get_baked_points()
	draw_polyline(garis, UiTheme.TEPI_AIR, 66.0, true)
	draw_polyline(garis, UiTheme.AIR, 56.0, true)


## Laut di selatan, tempat sungai bermuara.
func _laut(n: int) -> void:
	for lapis: int in 2:
		var pantai := PackedVector2Array()
		for x: int in range(-_LUAR, n + _LUAR + 1, 2):
			pantai.append(Vector2(x * _T, (n + 1.0) * _T + 9.0 * sin(x * 0.55) + 6.0 * sin(x * 0.21) + lapis * 7.0))
		pantai.append(Vector2((n + _LUAR) * _T, (n + _LUAR) * _T))
		pantai.append(Vector2(-_LUAR * _T, (n + _LUAR) * _T))
		draw_colored_polygon(pantai, UiTheme.TEPI_AIR if lapis == 0 else UiTheme.AIR)
	for baris: int in 5:
		for x: int in range(-_LUAR, n + _LUAR, 7):
			var titik := Vector2(x + baris * 2.3, n + 2.6 + baris * 1.4) * _T
			draw_polyline(PackedVector2Array([titik, titik + Vector2(9, -5), titik + Vector2(18, 0),
					titik + Vector2(27, -5), titik + Vector2(36, 0)]), Color("c8e0e6"), 2.5)


## Angka tetap 0 sampai 1 untuk hiasan, tanpa menyentuh pengacak permainan.
static func acak(x: int, y: int) -> float:
	return absi(hash(Vector2i(x, y))) % 1000 / 1000.0
