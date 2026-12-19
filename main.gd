extends Node3D

const CONCRETE = 0
const BRICK = 1
const STEEL = 2
const WOOD = 3
const TARGET = 4
const DARK = 5

const SPEED = 7.0
const JUMP_FORCE = 7.5
const GRAVITY = 19.0
const BLAST_RADIUS = 1.85
const MAX_DEBRIS = 90

const DIRS = [
    Vector3i(1, 0, 0),
    Vector3i(-1, 0, 0),
    Vector3i(0, 1, 0),
    Vector3i(0, -1, 0),
    Vector3i(0, 0, 1),
    Vector3i(0, 0, -1)
]

var grid: GridMap
var library: MeshLibrary

var blocks: Dictionary = {}
var targets: Dictionary = {}

var materials: Array = []
var debris: Array = []

var player: CharacterBody3D
var camera: Camera3D
var weapon: Node3D

var hud: Control
var info: Label
var objective: Label

var rng = RandomNumberGenerator.new()

var look_pitch = 0.0
var shoot_timer = 0.0
var recoil = 0.0
var shake = 0.0

var destroyed = 0
var completed = 0

var move_id = -1
var look_id = -1
var fire_id = -1

var stick_start = Vector2.ZERO
var stick_position = Vector2.ZERO
var stick_vector = Vector2.ZERO

var firing = false
var jump_request = false

var noise_texture: NoiseTexture2D


func _ready():
    rng.randomize()

    create_environment()
    create_materials()
    create_grid()
    create_map()
    create_player()
    create_weapon()
    create_hud()

    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ==========================================
# ОСВЕЩЕНИЕ И АТМОСФЕРА
# ==========================================

func create_environment():
    var world = WorldEnvironment.new()
    var env = Environment.new()

    var sky = Sky.new()
    var sky_material = ProceduralSkyMaterial.new()

    sky_material.sky_top_color = Color("#557b9e")
    sky_material.sky_horizon_color = Color("#d8d0b9")

    sky_material.ground_horizon_color = Color("#a3a49a")
    sky_material.ground_bottom_color = Color("#535b63")

    sky_material.sun_angle_max = 10.0
    sky_material.sun_curve = 0.12

    sky.sky_material = sky_material

    env.background_mode = Environment.BG_SKY
    env.sky = sky

    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.75

    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.12

    env.fog_enabled = true
    env.fog_light_color = Color("#afbec5")
    env.fog_density = 0.006

    world.environment = env
    add_child(world)

    var sun = DirectionalLight3D.new()

    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_color = Color("#ffe1b9")
    sun.light_energy = 1.8

    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 65.0
    sun.shadow_bias = 0.055

    add_child(sun)


# ==========================================
# МАТЕРИАЛЫ И ТЕКСТУРЫ
# ==========================================

func create_materials():
    var noise = FastNoiseLite.new()

    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.frequency = 0.065
    noise.fractal_octaves = 5

    noise_texture = NoiseTexture2D.new()
    noise_texture.width = 256
    noise_texture.height = 256
    noise_texture.seamless = true
    noise_texture.generate_mipmaps = true
    noise_texture.noise = noise

    materials = [
        make_material("#92938b", 0.0, 0.94),
        make_material("#9c4935", 0.0, 0.89),
        make_material("#60727a", 0.78, 0.36),
        make_material("#956337", 0.0, 0.82),
        make_material("#ffad14", 0.35, 0.40),
        make_material("#252e35", 0.68, 0.48)
    ]


func make_material(color: String, metal: float, rough: float):
    var mat = ShaderMaterial.new()

    mat.shader = preload("res://material.gdshader")

    mat.set_shader_parameter("base_color", Color(color))
    mat.set_shader_parameter("metal_amount", metal)
    mat.set_shader_parameter("surface_roughness", rough)
    mat.set_shader_parameter("detail_strength", 0.35)
    mat.set_shader_parameter("detail_texture", noise_texture)

    return mat


# ==========================================
# ВОКСЕЛЬНЫЙ МИР
# ==========================================

func create_grid():
    grid = GridMap.new()
    library = MeshLibrary.new()

    grid.cell_size = Vector3.ONE
    grid.cell_center_x = true
    grid.cell_center_y = true
    grid.cell_center_z = true
    grid.cell_octant_size = 8

    for i in range(materials.size()):
        var mesh = BoxMesh.new()

        mesh.size = Vector3.ONE
        mesh.material = materials[i]

        var shape = BoxShape3D.new()
        shape.size = Vector3.ONE

        library.create_item(i)
        library.set_item_mesh(i, mesh)

        library.set_item_shapes(
            i,
            [shape, Transform3D.IDENTITY]
        )

    grid.mesh_library = library
    add_child(grid)


