extends Node2D
## Mockup only: the Mourner as light, drawn over a hidden boss body.
var look: int = 0
var t: float = 0.0
var ghost: float = 0.0
const K := 0.82
var vel: Vector2 = Vector2.ZERO
var _lag: Vector2 = Vector2.ZERO
var _mats: Array[ShaderMaterial] = []
var _echo: Array[Sprite2D] = []
var _past: Array[Vector2] = []
var _parts: Array[Sprite2D] = []
var _glow: Sprite2D; var _halo: Sprite2D; var _pool: Sprite2D
var _wisps: Array[Sprite2D] = []
var _light: Marker2D
const Q := Vector2(150, 180)
const COL := [
	["124e70", "46a9dd", "c6f1ff", "ffffff"],
	["0c5140", "2dc48a", "bcffd6", "ffffff"],
	["2c2570", "8c86ee", "dcd6ff", "ffffff"]]
const PARTS := [["sp_head", Vector2(0, -34)], ["sp_up", Vector2(1, -4)], ["sp_low", Vector2(-1, 21)], ["sp_foot", Vector2(0, 43)]]
func _white() -> ImageTexture:
	var im := Image.create(int(Q.x), int(Q.y), false, Image.FORMAT_RGBA8); im.fill(Color.WHITE); return ImageTexture.create_from_image(im)
func _mat(e: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://art/mock/spirit.gdshader")
	m.set_shader_parameter("look", look); m.set_shader_parameter("echo", e)
	for i in 4: var c := Color(COL[look][i]); m.set_shader_parameter(["deep", "mid", "pale", "white"][i], Vector3(c.r, c.g, c.b))
	_mats.append(m); return m
func _body(e: float) -> Sprite2D:
	var s := Sprite2D.new(); s.texture = _white(); s.material = _mat(e); s.position = Vector2(0, 10); return s
func _soft(scale_: Vector2, a: float, c: Color) -> Sprite2D:
	var s := Sprite2D.new(); s.texture = load("res://gameplay/ai/soul_glow.tres"); s.material = load("res://gameplay/ai/soul_glow_blend.tres")
	s.scale = scale_; s.modulate = Color(c, a); return s
func _ready() -> void:
	z_index = 60; z_as_relative = false
	var mid := Color(COL[look][1])
	_pool = _soft(Vector2(3.4, 1.3), 0.3, mid); _pool.position = Vector2(0, 44); add_child(_pool)
	_halo = _soft(Vector2(3.6, 4.4), 0.24, mid); add_child(_halo)
	for i in 4:
		var e := _body(0.2 + 0.2 * i); _echo.append(e); add_child(e); e.top_level = true; e.z_index = 59
	for p: Array in PARTS:
		var s := Sprite2D.new(); s.texture = load("res://art/mock/%s@2x.png" % p[0]); s.scale = Vector2(0.5, 0.5) if s.texture.get_width() > 40 or String(p[0]) != "sp_head" else Vector2.ONE
		s.scale *= K; s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; _parts.append(s); add_child(s)
	_glow = _soft(Vector2(0.95, 1.5), 0.55, Color(COL[look][2])); _glow.position = Vector2(0, 2); 
	add_child(_body(0.0)); add_child(_glow)
	var dot := Image.create(2, 2, false, Image.FORMAT_RGBA8); dot.fill(Color.WHITE); var dt := ImageTexture.create_from_image(dot)
	for i in 26:
		var w := Sprite2D.new(); w.texture = dt; w.scale = Vector2(0.5, 0.5) * (1 + i % 2); w.modulate = Color(COL[look][2]); _wisps.append(w); add_child(w)
	step(0.0)
func step(dt: float) -> void:
	t += dt
	_lag = _lag.lerp(-vel * 0.42, 1.0 - exp(-dt * 5.0))
	_past.push_front(global_position)
	if _past.size() > 60: _past.pop_back()
	for m in _mats:
		m.set_shader_parameter("time", t); m.set_shader_parameter("ghost", ghost); m.set_shader_parameter("lag", _lag)
	for i in 4:
		var at := mini((i + 1) * 7, _past.size() - 1)
		_echo[i].global_position = _past[at] + Vector2(0, 10)
		_echo[i].visible = _past[at].distance_to(global_position) > 5.0 and ghost < 0.5
	for i in _parts.size():
		var p: Vector2 = PARTS[i][1]
		if i == 0:
			if look == 0: p.y = -33.5; _parts[0].scale = Vector2.ONE * 1.4 * K * (0.5 if _parts[0].texture.get_width() > 40 else 1.0)
			if look == 2: p.y = -45.0; _parts[0].scale = Vector2.ONE * 1.3 * K * (0.5 if _parts[0].texture.get_width() > 40 else 1.0)
		var k: float = (p.y + 34.0) / 77.0
		_parts[i].position = p * K + Vector2(_lag.x * (0.3 * (1.0 - k) if look == 1 else 0.35 * k) + sin(t * 1.4 - i * 0.8) * 1.5, sin(t * 1.9 + i * 1.3) * 1.4 + (ghost * i * 3.0))
		_parts[i].rotation = sin(t * 1.1 + i * 1.7) * 0.07 + [0.0, -0.05, 0.08, -0.04][i]
		_parts[i].modulate = Color(0.95, 1.0, 1.0, 1.0).lerp(Color(0.5, 0.55, 0.65), ghost)
	var beat: float = 0.88 + 0.12 * sin(t * 2.2)
	_glow.modulate.a = 0.5 * beat * (1.0 - ghost); _halo.modulate.a = 0.34 * beat * (1.0 - ghost * 0.93); _pool.modulate.a = 0.3 * beat * (1.0 - ghost)
	for i in _wisps.size():
		var f: float = fposmod(t * (0.22 + 0.1 * fmod(i * 0.37, 1.0)) + i * 0.137, 1.0)
		var x0: float = sin(i * 2.7) * 26.0
		var up: bool = look == 1
		_wisps[i].position = Vector2(x0 * (0.6 + 0.8 * f) + sin(t * 1.7 + i) * 4.0 + _lag.x * (1.0 + f), (34.0 - 105.0 * f) if up else (28.0 + 50.0 * f))
		_wisps[i].modulate.a = (1.0 - f) * minf(f * 8.0, 1.0) * (1.0 - 0.6 * ghost)
	if _light != null: _light.free()
	_light = Marker2D.new(); _light.add_to_group("light_spot")
	_light.set_meta("light_tint", Color(COL[look][1]).lerp(Color.WHITE, 0.25)); _light.set_meta("light_reach", lerpf(150.0, 22.0, ghost))
	_light.position = Vector2(0, 32); add_child(_light)
