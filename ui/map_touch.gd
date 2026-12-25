class_name MapTouch extends Control
## Sentuhan di peta: ketuk, geser satu jari, dan zoom dua jari. Tetikus hanya untuk komputer.

signal tapped(titik: Vector2)
signal panned(geser: Vector2)
signal zoomed(titik: Vector2, faktor: float)

## Gerakan sampai sejauh ini masih dianggap ketukan.
const _GOYANG := 18.0

var _jari: Dictionary[int, Vector2] = {}
var _awal: Vector2
var _ketukan: bool


func _gui_input(event: InputEvent) -> void:
	# Godot juga mengirim tetikus tiruan untuk tiap sentuhan.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var sentuh := event as InputEventScreenTouch
		if sentuh.canceled:
			_batal()
		elif sentuh.pressed:
			_tekan(sentuh.index, sentuh.position)
		else:
			_lepas(sentuh.index, sentuh.position)
	elif event is InputEventScreenDrag:
		_geser(event.index, event.position)
	elif event is InputEventMouseButton:
		var klik := event as InputEventMouseButton
		if klik.button_index == MOUSE_BUTTON_LEFT:
			if klik.pressed:
				_tekan(0, klik.position)
			else:
				_lepas(0, klik.position)
		elif klik.pressed and klik.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomed.emit(klik.position, 1.15)
		elif klik.pressed and klik.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomed.emit(klik.position, 1.0 / 1.15)
	elif event is InputEventMouseMotion and _jari.has(0):
		_geser(0, event.position)


func _notification(what: int) -> void:
	# Jari yang diangkat di luar aplikasi atau saat peta tersembunyi tidak pernah dilaporkan.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] \
			or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_batal()


func _tekan(nomor: int, titik: Vector2) -> void:
	_jari[nomor] = titik
	_ketukan = _jari.size() == 1
	_awal = titik


func _lepas(nomor: int, titik: Vector2) -> void:
	var ketuk: bool = _ketukan and _jari.has(nomor)
	_jari.erase(nomor)
	if ketuk:
		_ketukan = false
		tapped.emit(titik)


func _batal() -> void:
	_jari.clear()
	_ketukan = false


func _geser(nomor: int, titik: Vector2) -> void:
	if not _jari.has(nomor):
		return
	if _jari.size() == 1:
		if _ketukan and titik.distance_to(_awal) <= _GOYANG:
			return
		_ketukan = false
		panned.emit(titik - _jari[nomor])
		_jari[nomor] = titik
		return
	# Dua jari: titik tengah menggeser, jaraknya mengatur zoom.
	var lain: Vector2 = _jari[_jari.keys().filter(func(k: int) -> bool: return k != nomor)[0]]
	var lama: Vector2 = _jari[nomor]
	var tengah: Vector2 = (titik + lain) / 2.0
	panned.emit(tengah - (lama + lain) / 2.0)
	zoomed.emit(tengah, titik.distance_to(lain) / maxf(1.0, lama.distance_to(lain)))
	_jari[nomor] = titik
