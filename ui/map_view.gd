class_name MapView extends Control
## Peta kota: kamera dan susunan lapisannya. Hanya membaca GameState.

const _ZOOM_MAKS := 3.0
## Ruang di sekeliling zona terluar supaya papannya tidak terpotong, dalam satuan layar.
const _RUANG_ZONA := 32.0

var zoom: float = 1.0
## Bagian layar yang tidak tertutup bilah dan alat, untuk memusatkan peta.
var free_area := Rect2(0, 0, 1280, 720)

var _dunia := Node2D.new()
var _tanah := MapGround.new()
var _kota := MapCity.new()
var _data := MapOverlay.new()
var _garis := MapLines.new()
var vehicles := MapVehicles.new()
var _tanda := MapMarkers.new()
var _state: GameState
var _ringkasan: Array = []
var _gerak: Tween
## Letak peta sebelum digeser untuk panel, atau INF jika tidak ada yang perlu dikembalikan.
var _asal := Vector2.INF


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dunia)
	for lapis: Node2D in [_tanah, _kota, _garis, _data, vehicles]:
		_dunia.add_child(lapis)
	_tanda.view = self
	_tanda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tanda)
	_tanda.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func() -> void: _pindah(_dunia.position))


## Menampilkan permainan ini dari awal dengan semua zona terlihat.
func show_state(s: GameState) -> void:
	_state = s
	_ringkasan = []
	_tanah.show_state(s)
	set_layer(MapOverlay.Layer.MATI)
	select(0, -1)
	show_draft(null)
	refresh()
	fit()


## Dipanggil setelah simulasi melangkah. Lapisan diam digambar ulang hanya jika isinya berubah.
func refresh() -> void:
	if _state == null:
		return
	@warning_ignore("integer_division")
	var kini: Array = [_state.day / Balance.DAYS_PER_MONTH, _state.bus_lane.duplicate(), _hash_trayek(),
			_state.events.map(func(e: GameState.Event) -> Array: return [e.kind, e.start_day, e.berlaku(_state.day)])]
	var lama: Array = _ringkasan if not _ringkasan.is_empty() else [-1, -1, -1, null]
	_ringkasan = kini
	if kini[0] != lama[0] or kini[1] != lama[1]:
		_kota.show_state(_state)
	var trayek_berubah: bool = kini[2] != lama[2] or kini[3] != lama[3]
	if trayek_berubah:
		_garis.show_state(_state)
	if trayek_berubah or kini[0] != lama[0]:
		_tanda.show_state(_state)
	if trayek_berubah or _data.layer != MapOverlay.Layer.MATI:
		_data.show_state(_state)
	vehicles.show_state(_state, _garis.offsets)


func set_forecast(forecast: Forecast) -> void:
	_data.forecast = forecast


func set_speed(speed: int) -> void:
	vehicles.speed = speed


func set_layer(layer: MapOverlay.Layer) -> void:
	_data.set_layer(layer)
	var redup: bool = layer != MapOverlay.Layer.MATI
	_garis.modulate = Color(1, 1, 1, 0.3) if redup else Color.WHITE
	vehicles.show_motor = not redup


func select(line_id: int, zone_id: int) -> void:
	_garis.select(line_id)
	_tanda.select(zone_id)


func show_draft(alat: LineTool) -> void:
	_garis.show_draft(alat)


func ripple(titik: Vector2, diterima: bool) -> void:
	_tanda.ripple(titik, diterima)


func point_at(zones: PackedInt32Array) -> void:
	_tanda.point_at(zones)


func tile_at(titik: Vector2) -> int:
	return MapGeometry.tile_at((titik - _dunia.position) / zoom)


func screen_of(tile: int) -> Vector2:
	return _dunia.position + MapGeometry.center(tile) * zoom


## Zona yang papannya tersentuh, atau -1. `longgar` menerima sentuhan sedikit di luarnya.
func zone_at(titik: Vector2, longgar: float) -> int:
	var hasil: int = -1
	var dekat: float = INF
	for z: GameState.Zone in _state.zones:
		var jauh: float = titik.distance_to(screen_of(z.tile))
		if jauh <= _tanda.radius(z) + longgar and jauh < dekat:
			dekat = jauh
			hasil = z.id
	return hasil


## Trayek di dekat sentuhan, dari yang terdekat.
func lines_at(titik: Vector2) -> PackedInt32Array:
	return _garis.near((titik - _dunia.position) / zoom, 26.0 / zoom)