func block(x: int, y: int, z: int, type: int):
    var p = Vector3i(x, y, z)

    blocks[p] = type
    grid.set_cell_item(p, type)


func remove_block(p: Vector3i):
    if not blocks.has(p):
        return

    blocks.erase(p)
    grid.set_cell_item(p, GridMap.INVALID_CELL_ITEM)

    destroyed += 1


func cell_center(p: Vector3i) -> Vector3:
    return grid.map_to_local(p)


# ==========================================
# КАРТА — ПРОМЫШЛЕННЫЙ ПОРТ
# ==========================================

func create_map():
    create_floor()
    create_water()

    create_tower(-12, -8, 6)
    create_tower(0, -17, 9)
    create_tower(12, -8, 7)

    create_warehouse(-19, 4)
    create_warehouse(10, 5)

    create_crates(-5, 2)
    create_crates(5, -2)
    create_crates(-14, -16)

    # Бетонные ограждения

    for x in range(-20, 21):
        if abs(x) > 3:
            block(x, 0, -24, CONCRETE)

    # Металлические столбы

    for z in range(-20, 19, 8):
        for y in range(4):
            block(-23, y, z, STEEL)
            block(22, y, z, STEEL)


func create_floor():
    var floor_body = StaticBody3D.new()

    add_child(floor_body)

    var mesh = MeshInstance3D.new()
    var box = BoxMesh.new()

    box.size = Vector3(50, 2, 52)
    box.material = materials[CONCRETE]

    mesh.mesh = box
    mesh.position = Vector3(0, -1, 0)

    floor_body.add_child(mesh)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()

    shape.size = box.size

    collision.shape = shape
    collision.position = mesh.position

    floor_body.add_child(collision)

    # Дорожная разметка

    for z in range(-22, 23, 5):
        for x in [-4, 4]:
            decorative_box(
                self,
                Vector3(x, 0.012, z),
                Vector3(0.13, 0.02, 2.8),
                TARGET
            )


func create_water():
    var water = MeshInstance3D.new()

    var plane = PlaneMesh.new()

    plane.size = Vector2(220, 220)
    plane.subdivide_width = 100
    plane.subdivide_depth = 100

    var mat = ShaderMaterial.new()
    mat.shader = preload("res://water.gdshader")

    plane.material = mat

    water.mesh = plane
    water.position.y = -1.55

    add_child(water)


func create_tower(cx: int, cz: int, height: int):
    # Несущие колонны

    for y in range(height):
        for dx in [-2, 2]:
            for dz in [-2, 2]:
                block(
                    cx + dx,
                    y,
                    cz + dz,
                    CONCRETE
                )

    # Верхняя платформа

    for x in range(-2, 3):
        for z in range(-2, 3):
            block(
                cx + x,
                height,
                cz + z,
                STEEL
            )

    # Техническое помещение

    for y in range(height + 1, height + 3):
        for x in range(-1, 2):
            for z in range(-1, 2):
                block(
                    cx + x,
                    y,
                    cz + z,
                    BRICK
                )

    # Цель задания

    var target_pos = Vector3i(
        cx,
        height + 3,
        cz
    )

    block(
        target_pos.x,
        target_pos.y,
        target_pos.z,
        TARGET
    )

    targets[target_pos] = true


func create_warehouse(cx: int, cz: int):
    for x in range(9):
        for z in range(7):
            for y in range(5):
                var wall = (
                    x == 0 or x == 8
                    or z == 0 or z == 6
                )

                if not wall:
                    continue

                # Ворота

                if z == 6 and x >= 3 and x <= 5 and y < 3:
                    continue

                # Оконные проёмы

                if y == 2 and z == 0 and x % 3 == 1:
                    continue

                var type = BRICK

                if y == 0:
                    type = CONCRETE

                block(cx + x, y, cz + z, type)

            block(cx + x, 5, cz + z, STEEL)


func create_crates(cx: int, cz: int):
    for x in range(3):
        for z in range(2):
            var h = rng.randi_range(1, 3)

            for y in range(h):
                block(cx + x, y, cz + z, WOOD)


# ==========================================
# ИГРОК
# ==========================================

