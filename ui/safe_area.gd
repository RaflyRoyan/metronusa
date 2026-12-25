class_name SafeArea extends RefCounted
## Tepi layar yang tertutup poni kamera atau bilah sistem.


## Jarak kiri, atas, kanan, bawah dalam satuan kanvas.
static func margins(aman: Rect2i, jendela: Vector2i, kanvas: Vector2) -> Vector4:
	if jendela.x <= 0 or jendela.y <= 0 or not aman.has_area():
		return Vector4.ZERO
	var skala: Vector2 = kanvas / Vector2(jendela)
	return Vector4(
			maxf(0.0, aman.position.x * skala.x),
			maxf(0.0, aman.position.y * skala.y),
			maxf(0.0, (jendela.x - aman.end.x) * skala.x),
			maxf(0.0, (jendela.y - aman.end.y) * skala.y))


## Tepi layar perangkat ini. Jendela di komputer tidak punya poni.
static func current(kanvas: Vector2) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return margins(DisplayServer.get_display_safe_area(), DisplayServer.window_get_size(), kanvas)
