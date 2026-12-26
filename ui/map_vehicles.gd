class_name MapVehicles extends Node2D
## Kendaraan hiasan: angkutan di sepanjang trayek dan motor di rute warga.

## Diurutkan sesuai GameState.Mode: panjang dan lebar badan.
const _BADAN: Array[Vector2] = [Vector2(18, 12), Vector2(28, 12), Vector2(52, 13)]
## Saat peta diperkecil, badan dibesarkan sampai sekian kali supaya tetap terbaca di HP.
const _BESAR_MAKS := 2.0
## Badan dikecilkan saat lapisan data dibuka, supaya warna jalannya tetap terlihat.
const _KECIL_LAPISAN := 0.7
const _MOTOR_MAKS := 60
## Petak per detik pada kecepatan 1 di jalan lancar, untuk moda bernilai satu menit per petak.
const _LAJU := 2.6

## Kecepatan permainan. 0 berarti semua berhenti.
var speed: int = 0
## Perbesaran peta.
var zoom: float = 1.0:
	set(baru):
		if baru != zoom:
			zoom = baru
			queue_redraw()
## Motor warga disembunyikan saat lapisan data dibuka, supaya datanya terbaca.
var show_motor: bool = true:
	set(baru):
		show_motor = baru
		queue_redraw()

## Jarak tempuh dalam petak, ditambah sedikit demi sedikit supaya perubahan laju tidak membuat
## kendaraan melompat. Kuncinya id trayek.
var _jarak: Dictionary[int, float] = {}
var _jarak_motor: float
var _trayek: Array[GameState.Line] = []
var _geser: Dictionary[int, Vector2] = {}
var _motor: Array[PackedInt32Array] = []
var _kecepatan_jalan: float = 1.0


func show_state(s: GameState, geser: Dictionary[int, Vector2]) -> void:
	_geser = geser
	_trayek = s.lines.filter(func(l: GameState.Line) -> bool: return Transit.is_running(s, l))
	# Akar membuat macet tetap terasa lambat tanpa terlihat berhenti.
	_kecepatan_jalan = sqrt(clampf(s.avg_speed, Balance.JAM_SPEED, 1.0))
	_motor.clear()
	for g: GameState.Group in s.groups:
		if _motor.size() >= _MOTOR_MAKS:
			break
		if g.share < 0.5 and g.motor_path.size() > 2:
			_motor.append(g.motor_path)
	queue_redraw()


## Ukuran badan di koordinat dunia pada perbesaran saat ini.
func body(mode: GameState.Mode) -> Vector2:
	return _BADAN[mode] * _besar()


## Letak dan arah hadap kendaraan ke-`i` milik trayek ini di koordinat dunia.
func place(line: GameState.Line, i: int) -> Transform2D:
	var ruas: int = line.path.size() - 1
	var putaran: float = 2.0 * ruas
	var tempuh: float = fposmod(_jarak.get(line.id, 0.0) + putaran * i / line.fleet, putaran)
	var jarak: float = pingpong(tempuh, ruas)
	var j: int = mini(int(jarak), ruas - 1)
	var a: Vector2 = MapGeometry.center(line.path[j])
	var b: Vector2 = MapGeometry.center(line.path[j + 1])
	var arah: Vector2 = b - a if tempuh < ruas else a - b
	return Transform2D(arah.angle(), a.lerp(b, jarak - j) + _geser.get(line.id, Vector2.ZERO))


func _process(delta: float) -> void:
	if speed <= 0 or not is_visible_in_tree():
		return
	# Kecepatan 4 tidak dibuat empat kali lebih cepat, supaya mata masih bisa mengikuti.
	var maju: float = delta * _LAJU * sqrt(speed)
	_jarak_motor += maju * _kecepatan_jalan / Balance.MOTOR_MINUTES
	for line: GameState.Line in _trayek:
		var laju: float = sqrt(1.0 / Balance.MODE_MINUTES[line.mode])
		if line.mode != GameState.Mode.KERETA:
			laju *= _kecepatan_jalan
		_jarak[line.id] = _jarak.get(line.id, 0.0) + maju * laju
	queue_redraw()


func _draw() -> void:
	if show_motor:
		_gambar_motor()
	for line: GameState.Line in _trayek:
		var badan: Vector2 = _BADAN[line.mode]
		var warna: Color = UiTheme.line_color(line).darkened(0.3)
		for i: int in line.fleet:
			var letak: Transform2D = place(line, i)
			draw_set_transform(letak.origin, letak.get_rotation(), Vector2.ONE * _besar())
			draw_rect(Rect2(-badan / 2.0 - Vector2(2.5, 2.5), badan + Vector2(5, 5)), Color.WHITE)
			draw_rect(Rect2(-badan / 2.0, badan), warna)
			# Kaca depan menunjukkan arah jalannya.
			draw_rect(Rect2(badan.x / 2.0 - 5.0, -badan.y / 2.0 + 2.0, 3.0, badan.y - 4.0), Color.WHITE)
			if line.mode == GameState.Mode.KERETA:
				for sambungan: float in [-10.0, 9.0]:
					draw_rect(Rect2(sambungan - 1.0, -badan.y / 2.0, 2.0, badan.y), Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _gambar_motor() -> void:
	for i: int in _motor.size():
		var path: PackedInt32Array = _motor[i]
		var posisi: float = fposmod(_jarak_motor + i * 7.3, path.size() - 1.0)
		var j: int = int(posisi)
		var a: Vector2 = MapGeometry.center(path[j])
		var b: Vector2 = MapGeometry.center(path[j + 1])
		# Lalu lintas Indonesia berjalan di kiri.
		var kiri: Vector2 = (b - a).normalized().orthogonal() * 5.0
		draw_rect(Rect2(a.lerp(b, posisi - j) + kiri - Vector2(2.5, 2.5), Vector2(5, 5)), Color("6b7484"))


func _besar() -> float:
	return clampf(1.0 / zoom, 1.0, _BESAR_MAKS) * (1.0 if show_motor else _KECIL_LAPISAN)
