class_name MapGeometry extends RefCounted
## Letak petak dan bentuk garis trayek dalam koordinat dunia peta.

const TILE := 32.0
const SIZE := TILE * Balance.MAP_SIZE
## Jarak antartrayek yang berbagi jalan.
const LANE := 10.0
const _LAJUR: Array[float] = [0.0, 1.0, -1.0, 2.0, -2.0]


static func center(tile: int) -> Vector2:
	return Vector2(tile % Balance.MAP_SIZE + 0.5, floorf(tile / float(Balance.MAP_SIZE)) + 0.5) * TILE


## Petak di titik dunia ini, atau -1 di luar kota.
static func tile_at(titik: Vector2) -> int:
	var petak := Vector2i((titik / TILE).floor())
	if petak.x < 0 or petak.y < 0 or petak.x >= Balance.MAP_SIZE or petak.y >= Balance.MAP_SIZE:
		return -1
	return petak.y * Balance.MAP_SIZE + petak.x


## Geseran tiap trayek (id ke Vector2). Geserannya sama di x dan y, jadi ruas mendatar bergeser
## ke bawah dan ruas tegak ke samping tanpa memutus tikungan.
static func offsets(lines: Array[GameState.Line]) -> Dictionary[int, Vector2]:
	var hasil: Dictionary[int, Vector2] = {}
	# Petak ke daftar lajur yang sudah dipakai.
	var terpakai: Dictionary[int, Array] = {}
	for line: GameState.Line in lines:
		var bentrok := {}
		for tile: int in line.path:
			for lajur: int in terpakai.get(tile, []):
				bentrok[lajur] = bentrok.get(lajur, 0) + 1
		var pilihan: int = 0
		for lajur: int in _LAJUR.size():
			if bentrok.get(lajur, 0) < bentrok.get(pilihan, 0):
				pilihan = lajur
		for tile: int in line.path:
			terpakai.get_or_add(tile, []).append(pilihan)
		hasil[line.id] = Vector2.ONE * _LAJUR[pilihan] * LANE
	return hasil


## Titik-titik garis dengan tikungan membulat.
static func polyline(path: PackedInt32Array, geser: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var hasil := PackedVector2Array()
	for i: int in path.size():
		var ini: Vector2 = center(path[i]) + geser
		if i == 0 or i == path.size() - 1:
			hasil.append(ini)
			continue
		var masuk: Vector2 = center(path[i - 1]) + geser
		var keluar: Vector2 = center(path[i + 1]) + geser
		if (ini - masuk).is_equal_approx(keluar - ini):
			continue
		if masuk.is_equal_approx(keluar):
			hasil.append(ini)
			continue
		var a: Vector2 = ini.lerp(masuk, 0.45)
		var b: Vector2 = ini.lerp(keluar, 0.45)
		for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			hasil.append(a.lerp(ini, t).lerp(ini.lerp(b, t), t))
	return hasil


static func distance_to(titik: Vector2, garis: PackedVector2Array) -> float:
	var dekat: float = INF
	for i: int in range(1, garis.size()):
		dekat = minf(dekat, titik.distance_to(
				Geometry2D.get_closest_point_to_segment(titik, garis[i - 1], garis[i])))
	return dekat
