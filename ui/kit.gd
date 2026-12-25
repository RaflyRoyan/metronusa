class_name Kit extends RefCounted
## Pembuat kontrol yang dipakai bersama.


static func label(teks: String, ukuran: int = UiTheme.TEKS, warna: Color = UiTheme.TINTA,
		tebal: int = 600) -> Label:
	var hasil := Label.new()
	hasil.text = teks
	hasil.add_theme_font_size_override("font_size", ukuran)
	hasil.add_theme_color_override("font_color", warna)
	hasil.add_theme_font_override("font", UiTheme.font(tebal))
	hasil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hasil


## Mengisi label tanpa melebihi `lebar`: hurufnya mengecil dari `ukuran` sampai batas teks isi,
## lalu sisanya dipotong dengan elipsis.
static func fit_text(teks: Label, isi: String, lebar: float, ukuran: int) -> void:
	teks.text = isi
	teks.clip_text = true
	teks.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var huruf: Font = teks.get_theme_font("font")
	while ukuran > UiTheme.TEKS and huruf.get_string_size(
			isi, HORIZONTAL_ALIGNMENT_LEFT, -1, ukuran).x > lebar:
		ukuran -= 1
	teks.add_theme_font_size_override("font_size", ukuran)


## Label yang membungkus teksnya dalam lebar tertentu.
static func paragraph(teks: String, lebar: float, warna: Color = UiTheme.TINTA) -> Label:
	var hasil: Label = label(teks, UiTheme.TEKS, warna)
	hasil.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hasil.custom_minimum_size.x = lebar
	return hasil


## Tombol dengan ukuran sentuh minimal. `gaya` adalah nama variasi di UiTheme.
static func button(teks: String, aksi: Callable, gaya: String = "", gambar: Texture2D = null) -> Button:
	var hasil := Button.new()
	hasil.text = teks
	hasil.icon = gambar
	hasil.theme_type_variation = gaya
	hasil.custom_minimum_size = Vector2.ONE * UiTheme.SENTUH
	hasil.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if teks == "" else HORIZONTAL_ALIGNMENT_LEFT
	hasil.focus_mode = Control.FOCUS_NONE
	if aksi.is_valid():
		hasil.pressed.connect(aksi)
	return hasil


## Tombol ikon tanpa teks, dengan nama untuk pembaca layar.
static func icon_button(gambar: Texture2D, nama: String, aksi: Callable, gaya: String = "") -> Button:
	var hasil: Button = button("", aksi, gaya, gambar)
	hasil.accessibility_name = nama
	return hasil


static func picture(gambar: Texture2D, sisi: float, warna: Color) -> TextureRect:
	var hasil := TextureRect.new()
	hasil.texture = gambar
	hasil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hasil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hasil.custom_minimum_size = Vector2.ONE * sisi
	hasil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hasil.modulate = warna
	hasil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hasil


## Menandai tombol sebagai pilihan yang sedang aktif.
static func set_active(tombol: Button, aktif: bool, gaya_biasa: String = "Polos") -> void:
	tombol.theme_type_variation = "Utama" if aktif else gaya_biasa


## Benar jika perangkat meminta gerakan dikurangi.
static func reduce_motion() -> bool:
	return DisplayServer.accessibility_should_reduce_animation() == 1


## Memunculkan kontrol dengan memudar, tanpa menggeser tata letak.
static func fade_in(kontrol: CanvasItem) -> void:
	kontrol.visible = true
	if reduce_motion() or not kontrol.is_inside_tree():
		return
	kontrol.modulate.a = 0.0
	kontrol.create_tween().tween_property(kontrol, "modulate:a", 1.0, UiTheme.LAMA)