func create_player():
    player = CharacterBody3D.new()

    add_child(player)

    player.position = Vector3(0, 1.1, 15)
    player.floor_snap_length = 0.2

    var collision = CollisionShape3D.new()
    var shape = CapsuleShape3D.new()

    shape.radius = 0.36
    shape.height = 1.8

    collision.shape = shape

    player.add_child(collision)

    camera = Camera3D.new()

    camera.position = Vector3(0, 0.65, 0)
    camera.fov = 78.0
    camera.near = 0.025
    camera.far = 180.0

    player.add_child(camera)

    camera.current = true


func create_weapon():
    weapon = Node3D.new()

    camera.add_child(weapon)

    weapon.position = Vector3(0.29, -0.26, -0.55)

    decorative_box(
        weapon,
        Vector3.ZERO,
        Vector3(0.22, 0.21, 0.56),
        DARK
    )

    decorative_box(
        weapon,
        Vector3(0, 0.035, -0.34),
        Vector3(0.14, 0.14, 0.32),
        STEEL
    )

    decorative_box(
        weapon,
        Vector3(0, -0.15, 0.08),
        Vector3(0.12, 0.22, 0.14),
        DARK
    )

    decorative_box(
        weapon,
        Vector3(0, 0.13, -0.05),
        Vector3(0.06, 0.06, 0.21),
        TARGET
    )

    decorative_box(
        weapon,
        Vector3(0, 0.04, -0.50),
        Vector3(0.18, 0.18, 0.08),
        DARK
    )


func decorative_box(
    parent: Node3D,
    pos: Vector3,
    size: Vector3,
    type: int
):
    var instance = MeshInstance3D.new()
    var mesh = BoxMesh.new()

    mesh.size = size
    mesh.material = materials[type]

    instance.mesh = mesh
    instance.position = pos

    parent.add_child(instance)

    return instance


# ==========================================
# ДВИЖЕНИЕ
# ==========================================

func _physics_process(delta):
    if not is_instance_valid(player):
        return

    var direction = Vector2(
        float(Input.is_physical_key_pressed(KEY_D))
        - float(Input.is_physical_key_pressed(KEY_A)),

        float(Input.is_physical_key_pressed(KEY_S))
        - float(Input.is_physical_key_pressed(KEY_W))
    )

    direction += stick_vector
    direction = direction.limit_length(1.0)

    var movement = (
        player.global_transform.basis
        * Vector3(direction.x, 0, direction.y)
    )

    var speed = SPEED

    if Input.is_physical_key_pressed(KEY_SHIFT):
        speed *= 1.45

    player.velocity.x = move_toward(
        player.velocity.x,
        movement.x * speed,
        35.0 * delta
    )

    player.velocity.z = move_toward(
        player.velocity.z,
        movement.z * speed,
        35.0 * delta
    )

    if not player.is_on_floor():
        player.velocity.y -= GRAVITY * delta

    if jump_request and player.is_on_floor():
        player.velocity.y = JUMP_FORCE

    jump_request = false

    player.move_and_slide()

    # Возвращение после падения в воду

    if player.position.y < -3:
        player.position = Vector3(0, 2, 15)
        player.velocity = Vector3.ZERO

    shoot_timer -= delta

    if firing and shoot_timer <= 0.0:
        shoot()
        shoot_timer = 0.42

    update_weapon(delta)
    update_hud()


func update_weapon(delta):
    recoil = move_toward(recoil, 0.0, delta * 0.9)
    shake = move_toward(shake, 0.0, delta * 0.6)

    var horizontal_speed = Vector2(
        player.velocity.x,
        player.velocity.z
    ).length()

    var time = Time.get_ticks_msec() * 0.009

    var bob = sin(time) * horizontal_speed * 0.002

    weapon.position = Vector3(
        0.29,
        -0.26 + bob,
        -0.55 + recoil
    )

    weapon.rotation.x = recoil * 1.4

    camera.position = Vector3(
        rng.randf_range(-shake, shake),
        0.65 + rng.randf_range(-shake, shake),
        0
    )


func rotate_camera(relative: Vector2):
    player.rotate_y(-relative.x * 0.0035)

    look_pitch -= relative.y * 0.0035

    look_pitch = clamp(
        look_pitch,
        deg_to_rad(-86),
        deg_to_rad(86)
    )

    camera.rotation.x = look_pitch


# ==========================================
# СТРЕЛЬБА
# ==========================================

