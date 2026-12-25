class_name StopLoad extends RefCounted
## Perkiraan jumlah orang yang naik dan turun di tiap halte per hari, untuk lapisan peta.


class Beban:
	var orang: float
	## Ada penumpang yang tidak terangkut di trayek yang lewat sini.
	var penuh: bool


## Petak halte ke Beban. Penumpang dianggap memakai halte terdekat dari asal, tujuan, dan
## titik pindahnya.
static func count(s: GameState) -> Dictionary[int, Beban]:
	var hasil: Dictionary[int, Beban] = {}
	for g: GameState.Group in s.groups:
		var orang: float = g.trips * g.share * g.carried
		if g.lines.is_empty() or orang <= 0.0:
			continue
		var trayek: Array[GameState.Line] = []
		for id: int in g.lines:
			var line: GameState.Line = Lines.find(s, id)
			if line != null:
				trayek.append(line)
		if trayek.is_empty():
			continue
		_tambah(hasil, _nearest(trayek[0].stops, s.zones[g.from].tile), orang, g)
		for i: int in range(1, trayek.size()):
			var pindah: Vector2i = _transfer(trayek[i - 1].stops, trayek[i].stops)
			_tambah(hasil, pindah.x, orang, g)
			_tambah(hasil, pindah.y, orang, g)
		_tambah(hasil, _nearest(trayek[trayek.size() - 1].stops, s.zones[g.to].tile), orang, g)
	return hasil


static func _tambah(hasil: Dictionary[int, Beban], tile: int, orang: float, g: GameState.Group) -> void:
	if not hasil.has(tile):
		hasil[tile] = Beban.new()
	hasil[tile].orang += orang
	hasil[tile].penuh = hasil[tile].penuh or g.carried < 1.0


static func _nearest(stops: PackedInt32Array, tile: int) -> int:
	var terdekat: int = stops[0]
	for halte: int in stops:
		if Transit.distance(halte, tile) < Transit.distance(terdekat, tile):
			terdekat = halte
	return terdekat


## Pasangan halte terdekat antara dua trayek.
static func _transfer(a: PackedInt32Array, b: PackedInt32Array) -> Vector2i:
	var hasil := Vector2i(a[0], b[0])
	for x: int in a:
		for y: int in b:
			if Transit.distance(x, y) < Transit.distance(hasil.x, hasil.y):
				hasil = Vector2i(x, y)
	return hasil
