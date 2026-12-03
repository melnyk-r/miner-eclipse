extends CharacterBody2D

const HORIZONTAL_ROPE_HANG_OFFSET := 131.0
const HORIZONTAL_ROPE_EDGE_MARGIN := 16.0
const HORIZONTAL_ROPE_SPRITE_OFFSET := Vector2(0.0, 72.0)
const HORIZONTAL_ROPE_KEY_SHADER = preload("res://scripts/horizontal_rope_key.gdshader")

# Кристали
var collected_crystals: int = 0
var total_crystals: int = 0

# Шлях до зворотного лічильника кристалів
@export var crystals_remaining_path: NodePath
@export var level_complete_label_path: NodePath

@onready var crystals_remaining_label: Label = get_node_or_null(crystals_remaining_path)
@onready var level_complete_label: TextureRect = get_node_or_null(level_complete_label_path)
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var run_sfx: AudioStreamPlayer = $RunSfx
@onready var land_sfx: AudioStreamPlayer = $LandSfx
@onready var climb_sfx: AudioStreamPlayer = $ClimbSfx
@onready var damage_sfx: AudioStreamPlayer = $DamageSfx
@onready var crystal_sfx: AudioStreamPlayer = $CrystalSfx
@onready var complete_sfx: AudioStreamPlayer = $CompleteSfx

@export var speed: float = 200.0
@export var jump_velocity: float = -400.0
@export var wall_slide_speed: float = 60.0

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# Системні змінні здоров'я та падіння
@export var max_health: int = 100
var current_health: float = 100.0

# Посилання на вузол шкали на екрані
@export var health_bar_path: NodePath
@onready var health_bar: ProgressBar = get_node_or_null(health_bar_path)

var fall_start_y: float = 0.0
var was_airborne: bool = false
var is_jumping: bool = false
var wall_climb_paused: bool = false
var run_sfx_active: bool = false
var climb_sfx_active: bool = false
var horizontal_ropes: Array[StaticBody2D] = []
var horizontal_rope: StaticBody2D
var horizontal_rope_material: ShaderMaterial
var hanging_from_rope: bool = false
var default_sprite_position: Vector2

func _ready() -> void:
	default_sprite_position = animated_sprite.position
	_bind_movement_key("move_left", KEY_A)
	_bind_movement_key("move_right", KEY_D)
	_bind_movement_key("climb_up", KEY_W)
	_bind_movement_key("climb_down", KEY_S)
	_bind_movement_key("rope_grab", KEY_E)
	if _playstation_controls_enabled():
		_bind_playstation_controls()
	horizontal_rope_material = ShaderMaterial.new()
	horizontal_rope_material.shader = HORIZONTAL_ROPE_KEY_SHADER
	current_health = max_health
	run_sfx.finished.connect(_on_run_sfx_finished)
	climb_sfx.finished.connect(_on_climb_sfx_finished)
	update_health_bar()
	call_deferred("_initialize_crystal_counter")

func _initialize_crystal_counter() -> void:
	total_crystals = get_tree().get_nodes_in_group("crystals").size()
	update_crystal_ui()

func _bind_movement_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action_name, key_event)

func _playstation_controls_enabled() -> bool:
	var settings := ConfigFile.new()
	if settings.load("user://settings.cfg") != OK:
		return false
	return settings.get_value("controls", "playstation_enabled", false)