func shoot():
    var origin = camera.global_position

    var direction = -camera.global_transform.basis.z

    var query = PhysicsRayQueryParameters3D.create(
        origin,
        origin + direction * 100.0
    )

    query.exclude = [player.get_rid()]

    var space = get_world_3d().direct_space_state
    var hit = space.intersect_ray(query)

    recoil = 0.16
    shake = 0.045

    muzzle_flash()

    if hit.is_empty():
        return

    var point: Vector3 = hit.position

    if hit.collider == grid:
        explode(point + direction * 0.22)

    elif hit.collider is RigidBody3D:
        hit.collider.apply_central_impulse(
            direction * 35.0
        )

        create_dust(point)

    else:
        create_dust(point)


func muzzle_flash():
    var flash = OmniLight3D.new()

    flash.light_color = Color("#ffae57")
    flash.light_energy = 5.0
    flash.omni_range = 3.5

    weapon.add_child(flash)

    flash.position = Vector3(0, 0, -0.6)

    get_tree().create_timer(0.055).timeout.connect(
        flash.queue_free
    )


# ==========================================
# РАЗРУШЕНИЕ
# ==========================================

func explode(point: Vector3):
    var removed: Array = []

    var center = grid.local_to_map(point)

    for x in range(-2, 3):
        for y in range(-2, 3):
            for z in range(-2, 3):
                var p = center + Vector3i(x, y, z)

                if not blocks.has(p):
                    continue

                var type = blocks[p]

                # Жёлтые модули нельзя
                # уничтожить прямым выстрелом.

                if type == TARGET:
                    continue

                var distance = cell_center(p).distance_to(point)

                var radius = BLAST_RADIUS

                if type == STEEL:
                    radius *= 0.76

                if type == WOOD:
                    radius *= 1.18

                if distance <= radius:
                    removed.append([p, type])

    for entry in removed:
        var p: Vector3i = entry[0]
        var type: int = entry[1]

        remove_block(p)

        if rng.randf() < 0.48:
            spawn_fragment(
                cell_center(p),
                type,
                point
            )

    create_dust(point)

    if not removed.is_empty():
        check_support()


# ==========================================
# РАСЧЁТ ПРОЧНОСТИ ЗДАНИЙ
# ==========================================

func check_support():
    var supported: Dictionary = {}
    var queue: Array = []

    # Все блоки, стоящие на земле,
    # считаются опорами.

    for p in blocks.keys():
        if p.y == 0:
            supported[p] = true
            queue.append(p)

    var index = 0

    # Поиск связанных с землёй блоков.

    while index < queue.size():
        var current: Vector3i = queue[index]
        index += 1

        for direction in DIRS:
            var neighbour = current + direction

            if not blocks.has(neighbour):
                continue

            if supported.has(neighbour):
                continue

            supported[neighbour] = true
            queue.append(neighbour)

    var unsupported: Dictionary = {}

    for p in blocks.keys():
        if not supported.has(p):
            unsupported[p] = true

    # Собираем отдельные падающие конструкции.

    while not unsupported.is_empty():
        var first = unsupported.keys()[0]

        var component: Array = [first]

        unsupported.erase(first)

        var i = 0

        while i < component.size():
            var current: Vector3i = component[i]

            i += 1

            for direction in DIRS:
                var next = current + direction

                if unsupported.has(next):
                    unsupported.erase(next)
                    component.append(next)

        collapse_component(component)


func collapse_component(component: Array):
    var groups: Dictionary = {}

    # Разделение больших конструкций
    # на физические фрагменты 3x3x3.

    for p in component:
        var region = Vector3i(
            floori(p.x / 3.0),
            floori(p.y / 3.0),
            floori(p.z / 3.0)
        )

        if not groups.has(region):
            groups[region] = []

        groups[region].append(
            [p, blocks[p]]
        )

        if targets.has(p):
            targets.erase(p)
            completed += 1

        remove_block(p)

    for group in groups.values():
        spawn_cluster(group)


# ==========================================
# ФИЗИКА ОБЛОМКОВ
# ==========================================

