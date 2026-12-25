class_name MapVehicles extends Node2D
## Kendaraan hiasan: angkutan di sepanjang trayek dan motor di rute warga.

## Diurutkan sesuai GameState.Mode: panjang dan lebar badan.
const _BADAN: Array[Vector2] = [Vector2(13, 8), Vector2(21, 9), Vector2(42, 10)]
const _KENDARAAN_MAKS := 8
const _MOTOR_MAKS := 60
## Petak per detik pada kecepatan 1 untuk moda bernilai satu menit per petak.
const _LAJU := 1.6

## Kecepatan permainan. 0 berarti semua berhenti.
var speed: int = 0

var _waktu: float
var _trayek: Array[GameState.Line] = []
var _geser: Dictionary[int, Vector2] = {}
var _motor: Array[PackedInt32Array] = []
var _kecepatan_jalan: float = 1.0


func show_state(s: GameState, geser: Dictionary[int, Vector2]) -> void:
	_geser = geser
	_trayek = s.lines.filter(func(l: GameState.Line) -> bool: return Transit.is_running(s, l))
	_kecepatan_jalan = clampf(s.avg_speed, Balance.JAM_SPEED, 1.0)
	_motor.clear()
	for g: GameState.Group in s.groups:
		if _motor.size() >= _MOTOR_MAKS:
			break
		if g.share < 0.5 and g.motor_path.size() > 2:
			_motor.append(g.motor_path)
	queue_redraw()


func _process(delta: float) -> void:
	if speed <= 0 or not is_visible_in_tree():
		return
	# Kecepatan 4 tidak dibuat empat kali lebih cepat, supaya mata masih bisa mengikuti.
	_waktu += delta * _LAJU * sqrt(speed)
	queue_redraw()


func _draw() -> void:
	for i: int in _motor.size():
		var path: PackedInt32Array = _motor[i]
		var posisi: float = fposmod(_waktu * _kecepatan_jalan / Balance.MOTOR_MINUTES + i * 7.3, path.size() - 1.0)
		var j: int = int(posisi)
		var a: Vector2 = MapGeometry.center(path[j])
		var b: Vector2 = MapGeometry.center(path[j + 1])
		# Lalu lintas Indonesia berjalan di kiri.
		var kiri: Vector2 = (b - a).normalized().orthogonal() * 5.0
		draw_rect(Rect2(a.lerp(b, posisi - j) + kiri - Vector2(2.5, 2.5), Vector2(5, 5)), Color("6b7484"))
	for line: GameState.Line in _trayek:
		var ruas: int = line.path.size() - 1
		var jumlah: int = mini(line.fleet, _KENDARAAN_MAKS)
		var laju: float = 1.0 / Balance.MODE_MINUTES[line.mode]
		if line.mode != GameState.Mode.KERETA:
			laju *= _kecepatan_jalan
		var badan: Vector2 = _BADAN[line.mode]
		var warna: Color = UiTheme.line_color(line).darkened(0.45)
		for i: int in jumlah:
			var jarak: float = pingpong(_waktu * laju + 2.0 * ruas * i / jumlah, ruas)
			var j: int = mini(int(jarak), ruas - 1)
			var a: Vector2 = MapGeometry.center(line.path[j])
			var b: Vector2 = MapGeometry.center(line.path[j + 1])
			draw_set_transform(a.lerp(b, jarak - j) + _geser.get(line.id, Vector2.ZERO), (b - a).angle())
			draw_rect(Rect2(-badan / 2.0 - Vector2(2, 2), badan + Vector2(4, 4)), warna)
			draw_rect(Rect2(-badan / 2.0, badan), Color.WHITE)
			if line.mode == GameState.Mode.KERETA:
				for sambungan: float in [-7.0, 7.0]:
					draw_rect(Rect2(sambungan - 1.0, -badan.y / 2.0, 2.0, badan.y), warna)
	draw_set_transform(Vector2.ZERO)