func _bind_playstation_controls() -> void:
	_bind_joy_button("ui_accept", JOY_BUTTON_A)
	_bind_joy_button("rope_grab", JOY_BUTTON_Y)
	_bind_joy_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_joy_button("climb_up", JOY_BUTTON_DPAD_UP)
	_bind_joy_button("climb_down", JOY_BUTTON_DPAD_DOWN)
	_bind_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_axis("climb_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_axis("climb_down", JOY_AXIS_LEFT_Y, 1.0)

func _bind_joy_button(action_name: String, button_index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button_index
	InputMap.action_add_event(action_name, event)

func _bind_joy_axis(action_name: String, axis: JoyAxis, axis_value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = axis_value
	InputMap.action_add_event(action_name, event)

func _physics_process(delta: float) -> void:
	_register_horizontal_ropes()
	if hanging_from_rope and not is_instance_valid(horizontal_rope):
		hanging_from_rope = false
	var landed_from_jump := is_jumping
	var direction := Input.get_axis("move_left", "move_right")
	var climbing_up_input := Input.is_action_pressed("climb_up")
	var climbing_down_input := Input.is_action_pressed("climb_down")
	var rope_button_pressed := Input.is_action_just_pressed("rope_grab")
	if not hanging_from_rope and rope_button_pressed:
		var nearby_rope := _find_nearby_horizontal_rope()
		if nearby_rope:
			horizontal_rope = nearby_rope
			hanging_from_rope = true
			global_position.y = _horizontal_rope_bounds(horizontal_rope).position.y + HORIZONTAL_ROPE_HANG_OFFSET
			velocity = Vector2.ZERO
			was_airborne = false
			is_jumping = false
	elif hanging_from_rope and (rope_button_pressed or climbing_down_input or Input.is_action_just_pressed("ui_accept")):
		hanging_from_rope = false
		velocity.y = jump_velocity * 0.65 if Input.is_action_just_pressed("ui_accept") else 0.0
	var wall_at_start := is_on_wall()
	var facing_wall_at_start := wall_at_start and _is_facing_wall()
	var wall_jump_requested := wall_at_start and not is_on_floor() and Input.is_action_just_pressed("ui_accept") and not climbing_up_input and not climbing_down_input and (velocity.y > 0.0 or wall_climb_paused)
	if not wall_at_start:
		wall_climb_paused = false
	elif climbing_up_input or climbing_down_input or wall_jump_requested:
		wall_climb_paused = false
	elif direction != 0.0:
		wall_climb_paused = true
	var wall_stationary_input := facing_wall_at_start and wall_climb_paused and not climbing_up_input and not climbing_down_input

	# 1. Rope movement, wall climbing, and gravity
	if hanging_from_rope:
		var rope_bounds := _horizontal_rope_bounds(horizontal_rope)
		global_position.y = rope_bounds.position.y + HORIZONTAL_ROPE_HANG_OFFSET
		global_position.x = clampf(global_position.x, rope_bounds.position.x + HORIZONTAL_ROPE_EDGE_MARGIN, rope_bounds.end.x - HORIZONTAL_ROPE_EDGE_MARGIN)
		velocity.x = direction * speed * 0.75
		velocity.y = 0.0
	elif not is_on_floor():
		if wall_jump_requested:
			velocity.x = get_wall_normal().x * speed * 1.8
			velocity.y = jump_velocity
			is_jumping = true
		elif facing_wall_at_start and climbing_down_input:
			was_airborne = false
			velocity.y = speed
		elif facing_wall_at_start and climbing_up_input:
			was_airborne = false
			velocity.y = -speed
		elif wall_stationary_input:
			was_airborne = false
			velocity = Vector2.ZERO
		elif is_on_wall() and velocity.y > 0:
			was_airborne = false 
			velocity.y = min(velocity.y + gravity * delta, wall_slide_speed)
		else:
			if not was_airborne and velocity.y > 0:
				was_airborne = true
				fall_start_y = global_position.y
				
			velocity.y += gravity * delta
	else:
		is_jumping = false
		if was_airborne:
			was_airborne = false
			if landed_from_jump:
				land_sfx.play()
			var fall_distance = global_position.y - fall_start_y
			
			if fall_distance >= 50:
				calculate_fall_damage(fall_distance)

	# 2. Стрибок із землі
	if not hanging_from_rope and Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity
		was_airborne = false
		is_jumping = true

	# 3. Горизонтальний рух
	if direction != 0.0:
		animated_sprite.flip_h = direction < 0.0
	if hanging_from_rope:
		velocity.x = direction * speed * 0.75
		velocity.y = 0.0
	elif wall_stationary_input:
		velocity.x = 0.0
	elif direction:
		velocity.x = direction * speed * (1.2 if is_jumping else 1.0)
	else:
		velocity.x = move_toward(velocity.x, 0, speed)

	move_and_slide()

	var on_wall := is_on_wall()
	var facing_wall := on_wall and _is_facing_wall()
	var climbing_down := facing_wall and climbing_down_input
	var target_animation := "horizontal_climb" if hanging_from_rope else ("climb" if facing_wall else ("jump" if is_jumping else ("idle" if is_on_floor() and is_zero_approx(velocity.x) else "run")))
	if animated_sprite.animation != target_animation:
		animated_sprite.play(target_animation)
	if hanging_from_rope:
		animated_sprite.material = horizontal_rope_material
		if is_zero_approx(direction):
			animated_sprite.pause()
		else:
			animated_sprite.speed_scale = 1.0
			if not animated_sprite.is_playing():
				animated_sprite.play("horizontal_climb")
	else:
		animated_sprite.material = null
	if target_animation == "climb":
		if wall_stationary_input and on_wall:
			animated_sprite.set_frame_and_progress(0, 0.0)
			animated_sprite.pause()
		else:
			animated_sprite.speed_scale = -1.0 if climbing_down else 1.0
			if not animated_sprite.is_playing():
				animated_sprite.play("climb")
	else:
		animated_sprite.speed_scale = -1.0 if climbing_down else 1.0
	var animation_scale := 0.35 if hanging_from_rope else (0.4125 if target_animation == "climb" else 0.375)
	animated_sprite.scale = Vector2(animation_scale, animation_scale)
	animated_sprite.position = default_sprite_position + (HORIZONTAL_ROPE_SPRITE_OFFSET if hanging_from_rope else Vector2.ZERO)

	run_sfx_active = is_on_floor() and absf(velocity.x) > 1.0 and not on_wall and not hanging_from_rope
	if run_sfx_active:
		if not run_sfx.playing:
			run_sfx.play()
	elif run_sfx.playing:
		run_sfx.stop()

	climb_sfx_active = (on_wall and (climbing_up_input or climbing_down_input)) or (hanging_from_rope and not is_zero_approx(direction))
	if climb_sfx_active:
		if not climb_sfx.playing:
			climb_sfx.play()
	elif climb_sfx.playing:
		climb_sfx.stop()

func _on_run_sfx_finished() -> void:
	if run_sfx_active:
		run_sfx.play()

func _on_climb_sfx_finished() -> void:
	if climb_sfx_active:
		await get_tree().create_timer(climb_sfx.stream.get_length() * 2.0).timeout
	if climb_sfx_active:
		climb_sfx.play()

# Нову мотузку можна додати як StaticBody2D до групи horizontal_rope
# з дочірнім CollisionShape2D прямокутної форми.
func _register_horizontal_ropes() -> void:
	for node in get_tree().get_nodes_in_group("horizontal_rope"):
		if not node is StaticBody2D:
			continue
		var rope := node as StaticBody2D
		if horizontal_ropes.has(rope):
			continue
		horizontal_ropes.append(rope)
		add_collision_exception_with(rope)

func _horizontal_rope_bounds(rope: StaticBody2D) -> Rect2:
	if not is_instance_valid(rope):
		return Rect2()
	var rope_shape := rope.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if rope_shape == null or not rope_shape.shape is RectangleShape2D:
		return Rect2()
	var rectangle := rope_shape.shape as RectangleShape2D
	var scaled_size := rectangle.size * rope_shape.global_scale.abs()
	return Rect2(rope_shape.global_position - scaled_size * 0.5, scaled_size)

func _find_nearby_horizontal_rope() -> StaticBody2D:
	var nearest_rope: StaticBody2D
	var nearest_vertical_distance := INF
	for rope in horizontal_ropes:
		var rope_bounds := _horizontal_rope_bounds(rope)
		if rope_bounds.size.x <= 0.0:
			continue
		var within_rope_x := global_position.x >= rope_bounds.position.x - HORIZONTAL_ROPE_EDGE_MARGIN and global_position.x <= rope_bounds.end.x + HORIZONTAL_ROPE_EDGE_MARGIN
		var vertical_distance := absf(global_position.y - (rope_bounds.position.y + HORIZONTAL_ROPE_HANG_OFFSET))
		if within_rope_x and vertical_distance <= 180.0 and vertical_distance < nearest_vertical_distance:
			nearest_rope = rope
			nearest_vertical_distance = vertical_distance
	return nearest_rope

func _is_facing_wall() -> bool:
	var wall_normal_x := get_wall_normal().x
	if is_zero_approx(wall_normal_x):
		return false
	var facing_direction := -1.0 if animated_sprite.flip_h else 1.0
	return facing_direction == -signf(wall_normal_x)

# Калькулятор шкоди від падіння
func calculate_fall_damage(distance: float) -> void:
	var damage: float = 0.0
	
	if distance >= 551:
		damage = 50.0
	elif distance >= 251:
		damage = 35.0
	elif distance >= 151:
		damage = 20.0
	elif distance >= 150:
		damage = 7.5

	if damage > 0:
		print("Вільне падіння з висоти: ", int(distance), " пікселів. Отримано шкоди: ", damage)
		take_damage(damage)

# Завдання шкоди та перевірка на смерть
func take_damage(amount: float) -> void:
	damage_sfx.play()
	current_health -= amount
	print("Залишок здоров'я: ", current_health)
	update_health_bar()
	
	if current_health <= 0:
		die()

# Функція лікування (для рослинки)
func heal(amount: int) -> void:
	current_health = min(current_health + amount, max_health)
	print("Здоров'я поповнено! Поточне здоров'я: ", current_health)
	update_health_bar()

# Смерть і перезапуск сцени
func die() -> void:
	print("Персонаж загинув! Перезапуск рівня...")
	get_tree().reload_current_scene()


# ==========================================
func update_health_bar() -> void:
	if health_bar:
		health_bar.value = current_health
		
		# Отримуємо або створюємо стиль заповнення програмно
	var fill_style = health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if not fill_style:
		fill_style = StyleBoxFlat.new()
		health_bar.add_theme_stylebox_override("fill", fill_style)
		
		# Змінюємо колір залежно від рівня здоров'я
	if current_health == 100:
		fill_style.bg_color = Color(0.2, 0.8, 0.2) # Зелений (100)
	elif current_health >= 50:
		fill_style.bg_color = Color(0.9, 0.9, 0.2) # Жовтий (50 - 99)
	else:
		fill_style.bg_color = Color(0.9, 0.2, 0.2) # Червоний (1 - 49)


# --- ФУНКЦІЇ КРИСТАЛІВ ---
func add_crystal() -> void:
	crystal_sfx.play()
	collected_crystals += 1
	print("Кристал зібрано! Всього: ", collected_crystals)
	update_crystal_ui()
	if collected_crystals >= total_crystals:
		show_level_complete()

func show_level_complete() -> void:
	if not level_complete_label or level_complete_label.visible:
		return
	await get_tree().create_timer(1.5).timeout
	level_complete_label.visible = true
	complete_sfx.play()
	level_complete_label.scale = Vector2(0.5, 0.5)
	var tween := create_tween()
	tween.tween_property(level_complete_label, "scale", Vector2(1.2, 1.2), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(level_complete_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func update_crystal_ui() -> void:
	if crystals_remaining_label:
		var remaining := maxi(total_crystals - collected_crystals, 0)
		crystals_remaining_label.text = "%d ×" % remaining