## Geseran pemain. Peta tidak lagi dikembalikan saat panel ditutup.
func pan(geser: Vector2) -> void:
	_hentikan_gerak()
	_asal = Vector2.INF
	_pindah(_dunia.position + geser)


func zoom_at(titik: Vector2, faktor: float) -> void:
	_hentikan_gerak()
	_asal = Vector2.INF
	var baru: float = clampf(zoom * faktor, _zoom_min(), _ZOOM_MAKS)
	var dunia: Vector2 = (titik - _dunia.position) / zoom
	zoom = baru
	_dunia.scale = Vector2.ONE * zoom
	_pindah(titik - dunia * zoom)


## Pandangan awal: semua zona sebesar mungkin di dalam bagian layar yang bebas.
func fit() -> void:
	_hentikan_gerak()
	_asal = Vector2.INF
	zoom = _zoom_zona()
	_dunia.scale = Vector2.ONE * zoom
	_pindah(free_area.get_center() - _kotak_zona().get_center() * zoom)


## Menggeser peta secukupnya supaya petak-petak ini tidak tertutup panel.
func reveal(tiles: PackedInt32Array, area: Rect2) -> void:
	var kotak := Rect2(screen_of(tiles[0]), Vector2.ZERO)
	for tile: int in tiles:
		kotak = kotak.expand(screen_of(tile))
	kotak = kotak.grow(44.0)
	var geser := Vector2.ZERO
	for sumbu: int in 2:
		if kotak.end[sumbu] > area.end[sumbu]:
			geser[sumbu] = area.end[sumbu] - kotak.end[sumbu]
		# Awal didahulukan jika semuanya tidak muat.
		if kotak.position[sumbu] + geser[sumbu] < area.position[sumbu]:
			geser[sumbu] = area.position[sumbu] - kotak.position[sumbu]
	if geser.is_zero_approx():
		return
	if not _asal.is_finite():
		_asal = _dunia.position
	_geser_ke(_dunia.position + geser)


## Mengembalikan peta ke letaknya sebelum digeser reveal(), kecuali pemain sudah menggesernya.
func restore() -> void:
	if not _asal.is_finite():
		return
	_geser_ke(_asal)
	if _gerak != null and _gerak.is_running():
		# Letak asal baru dilupakan setelah sampai, supaya panel yang dibuka di tengah jalan
		# tetap kembali ke tempat yang sama.
		_gerak.tween_callback(func() -> void: _asal = Vector2.INF)
	else:
		_asal = Vector2.INF


func _geser_ke(tujuan: Vector2) -> void:
	_hentikan_gerak()
	if Kit.reduce_motion():
		_pindah(tujuan)
		return
	_gerak = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_gerak.tween_method(_pindah, _dunia.position, tujuan, 0.25)


func _hentikan_gerak() -> void:
	if _gerak != null:
		_gerak.kill()


func _zoom_min() -> float:
	return minf(minf(free_area.size.x, free_area.size.y) / MapGeometry.SIZE, _zoom_zona())


func _zoom_zona() -> float:
	var muat: Vector2 = (free_area.size - Vector2.ONE * 2.0 * _RUANG_ZONA) / _kotak_zona().size
	return clampf(minf(muat.x, muat.y), 0.1, _ZOOM_MAKS)


## Kotak dunia yang memuat pusat semua zona.
func _kotak_zona() -> Rect2:
	if _state == null or _state.zones.is_empty():
		return Rect2(0, 0, MapGeometry.SIZE, MapGeometry.SIZE)
	var kotak := Rect2(MapGeometry.center(_state.zones[0].tile), Vector2.ZERO)
	for z: GameState.Zone in _state.zones:
		kotak = kotak.expand(MapGeometry.center(z.tile))
	# Zona yang berhimpitan atau segaris tidak boleh membuat pembagian dengan nol.
	return kotak.grow(1.0)


## Kota selalu menyisakan sebagian di tengah layar, jadi pemain tidak bisa tersesat.
func _pindah(posisi: Vector2) -> void:
	var tengah: Vector2 = free_area.get_center()
	var kota: float = MapGeometry.SIZE * zoom
	_dunia.position = posisi.clamp(tengah - Vector2.ONE * kota, tengah)
	vehicles.zoom = zoom
	_tanda.queue_redraw()


func _hash_trayek() -> int:
	var data: Array = []
	for line: GameState.Line in _state.lines:
		data.append([line.id, line.stops, line.path, line.fleet > 0])
	return data.hash()