func spawn_cluster(group: Array):
    if group.is_empty():
        return

    var body = RigidBody3D.new()

    body.mass = max(1.0, group.size() * 2.2)

    body.angular_damp = 0.5
    body.linear_damp = 0.12
    body.can_sleep = true

    var center = Vector3.ZERO

    for entry in group:
        center += cell_center(entry[0])

    center /= float(group.size())

    add_child(body)

    body.global_position = center

    for entry in group:
        var p: Vector3i = entry[0]
        var type: int = entry[1]

        var offset = cell_center(p) - center

        var mesh = MeshInstance3D.new()

        mesh.mesh = library.get_item_mesh(type)
        mesh.position = offset

        body.add_child(mesh)

        var collision = CollisionShape3D.new()
        var shape = BoxShape3D.new()

        shape.size = Vector3.ONE * 0.97

        collision.shape = shape
        collision.position = offset

        body.add_child(collision)

    body.angular_velocity = Vector3(
        rng.randf_range(-0.5, 0.5),
        rng.randf_range(-0.3, 0.3),
        rng.randf_range(-0.5, 0.5)
    )

    register_debris(body, 24.0)


func spawn_fragment(
    pos: Vector3,
    type: int,
    explosion: Vector3
):
    var body = RigidBody3D.new()

    body.mass = 0.65
    body.can_sleep = true

    add_child(body)

    body.global_position = pos

    var size = Vector3(
        rng.randf_range(0.22, 0.55),
        rng.randf_range(0.20, 0.48),
        rng.randf_range(0.20, 0.55)
    )

    decorative_box(
        body,
        Vector3.ZERO,
        size,
        type
    )

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()

    shape.size = size

    collision.shape = shape

    body.add_child(collision)

    var direction = (pos - explosion).normalized()

    direction += Vector3(
        rng.randf_range(-0.4, 0.4),
        0.55,
        rng.randf_range(-0.4, 0.4)
    )

    body.apply_central_impulse(
        direction * rng.randf_range(3.0, 7.0)
    )

    body.angular_velocity = Vector3(
        rng.randf_range(-8, 8),
        rng.randf_range(-8, 8),
        rng.randf_range(-8, 8)
    )

    register_debris(body, 10.0)


func register_debris(body: RigidBody3D, lifetime: float):
    debris.append(body)

    while debris.size() > MAX_DEBRIS:
        var old = debris.pop_front()

        if is_instance_valid(old):
            old.queue_free()

    get_tree().create_timer(lifetime).timeout.connect(
        func():
            if is_instance_valid(body):
                debris.erase(body)
                body.queue_free()
    )


# ==========================================
# ЭФФЕКТЫ ПЫЛИ
# ==========================================

func create_dust(pos: Vector3):
    var particles = GPUParticles3D.new()

    particles.amount = 28
    particles.lifetime = 0.85
    particles.one_shot = true
    particles.explosiveness = 0.95

    var process = ParticleProcessMaterial.new()

    process.direction = Vector3.UP
    process.spread = 165.0

    process.initial_velocity_min = 1.2
    process.initial_velocity_max = 4.5

    process.gravity = Vector3(0, -3.8, 0)

    process.scale_min = 0.05
    process.scale_max = 0.23

    var gradient = Gradient.new()

    gradient.set_color(
        0,
        Color(0.66, 0.59, 0.48, 0.8)
    )

    gradient.set_color(
        1,
        Color(0.55, 0.54, 0.50, 0.0)
    )

    var gradient_texture = GradientTexture1D.new()
    gradient_texture.gradient = gradient

    process.color_ramp = gradient_texture

    var mesh = BoxMesh.new()
    mesh.size = Vector3.ONE

    var material = StandardMaterial3D.new()

    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.vertex_color_use_as_albedo = true
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    mesh.material = material

    particles.process_material = process
    particles.draw_pass_1 = mesh

    add_child(particles)

    particles.global_position = pos
    particles.emitting = true

    get_tree().create_timer(1.3).timeout.connect(
        particles.queue_free
    )


# ==========================================
# ИНТЕРФЕЙС
# ==========================================

func create_hud():
    var layer = CanvasLayer.new()

    add_child(layer)

    hud = Control.new()

    layer.add_child(hud)

    hud.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hud.draw.connect(draw_hud)

    objective = Label.new()

    objective.position = Vector2(32, 23)

    objective.add_theme_font_size_override(
        "font_size",
        24
    )

    objective.add_theme_color_override(
        "font_color",
        Color("#ffbd42")
    )

    hud.add_child(objective)

    info = Label.new()

    info.position = Vector2(32, 60)

    info.add_theme_font_size_override(
        "font_size",
        17
    )

    hud.add_child(info)


func update_hud():
    objective.text = "ОБРУШИТЬ БАШНИ   %d / 3" % completed

    info.text = (
        "Разрушено: %d   |   FPS: %d"
        % [destroyed, Engine.get_frames_per_second()]
    )

    if completed >= 3:
        objective.text = "ЗАДАНИЕ ВЫПОЛНЕНО!"

    hud.queue_redraw()


