class_name Toast extends PanelContainer
## Pesan singkat di dekat tempat kejadiannya. Tidak menghalangi sentuhan.

const _LAMA := 3.5

var _teks: Label
var _ikon: TextureRect
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var baris := HBoxContainer.new()
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(baris)
	_ikon = Kit.picture(preload("res://ui/ikon/peringatan.svg"), 32, Color.WHITE)
	baris.add_child(_ikon)
	_teks = Kit.label("", UiTheme.TEKS, Color.WHITE, 700)
	baris.add_child(_teks)


## Menampilkan pesan di atas `titik` (koordinat induk), dijaga tetap di dalam `batas`.
func show_near(teks: String, titik: Vector2, batas: Rect2, penolakan: bool) -> void:
	_teks.text = teks
	_ikon.visible = penolakan
	add_theme_stylebox_override("panel", UiTheme.box(
			UiTheme.BAHAYA if penolakan else UiTheme.TINTA, 16, Color.WHITE, Vector2(16, 10)))
	reset_size()
	var ukuran: Vector2 = get_combined_minimum_size()
	var posisi: Vector2 = titik - Vector2(ukuran.x / 2.0, ukuran.y + 34.0)
	position = posisi.clamp(batas.position, (batas.end - ukuran).max(batas.position))
	if _tween != null:
		_tween.kill()
	modulate.a = 1.0
	visible = true
	_tween = create_tween()
	_tween.tween_interval(_LAMA)
	_tween.tween_property(self, "modulate:a", 0.0, UiTheme.LAMA)
	_tween.tween_callback(hide)


## Menggeser pesan yang masih terlihat jika panel baru menyempitkan ruangnya.
func keep_inside(batas: Rect2) -> void:
	if visible:
		position = position.clamp(batas.position, (batas.end - size).max(batas.position))