func draw_hud():
    var size = hud.size
    var center = size * 0.5

    var white = Color(1, 1, 1, 0.92)
    var orange = Color("#ffad35")

    # Прицел

    hud.draw_line(
        center + Vector2(-13, 0),
        center + Vector2(-5, 0),
        white,
        2
    )

    hud.draw_line(
        center + Vector2(5, 0),
        center + Vector2(13, 0),
        white,
        2
    )

    hud.draw_line(
        center + Vector2(0, -13),
        center + Vector2(0, -5),
        white,
        2
    )

    hud.draw_line(
        center + Vector2(0, 5),
        center + Vector2(0, 13),
        white,
        2
    )

    hud.draw_circle(center, 2, orange)

    # Подложка задания

    hud.draw_rect(
        Rect2(16, 14, 390, 78),
        Color(0.025, 0.035, 0.05, 0.54)
    )

    # Кнопка перезапуска

    hud.draw_circle(
        Vector2(size.x - 50, 48),
        29,
        Color(0, 0, 0, 0.45)
    )

    hud.draw_string(
        ThemeDB.fallback_font,
        Vector2(size.x - 60, 56),
        "R",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        24,
        white
    )

    if not OS.has_feature("mobile"):
        return

    # Джойстик

    var base = Vector2(158, size.y - 155)

    if move_id != -1:
        base = stick_start

    hud.draw_circle(
        base,
        95,
        Color(0.05, 0.07, 0.09, 0.35)
    )

    hud.draw_arc(
        base,
        95,
        0,
        TAU,
        64,
        Color(1, 1, 1, 0.32),
        3
    )

    hud.draw_circle(
        base + stick_vector * 67,
        37,
        Color(1, 1, 1, 0.42)
    )

    # Стрельба

    var fire_pos = Vector2(
        size.x - 125,
        size.y - 135
    )

    hud.draw_circle(
        fire_pos,
        77,
        Color(0.9, 0.27, 0.05, 0.55)
    )

    hud.draw_arc(
        fire_pos,
        68,
        0,
        TAU,
        64,
        orange,
        3
    )

    hud.draw_string(
        ThemeDB.fallback_font,
        fire_pos + Vector2(-37, 8),
        "ОГОНЬ",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        22,
        white
    )

    # Прыжок

    var jump_pos = Vector2(
        size.x - 280,
        size.y - 110
    )

    hud.draw_circle(
        jump_pos,
        53,
        Color(0.08, 0.12, 0.16, 0.55)
    )

    hud.draw_string(
        ThemeDB.fallback_font,
        jump_pos + Vector2(-39, 6),
        "ПРЫЖОК",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        17,
        white
    )


# ==========================================
# УПРАВЛЕНИЕ ANDROID И ПК
# ==========================================

func _input(event):
    if not is_instance_valid(hud):
        return

    var size = hud.size

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.keycode == KEY_SPACE:
                jump_request = true

            if event.keycode == KEY_R:
                get_tree().reload_current_scene()

            if event.keycode == KEY_ESCAPE:
                Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    if event is InputEventMouseMotion:
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            rotate_camera(event.relative)

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

            firing = event.pressed

    if event is InputEventScreenTouch:
        var pos = event.position

        if event.pressed:
            var fire_pos = Vector2(
                size.x - 125,
                size.y - 135
            )

            var jump_pos = Vector2(
                size.x - 280,
                size.y - 110
            )

            var restart_pos = Vector2(
                size.x - 50,
                48
            )

            if pos.distance_to(restart_pos) < 40:
                get_tree().reload_current_scene()
                return

            if pos.distance_to(fire_pos) < 88:
                fire_id = event.index
                firing = true
                return

            if pos.distance_to(jump_pos) < 67:
                jump_request = true
                return

            if pos.x < size.x * 0.42 and move_id == -1:
                move_id = event.index

                stick_start = pos
                stick_position = pos

                return

            if look_id == -1:
                look_id = event.index

        else:
            if event.index == move_id:
                move_id = -1
                stick_vector = Vector2.ZERO

            if event.index == look_id:
                look_id = -1

            if event.index == fire_id:
                fire_id = -1
                firing = false

    if event is InputEventScreenDrag:
        if event.index == move_id:
            stick_position = event.position

            stick_vector = (
                (stick_position - stick_start) / 85.0
            ).limit_length(1.0)

        elif event.index == look_id:
            rotate_camera(event.relative)