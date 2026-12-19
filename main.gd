extends Node3D

# ==========================================
# DESTRUCTION — OPEN CITY
# GODOT 4.4
# ==========================================

const CONCRETE = 0
const BRICK = 1
const STEEL = 2
const WOOD = 3
const TARGET = 4
const DARK = 5

const SPEED = 6.5
const RUN_SPEED = 10.0
const JUMP_FORCE = 7.5
const GRAVITY = 19.0

const BLAST_RADIUS = 1.85
const MAX_DEBRIS = 80

const TOOL_HAMMER = 0
const TOOL_CANNON = 1

const DIRS = [
    Vector3i(1, 0, 0),
    Vector3i(-1, 0, 0),
    Vector3i(0, 1, 0),
    Vector3i(0, -1, 0),
    Vector3i(0, 0, 1),
    Vector3i(0, 0, -1)
]

# ==========================================
# МИР
# ==========================================

var city

var grid: GridMap
var library: MeshLibrary

var blocks: Dictionary = {}
var targets: Dictionary = {}

var materials: Array = []
var debris: Array = []

var noise_texture: NoiseTexture2D

var rng = RandomNumberGenerator.new()

var sun: DirectionalLight3D
var environment: Environment

# ==========================================
# ИГРОК
# ==========================================

var player: CharacterBody3D
var camera: Camera3D

var weapon: Node3D
var hammer: Node3D
var cannon: Node3D

var look_pitch = 0.0

var current_tool = TOOL_CANNON

var firing = false
var jump_request = false
var running = false

var shoot_timer = 0.0
var recoil = 0.0
var shake = 0.0
var walk_time = 0.0
var swing = 0.0

var destroyed = 0
var completed = 0

# ==========================================
# МОБИЛЬНОЕ УПРАВЛЕНИЕ
# ==========================================

var move_id = -1
var look_id = -1
var fire_id = -1
var run_id = -1

var stick_start = Vector2.ZERO
var stick_vector = Vector2.ZERO

# ==========================================
# ИНТЕРФЕЙС
# ==========================================

var hud: Control

var info: Label
var objective: Label
var tool_label: Label
var speed_label: Label
var hint_label: Label

var hud_timer = 0.0

var message_timer = 0.0
var current_message = ""

# ==========================================
# ЗАПУСК
# ==========================================

func _ready():

    rng.randomize()

    create_environment()

    create_materials()

    create_grid()

    create_player()

    create_weapon()

    create_map()

    create_hud()

    show_message(
        "Свободный режим — исследуйте город",
        5.0
    )

    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ==========================================
# ОСВЕЩЕНИЕ
# ==========================================

func create_environment():

    var world = WorldEnvironment.new()

    environment = Environment.new()

    var sky = Sky.new()
    var sky_material = ProceduralSkyMaterial.new()

    sky_material.sky_top_color = Color("#527da6")

    sky_material.sky_horizon_color = Color(
        "#d0d8d8"
    )

    sky_material.ground_horizon_color = Color(
        "#acb0ab"
    )

    sky_material.ground_bottom_color = Color(
        "#50565b"
    )

    sky_material.sun_angle_max = 8.0
    sky_material.sun_curve = 0.11

    sky.sky_material = sky_material

    environment.background_mode = Environment.BG_SKY
    environment.sky = sky

    environment.ambient_light_source = (
        Environment.AMBIENT_SOURCE_SKY
    )

    environment.ambient_light_energy = 0.85

    environment.tonemap_mode = (
        Environment.TONE_MAPPER_FILMIC
    )

    environment.tonemap_exposure = 1.05

    environment.fog_enabled = true

    environment.fog_light_color = Color(
        "#b7c6d2"
    )

    environment.fog_density = 0.0035

    environment.adjustment_enabled = true

    environment.adjustment_brightness = 1.0
    environment.adjustment_contrast = 1.07
    environment.adjustment_saturation = 1.04

    world.environment = environment

    add_child(world)

    sun = DirectionalLight3D.new()

    sun.rotation_degrees = Vector3(
        -36,
        -38,
        0
    )

    sun.light_color = Color("#ffe6c6")
    sun.light_energy = 1.65

    sun.shadow_enabled = true

    sun.directional_shadow_max_distance = 85.0
    sun.shadow_bias = 0.055

    add_child(sun)


# ==========================================
# МАТЕРИАЛЫ
# ==========================================

func create_materials():

    var noise = FastNoiseLite.new()

    noise.noise_type = (
        FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    )

    noise.frequency = 0.065
    noise.fractal_octaves = 5

    noise_texture = NoiseTexture2D.new()

    noise_texture.width = 256
    noise_texture.height = 256

    noise_texture.seamless = true
    noise_texture.generate_mipmaps = true

    noise_texture.noise = noise

    materials = [

        make_material(
            "#989991",
            0.0,
            0.95
        ),

        make_material(
            "#a1503a",
            0.0,
            0.86
        ),

        make_material(
            "#687882",
            0.76,
            0.38
        ),

        make_material(
            "#966539",
            0.0,
            0.84
        ),

        make_material(
            "#ffad19",
            0.35,
            0.43
        ),

        make_material(
            "#252d34",
            0.65,
            0.46
        )
    ]


func make_material(
    color: String,
    metal: float,
    roughness: float
) -> ShaderMaterial:

    var mat = ShaderMaterial.new()

    mat.shader = preload(
        "res://material.gdshader"
    )

    mat.set_shader_parameter(
        "base_color",
        Color(color)
    )

    mat.set_shader_parameter(
        "metal_amount",
        metal
    )

    mat.set_shader_parameter(
        "surface_roughness",
        roughness
    )

    mat.set_shader_parameter(
        "detail_strength",
        0.36
    )

    mat.set_shader_parameter(
        "detail_texture",
        noise_texture
    )

    return mat


# ==========================================
# ВОКСЕЛЬНАЯ СИСТЕМА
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

        library.set_item_mesh(
            i,
            mesh
        )

        library.set_item_shapes(
            i,
            [
                shape,
                Transform3D.IDENTITY
            ]
        )

    grid.mesh_library = library

    add_child(grid)


func block(
    x: int,
    y: int,
    z: int,
    type: int
):

    var p = Vector3i(x, y, z)

    blocks[p] = type

    grid.set_cell_item(
        p,
        type
    )


func remove_block(p: Vector3i):

    if not blocks.has(p):
        return

    blocks.erase(p)

    grid.set_cell_item(
        p,
        GridMap.INVALID_CELL_ITEM
    )

    destroyed += 1


func cell_center(
    p: Vector3i
) -> Vector3:

    return grid.map_to_local(p)


# ==========================================
# ГОРОД
# ==========================================

func create_map():

    city = preload(
        "res://city.gd"
    ).new()

    add_child(city)

    city.build(self)

    create_metro_access()


# Небольшой соединительный участок
# между тротуаром и верхом спуска в метро.

func create_metro_access():

    if city == null:
        return

    city.static_box(
        Vector3(26.7, -0.1, -25.3),
        Vector3(3.5, 0.2, 2.6),
        city.pavement_mat
    )


# ==========================================
# ПРОМЫШЛЕННЫЙ РАЙОН
# ==========================================

func create_tower(
    cx: int,
    cz: int,
    height: int
):

    for y in range(height):

        for dx in [-2, 2]:

            for dz in [-2, 2]:

                block(
                    cx + dx,
                    y,
                    cz + dz,
                    CONCRETE
                )

    # Перекрытие

    for x in range(-2, 3):

        for z in range(-2, 3):

            block(
                cx + x,
                height,
                cz + z,
                STEEL
            )

    # Верхнее помещение

    for y in range(
        height + 1,
        height + 3
    ):

        for x in range(-1, 2):

            for z in range(-1, 2):

                block(
                    cx + x,
                    y,
                    cz + z,
                    BRICK
                )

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


func create_warehouse(
    cx: int,
    cz: int
):

    for x in range(9):

        for z in range(7):

            for y in range(5):

                var wall = (
                    x == 0
                    or x == 8
                    or z == 0
                    or z == 6
                )

                if not wall:
                    continue

                # Ворота

                if (
                    z == 6
                    and x >= 3
                    and x <= 5
                    and y < 3
                ):
                    continue

                # Окна

                if (
                    y == 2
                    and z == 0
                    and x % 3 == 1
                ):
                    continue

                var type = BRICK

                if y == 0:
                    type = CONCRETE

                if x == 0 or x == 8:

                    if z == 0 or z == 6:
                        type = CONCRETE

                block(
                    cx + x,
                    y,
                    cz + z,
                    type
                )

            # Металлическая крыша

            block(
                cx + x,
                5,
                cz + z,
                STEEL
            )


func create_crates(
    cx: int,
    cz: int
):

    for x in range(3):

        for z in range(2):

            var height = rng.randi_range(
                1,
                3
            )

            for y in range(height):

                block(
                    cx + x,
                    y,
                    cz + z,
                    WOOD
                )


# ==========================================
# ИГРОК
# ==========================================

func create_player():

    player = CharacterBody3D.new()

    add_child(player)

    player.position = Vector3(
        0,
        1.2,
        15
    )

    player.floor_snap_length = 0.35

    player.floor_max_angle = deg_to_rad(
        50.0
    )

    var collision = CollisionShape3D.new()

    var shape = CapsuleShape3D.new()

    shape.radius = 0.36
    shape.height = 1.8

    collision.shape = shape

    player.add_child(collision)

    camera = Camera3D.new()

    camera.position = Vector3(
        0,
        0.65,
        0
    )

    camera.fov = 78.0
    camera.near = 0.025
    camera.far = 260.0

    player.add_child(camera)

    camera.current = true


# ==========================================
# СОЗДАНИЕ ОБЪЕКТОВ
# ==========================================

func decorative_box(
    parent: Node3D,
    pos: Vector3,
    size: Vector3,
    type: int
) -> MeshInstance3D:

    var instance = MeshInstance3D.new()

    var mesh = BoxMesh.new()

    mesh.size = size
    mesh.material = materials[type]

    instance.mesh = mesh

    instance.position = pos

    parent.add_child(instance)

    return instance


func decorative_cylinder(
    parent: Node3D,
    pos: Vector3,
    radius: float,
    height: float,
    type: int
) -> MeshInstance3D:

    var instance = MeshInstance3D.new()

    var mesh = CylinderMesh.new()

    mesh.top_radius = radius
    mesh.bottom_radius = radius

    mesh.height = height

    mesh.radial_segments = 16

    mesh.material = materials[type]

    instance.mesh = mesh
    instance.position = pos

    parent.add_child(instance)

    return instance


# ==========================================
# ИНСТРУМЕНТЫ
# ==========================================

func create_weapon():

    weapon = Node3D.new()

    camera.add_child(weapon)

    weapon.position = Vector3(
        0.29,
        -0.26,
        -0.55
    )

    create_cannon()

    create_hammer()

    update_tool_visibility()


func create_cannon():

    cannon = Node3D.new()

    weapon.add_child(cannon)

    # Корпус инструмента

    decorative_box(
        cannon,
        Vector3.ZERO,
        Vector3(0.22, 0.21, 0.52),
        DARK
    )

    # Металлическая передняя часть

    var barrel = decorative_cylinder(
        cannon,
        Vector3(0, 0.025, -0.36),
        0.075,
        0.35,
        STEEL
    )

    barrel.rotation.x = PI * 0.5

    # Рукоятка

    var grip = decorative_box(
        cannon,
        Vector3(0, -0.17, 0.08),
        Vector3(0.12, 0.24, 0.14),
        DARK
    )

    grip.rotation.x = -0.15

    # Прицел

    decorative_box(
        cannon,
        Vector3(0, 0.13, -0.05),
        Vector3(0.065, 0.065, 0.21),
        TARGET
    )

    # Передняя насадка

    var front = decorative_cylinder(
        cannon,
        Vector3(0, 0.025, -0.52),
        0.094,
        0.09,
        DARK
    )

    front.rotation.x = PI * 0.5

    # Боковые детали

    for side in [-1, 1]:

        decorative_box(
            cannon,
            Vector3(
                side * 0.115,
                0.015,
                -0.03
            ),
            Vector3(
                0.025,
                0.11,
                0.31
            ),
            STEEL
        )

        for i in range(4):

            decorative_box(
                cannon,
                Vector3(
                    side * 0.13,
                    0.015,
                    -0.13 + i * 0.065
                ),
                Vector3(
                    0.015,
                    0.065,
                    0.025
                ),
                DARK
            )


func create_hammer():

    hammer = Node3D.new()

    weapon.add_child(hammer)

    hammer.position = Vector3(
        0.04,
        -0.04,
        0
    )

    hammer.rotation.z = -0.22

    # Деревянная рукоятка

    decorative_cylinder(
        hammer,
        Vector3(0, 0.01, 0),
        0.035,
        0.84,
        WOOD
    )

    # Резиновая накладка

    decorative_cylinder(
        hammer,
        Vector3(0, -0.24, 0),
        0.041,
        0.29,
        DARK
    )

    # Металлическая головка

    decorative_box(
        hammer,
        Vector3(0, 0.39, 0),
        Vector3(0.36, 0.15, 0.15),
        STEEL
    )

    for side in [-1, 1]:

        decorative_box(
            hammer,
            Vector3(
                side * 0.18,
                0.39,
                0
            ),
            Vector3(
                0.045,
                0.16,
                0.16
            ),
            DARK
        )


func update_tool_visibility():

    if hammer != null:
        hammer.visible = current_tool == TOOL_HAMMER

    if cannon != null:
        cannon.visible = current_tool == TOOL_CANNON


func switch_tool():

    if is_driving():
        return

    if current_tool == TOOL_CANNON:
        current_tool = TOOL_HAMMER
        show_message("Кувалда", 1.2)
    else:
        current_tool = TOOL_CANNON
        show_message("Разрушительная пушка", 1.2)

    recoil = 0.0
    swing = 0.0

    update_tool_visibility()


# ==========================================
# ОСНОВНОЙ ЦИКЛ
# ==========================================

func _physics_process(delta):

    if not is_instance_valid(player):
        return

    shoot_timer = max(
        shoot_timer - delta,
        0.0
    )

    message_timer = max(
        message_timer - delta,
        0.0
    )

    if is_driving():

        city.drive(delta)

        if city.active_car.global_position.y < -18.0:

            city.active_car.global_position = Vector3(
                3.2,
                2.0,
                10.0
            )

            city.active_car.rotation = Vector3.ZERO

            city.active_car.linear_velocity = (
                Vector3.ZERO
            )

            city.active_car.angular_velocity = (
                Vector3.ZERO
            )

        update_hud_timer(delta)

        return

    update_player_movement(delta)

    if player.global_position.y < -18.0:
        respawn_player()

    if (
        abs(player.global_position.x) > 180.0
        or abs(player.global_position.z) > 200.0
    ):
        respawn_player()

    if firing and shoot_timer <= 0.0:
        use_tool()

    update_weapon(delta)

    update_hud_timer(delta)


# ==========================================
# ДВИЖЕНИЕ ИГРОКА
# ==========================================

func update_player_movement(delta):

    var keyboard = Vector2(

        float(
            Input.is_physical_key_pressed(KEY_D)
        )
        - float(
            Input.is_physical_key_pressed(KEY_A)
        ),

        float(
            Input.is_physical_key_pressed(KEY_S)
        )
        - float(
            Input.is_physical_key_pressed(KEY_W)
        )
    )

    var direction = keyboard + stick_vector

    direction = direction.limit_length(1.0)

    var movement = (
        player.global_transform.basis
        * Vector3(
            direction.x,
            0,
            direction.y
        )
    )

    var speed = SPEED

    if (
        running
        or Input.is_physical_key_pressed(KEY_SHIFT)
    ):
        speed = RUN_SPEED

    var acceleration = 34.0

    if not player.is_on_floor():
        acceleration = 11.0

    player.velocity.x = move_toward(
        player.velocity.x,
        movement.x * speed,
        acceleration * delta
    )

    player.velocity.z = move_toward(
        player.velocity.z,
        movement.z * speed,
        acceleration * delta
    )

    if not player.is_on_floor():

        player.velocity.y -= GRAVITY * delta

    elif player.velocity.y < 0.0:

        player.velocity.y = -0.2

    if jump_request and player.is_on_floor():

        player.velocity.y = JUMP_FORCE

    jump_request = false

    player.move_and_slide()

    push_small_objects()


func push_small_objects():

    for i in range(
        player.get_slide_collision_count()
    ):

        var collision = (
            player.get_slide_collision(i)
        )

        var body = collision.get_collider()

        if body is RigidBody3D:

            if body.mass > 40.0:
                continue

            var direction = (
                -collision.get_normal()
            )

            direction.y = 0.0

            body.apply_central_impulse(
                direction * 0.6
            )


func respawn_player():

    player.global_position = Vector3(
        0,
        1.5,
        15
    )

    player.velocity = Vector3.ZERO

    look_pitch = 0.0

    camera.rotation = Vector3.ZERO

    firing = false
    jump_request = false

    show_message(
        "Возвращение в город",
        2.0
    )


# ==========================================
# КАМЕРА
# ==========================================

func rotate_camera(relative: Vector2):

    if is_driving():
        return

    var sensitivity = 0.0032

    player.rotate_y(
        -relative.x * sensitivity
    )

    look_pitch -= relative.y * sensitivity

    look_pitch = clamp(
        look_pitch,
        deg_to_rad(-86.0),
        deg_to_rad(86.0)
    )

    camera.rotation.x = look_pitch


func update_weapon(delta):

    recoil = move_toward(
        recoil,
        0.0,
        delta * 0.95
    )

    shake = move_toward(
        shake,
        0.0,
        delta * 0.65
    )

    swing = move_toward(
        swing,
        0.0,
        delta * 2.8
    )

    var horizontal_speed = Vector2(
        player.velocity.x,
        player.velocity.z
    ).length()

    var movement_factor = clamp(
        horizontal_speed / SPEED,
        0.0,
        1.5
    )

    if not player.is_on_floor():
        movement_factor = 0.0

    walk_time += delta * (
        7.0 + horizontal_speed * 0.6
    )

    var bob_y = (
        sin(walk_time)
        * movement_factor
        * 0.016
    )

    var bob_x = (
        cos(walk_time * 0.5)
        * movement_factor
        * 0.017
    )

    weapon.position = Vector3(
        0.29 + bob_x,
        -0.26 + bob_y,
        -0.55 + recoil
    )

    weapon.rotation.x = recoil * 1.3

    if current_tool == TOOL_HAMMER:

        weapon.rotation.x -= (
            sin(swing * PI)
            * 1.15
        )

    camera.position = Vector3(

        rng.randf_range(
            -shake,
            shake
        ),

        0.65
        + bob_y * 0.7
        + rng.randf_range(
            -shake,
            shake
        ),

        0
    )

    var target_fov = 78.0

    if running and horizontal_speed > 7.0:
        target_fov = 84.0

    camera.fov = lerp(
        camera.fov,
        target_fov,
        min(delta * 7.0, 1.0)
    )


# ==========================================
# ИСПОЛЬЗОВАНИЕ ИНСТРУМЕНТА
# ==========================================

func use_tool():

    if current_tool == TOOL_HAMMER:

        shoot_timer = 0.55

        hammer_hit()

    else:

        shoot_timer = 0.42

        shoot()


func get_aim_hit(
    distance: float
) -> Dictionary:

    var origin = camera.global_position

    var direction = (
        -camera.global_transform.basis.z
    )

    var query = (
        PhysicsRayQueryParameters3D.create(
            origin,
            origin + direction * distance
        )
    )

    query.exclude = [
        player.get_rid()
    ]

    var space = (
        get_world_3d().direct_space_state
    )

    return space.intersect_ray(query)


func hammer_hit():

    swing = 1.0

    var hit = get_aim_hit(3.5)

    if hit.is_empty():
        return

    var point: Vector3 = hit.position

    var direction = (
        -camera.global_transform.basis.z
    )

    shake = 0.025

    if hit.collider == grid:

        var p = grid.local_to_map(
            point + direction * 0.08
        )

        if blocks.has(p):

            var type = blocks[p]

            if type == TARGET:
                return

            if type == STEEL:

                create_dust(point)

                show_message(
                    "Металл слишком прочный",
                    1.2
                )

                return

            remove_block(p)

            spawn_fragment(
                cell_center(p),
                type,
                point
            )

            create_dust(point)

            check_support()

    elif hit.collider is RigidBody3D:

        hit.collider.apply_central_impulse(
            direction * 9.0
        )

        create_dust(point)

    else:

        create_dust(point)


func shoot():

    var hit = get_aim_hit(100.0)

    var direction = (
        -camera.global_transform.basis.z
    )

    recoil = 0.16
    shake = 0.045

    muzzle_flash()

    if hit.is_empty():
        return

    var point: Vector3 = hit.position

    if hit.collider == grid:

        explode(
            point + direction * 0.22
        )

    elif hit.collider is RigidBody3D:

        var body = hit.collider

        var force = min(
            body.mass * 5.0,
            3500.0
        )

        body.apply_impulse(
            direction * force,
            point - body.global_position
        )

        create_dust(point)

    else:

        create_dust(point)


func muzzle_flash():

    var flash = OmniLight3D.new()

    flash.light_color = Color("#ffb363")

    flash.light_energy = 4.5

    flash.omni_range = 3.0

    flash.shadow_enabled = false

    weapon.add_child(flash)

    flash.position = Vector3(
        0,
        0,
        -0.65
    )

    get_tree().create_timer(
        0.055
    ).timeout.connect(
        flash.queue_free
    )


# ==========================================
# ВОКСЕЛЬНОЕ РАЗРУШЕНИЕ
# ==========================================

func explode(point: Vector3):

    var removed: Array = []

    var center = grid.local_to_map(point)

    for x in range(-3, 4):

        for y in range(-3, 4):

            for z in range(-3, 4):

                var p = (
                    center + Vector3i(x, y, z)
                )

                if not blocks.has(p):
                    continue

                var type = blocks[p]

                if type == TARGET:
                    continue

                var distance = (
                    cell_center(p).distance_to(
                        point
                    )
                )

                var radius = BLAST_RADIUS

                match type:

                    STEEL:
                        radius *= 0.72

                    WOOD:
                        radius *= 1.32

                    BRICK:
                        radius *= 1.12

                    CONCRETE:
                        radius *= 0.95

                if distance <= radius:

                    removed.append(
                        [p, type]
                    )

    for entry in removed:

        var p: Vector3i = entry[0]
        var type: int = entry[1]

        remove_block(p)

        if rng.randf() < 0.45:

            spawn_fragment(
                cell_center(p),
                type,
                point
            )

    create_dust(point)

    if not removed.is_empty():

        check_support()

        apply_explosion_impulse(point)


func apply_explosion_impulse(
    point: Vector3
):

    for body in debris:

        if not is_instance_valid(body):
            continue

        var distance = (
            body.global_position.distance_to(
                point
            )
        )

        if distance > 5.0:
            continue

        var direction = (
            body.global_position - point
        ).normalized()

        direction.y += 0.35

        var strength = (
            1.0 - distance / 5.0
        ) * 6.0

        body.apply_central_impulse(
            direction
            * strength
            * min(body.mass, 4.0)
        )


# ==========================================
# ПРОВЕРКА НЕСУЩИХ КОНСТРУКЦИЙ
# ==========================================

func check_support():

    var supported: Dictionary = {}

    var queue: Array = []

    # Опоры на земле

    for p in blocks.keys():

        if p.y == 0:

            supported[p] = true

            queue.append(p)

    var index = 0

    # Поиск соединённых блоков

    while index < queue.size():

        var current: Vector3i = queue[index]

        index += 1

        for direction in DIRS:

            var neighbour = (
                current + direction
            )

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

    # Выделение независимых конструкций

    while not unsupported.is_empty():

        var first = unsupported.keys()[0]

        var component: Array = [first]

        unsupported.erase(first)

        var i = 0

        while i < component.size():

            var current: Vector3i = (
                component[i]
            )

            i += 1

            for direction in DIRS:

                var neighbour = (
                    current + direction
                )

                if unsupported.has(neighbour):

                    unsupported.erase(
                        neighbour
                    )

                    component.append(
                        neighbour
                    )

        collapse_component(component)


func collapse_component(
    component: Array
):

    var groups: Dictionary = {}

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

            show_message(
                "Конструкция обрушена",
                2.5
            )

        remove_block(p)

    for group in groups.values():

        spawn_cluster(group)

    if component.size() > 15:

        shake = max(
            shake,
            0.065
        )


# ==========================================
# ФИЗИКА ОБЛОМКОВ
# ==========================================

func material_mass(
    type: int
) -> float:

    match type:

        WOOD:
            return 0.8

        STEEL:
            return 5.0

        BRICK:
            return 1.8

        CONCRETE:
            return 2.6

        _:
            return 1.5


func spawn_cluster(
    group: Array
):

    if group.is_empty():
        return

    var body = RigidBody3D.new()

    body.angular_damp = 0.55
    body.linear_damp = 0.12

    body.can_sleep = true

    var center = Vector3.ZERO

    var total_mass = 0.0

    for entry in group:

        center += cell_center(entry[0])

        total_mass += material_mass(
            entry[1]
        )

    center /= float(group.size())

    body.mass = max(
        total_mass,
        0.5
    )

    var physics_mat = PhysicsMaterial.new()

    physics_mat.friction = 0.83
    physics_mat.bounce = 0.07

    body.physics_material_override = (
        physics_mat
    )

    add_child(body)

    body.global_position = center

    for entry in group:

        var p: Vector3i = entry[0]
        var type: int = entry[1]

        var offset = (
            cell_center(p) - center
        )

        var mesh = MeshInstance3D.new()

        mesh.mesh = library.get_item_mesh(
            type
        )

        mesh.position = offset

        body.add_child(mesh)

        var collision = (
            CollisionShape3D.new()
        )

        var shape = BoxShape3D.new()

        shape.size = Vector3.ONE * 0.97

        collision.shape = shape

        collision.position = offset

        body.add_child(collision)

    body.angular_velocity = Vector3(

        rng.randf_range(-0.45, 0.45),

        rng.randf_range(-0.25, 0.25),

        rng.randf_range(-0.45, 0.45)
    )

    register_debris(body, 28.0)


func spawn_fragment(
    pos: Vector3,
    type: int,
    explosion: Vector3
):

    var body = RigidBody3D.new()

    body.mass = material_mass(type) * 0.35

    body.can_sleep = true

    body.angular_damp = 0.4

    var physics_mat = PhysicsMaterial.new()

    physics_mat.friction = 0.78
    physics_mat.bounce = 0.16

    body.physics_material_override = (
        physics_mat
    )

    add_child(body)

    body.global_position = pos

    var size = Vector3(

        rng.randf_range(0.20, 0.55),

        rng.randf_range(0.18, 0.46),

        rng.randf_range(0.20, 0.53)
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

    var direction = (
        pos - explosion
    ).normalized()

    direction += Vector3(

        rng.randf_range(-0.4, 0.4),

        0.55,

        rng.randf_range(-0.4, 0.4)
    )

    body.apply_central_impulse(

        direction
        * body.mass
        * rng.randf_range(4.0, 8.0)
    )

    body.angular_velocity = Vector3(

        rng.randf_range(-8.0, 8.0),

        rng.randf_range(-8.0, 8.0),

        rng.randf_range(-8.0, 8.0)
    )

    register_debris(body, 12.0)


func register_debris(
    body: RigidBody3D,
    lifetime: float
):

    debris.append(body)

    while debris.size() > MAX_DEBRIS:

        var old = debris.pop_front()

        if is_instance_valid(old):

            old.queue_free()

    get_tree().create_timer(
        lifetime
    ).timeout.connect(

        func():

            if is_instance_valid(body):

                debris.erase(body)

                body.queue_free()
    )


# ==========================================
# ПЫЛЬ
# ==========================================

func create_dust(
    pos: Vector3
):

    var particles = GPUParticles3D.new()

    particles.amount = 24

    particles.lifetime = 0.95

    particles.one_shot = true

    particles.explosiveness = 0.96

    particles.local_coords = false

    particles.visibility_aabb = AABB(
        Vector3(-5, -5, -5),
        Vector3(10, 10, 10)
    )

    var process = ParticleProcessMaterial.new()

    process.direction = Vector3.UP

    process.spread = 165.0

    process.initial_velocity_min = 1.0

    process.initial_velocity_max = 4.4

    process.gravity = Vector3(
        0,
        -3.2,
        0
    )

    process.scale_min = 0.06
    process.scale_max = 0.26

    var gradient = Gradient.new()

    gradient.set_color(
        0,
        Color(
            0.67,
            0.62,
            0.54,
            0.82
        )
    )

    gradient.set_color(
        1,
        Color(
            0.62,
            0.60,
            0.57,
            0.0
        )
    )

    var texture = GradientTexture1D.new()

    texture.gradient = gradient

    process.color_ramp = texture

    var mesh = BoxMesh.new()

    mesh.size = Vector3.ONE

    var material = StandardMaterial3D.new()

    material.transparency = (
        BaseMaterial3D.TRANSPARENCY_ALPHA
    )

    material.vertex_color_use_as_albedo = true

    material.shading_mode = (
        BaseMaterial3D.SHADING_MODE_UNSHADED
    )

    mesh.material = material

    particles.process_material = process

    particles.draw_pass_1 = mesh

    particles.emitting = false

    add_child(particles)

    particles.global_position = pos

    particles.emitting = true

    get_tree().create_timer(
        1.5
    ).timeout.connect(
        particles.queue_free
    )


# ==========================================
# АВТОМОБИЛИ
# ==========================================

func is_driving() -> bool:

    if city == null:
        return false

    return is_instance_valid(
        city.active_car
    )


func vehicle_action():

    if city == null:
        return

    if is_driving():

        if city.active_car.linear_velocity.length() > 8.0:

            show_message(
                "Сначала остановите машину",
                1.8
            )

            return

        city.toggle_vehicle()

        firing = false
        jump_request = false

        stick_vector = Vector2.ZERO

        show_message(
            "Вы вышли из автомобиля",
            1.5
        )

    else:

        city.toggle_vehicle()

        if is_driving():

            firing = false

            jump_request = false

            running = false

            stick_vector = Vector2.ZERO

            show_message(
                "Управляйте машиной джойстиком",
                3.0
            )

        else:

            show_message(
                "Подойдите ближе к машине",
                1.8
            )


func get_speed_kmh() -> int:

    if not is_driving():
        return 0

    return int(
        city.active_car.linear_velocity.length()
        * 3.6
    )


func nearest_car_distance() -> float:

    if city == null:
        return 999.0

    var nearest = 999.0

    for car in city.cars:

        if not is_instance_valid(car):
            continue

        var distance = (
            player.global_position.distance_to(
                car.global_position
            )
        )

        nearest = min(
            nearest,
            distance
        )

    return nearest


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

    hud.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    hud.draw.connect(draw_hud)

    objective = create_label(

        Vector2(34, 24),

        23,

        Color("#ffb541")
    )

    info = create_label(

        Vector2(34, 56),

        16,

        Color("#d6dce2")
    )

    tool_label = create_label(

        Vector2(34, 83),

        17,

        Color.WHITE
    )

    speed_label = create_label(

        Vector2(34, 115),

        30,

        Color("#ffbd45")
    )

    hint_label = create_label(

        Vector2.ZERO,

        21,

        Color.WHITE
    )

    hint_label.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    update_hud()


func create_label(
    pos: Vector2,
    font_size: int,
    color: Color
) -> Label:

    var label = Label.new()

    label.position = pos

    label.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    label.add_theme_font_size_override(
        "font_size",
        font_size
    )

    label.add_theme_color_override(
        "font_color",
        color
    )

    label.add_theme_color_override(
        "font_shadow_color",
        Color(
            0,
            0,
            0,
            0.85
        )
    )

    label.add_theme_constant_override(
        "shadow_offset_x",
        2
    )

    label.add_theme_constant_override(
        "shadow_offset_y",
        2
    )

    hud.add_child(label)

    return label


func show_message(
    message: String,
    duration: float
):

    current_message = message

    message_timer = duration


func update_hud_timer(delta):

    hud_timer -= delta

    if hud_timer <= 0.0:

        hud_timer = 0.08

        update_hud()


func update_hud():

    if not is_instance_valid(hud):
        return

    var location = "ЦЕНТР ГОРОДА"

    if player.global_position.x < -47.0:

        location = "ПРОМЫШЛЕННЫЙ РАЙОН"

    elif player.global_position.y < -2.0:

        location = "СТАНЦИЯ МЕТРО"

    elif player.global_position.x > 39.0:

        location = "ДЕЛОВОЙ РАЙОН"

    elif player.global_position.z > 42.0:

        location = "ЖИЛОЙ РАЙОН"

    objective.text = location

    info.text = (
        "FPS: %d   |   Разрушено: %d   |   Обломки: %d"
        % [
            Engine.get_frames_per_second(),
            destroyed,
            debris.size()
        ]
    )

    if is_driving():

        tool_label.text = "АВТОМОБИЛЬ"

        speed_label.visible = true

        speed_label.text = (
            "%d КМ/Ч" % get_speed_kmh()
        )

    else:

        speed_label.visible = false

        if current_tool == TOOL_HAMMER:

            tool_label.text = "01   КУВАЛДА"

        else:

            tool_label.text = "02   РАЗРУШИТЕЛЬ"

    hint_label.position = Vector2(
        hud.size.x * 0.5 - 280,
        35
    )

    hint_label.size = Vector2(
        560,
        52
    )

    if message_timer > 0.0:

        hint_label.text = current_message

    elif (
        not is_driving()
        and nearest_car_distance() < 4.5
    ):

        if OS.has_feature("mobile"):

            hint_label.text = (
                "Нажмите СЕСТЬ"
            )

        else:

            hint_label.text = (
                "[E] Сесть в автомобиль"
            )

    else:

        hint_label.text = ""

    hud.queue_redraw()


# ==========================================
# ОТРИСОВКА ИНТЕРФЕЙСА
# ==========================================

func draw_hud():

    var size = hud.size

    var center = size * 0.5

    var white = Color(
        1,
        1,
        1,
        0.93
    )

    var orange = Color("#ffb33e")

    # Панель состояния

    var panel_height = 112.0

    if is_driving():
        panel_height = 161.0

    hud.draw_rect(
        Rect2(
            16,
            14,
            385,
            panel_height
        ),
        Color(
            0.035,
            0.045,
            0.06,
            0.63
        )
    )

    hud.draw_rect(
        Rect2(
            16,
            14,
            4,
            panel_height
        ),
        orange
    )

    # Прицел

    if not is_driving():

        var gap = 5.0 + recoil * 35.0

        hud.draw_line(
            center + Vector2(-gap - 9, 0),
            center + Vector2(-gap, 0),
            white,
            2.0
        )

        hud.draw_line(
            center + Vector2(gap, 0),
            center + Vector2(gap + 9, 0),
            white,
            2.0
        )

        hud.draw_line(
            center + Vector2(0, -gap - 9),
            center + Vector2(0, -gap),
            white,
            2.0
        )

        hud.draw_line(
            center + Vector2(0, gap),
            center + Vector2(0, gap + 9),
            white,
            2.0
        )

        hud.draw_circle(
            center,
            2.2,
            orange
        )

    if not OS.has_feature("mobile"):
        return

    # Перезапуск

    draw_button(
        Vector2(
            size.x - 55,
            55
        ),
        32,
        "R",
        Color(
            0.08,
            0.1,
            0.12,
            0.72
        ),
        22
    )

    # Джойстик

    var base = Vector2(
        155,
        size.y - 155
    )

    if move_id != -1:

        base = stick_start

    hud.draw_circle(
        base,
        99,
        Color(
            0.03,
            0.055,
            0.075,
            0.39
        )
    )

    hud.draw_arc(
        base,
        98,
        0,
        TAU,
        64,
        Color(
            1,
            1,
            1,
            0.34
        ),
        3
    )

    hud.draw_circle(
        base + stick_vector * 66.0,
        38,
        Color(
            0.94,
            0.96,
            1.0,
            0.48
        )
    )

    # Основная кнопка

    var action_text = "ОГОНЬ"

    if current_tool == TOOL_HAMMER:

        action_text = "УДАР"

    if is_driving():

        action_text = "ТОРМОЗ"

    draw_button(
        Vector2(
            size.x - 125,
            size.y - 135
        ),
        76,
        action_text,
        Color(
            0.85,
            0.27,
            0.055,
            0.65
        ),
        20
    )

    # Вход и выход из машины

    var vehicle_text = "СЕСТЬ"

    if is_driving():
        vehicle_text = "ВЫЙТИ"

    draw_button(
        Vector2(
            size.x - 115,
            size.y - 300
        ),
        55,
        vehicle_text,
        Color(
            0.055,
            0.085,
            0.12,
            0.72
        ),
        18
    )

    if not is_driving():

        # Прыжок

        draw_button(
            Vector2(
                size.x - 280,
                size.y - 110
            ),
            53,
            "ПРЫЖОК",
            Color(
                0.055,
                0.085,
                0.12,
                0.65
            ),
            16
        )

        # Смена инструмента

        draw_button(
            Vector2(
                size.x - 270,
                size.y - 255
            ),
            51,
            "СМЕНА",
            Color(
                0.055,
                0.085,
                0.12,
                0.65
            ),
            17
        )

        # Бег

        draw_button(
            Vector2(
                130,
                size.y - 325
            ),
            46,
            "БЕГ",
            Color(
                0.055,
                0.085,
                0.12,
                0.65
            ),
            18
        )


func draw_button(
    pos: Vector2,
    radius: float,
    text: String,
    color: Color,
    font_size: int
):

    hud.draw_circle(
        pos,
        radius,
        color
    )

    hud.draw_arc(
        pos,
        radius - 3.0,
        0,
        TAU,
        56,
        Color(
            1.0,
            0.78,
            0.42,
            0.76
        ),
        2.0
    )

    var font = ThemeDB.fallback_font

    var text_size = font.get_string_size(
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size
    )

    hud.draw_string(
        font,
        pos + Vector2(
            -text_size.x * 0.5,
            font_size * 0.34
        ),
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        font_size,
        Color.WHITE
    )


# ==========================================
# УПРАВЛЕНИЕ
# ==========================================

func _input(event):

    if not is_instance_valid(hud):
        return

    if event is InputEventKey:

        if event.pressed and not event.echo:

            match event.keycode:

                KEY_SPACE:

                    if not is_driving():

                        jump_request = true

                KEY_E:

                    vehicle_action()

                KEY_Q:

                    switch_tool()

                KEY_1:

                    current_tool = TOOL_HAMMER

                    update_tool_visibility()

                KEY_2:

                    current_tool = TOOL_CANNON

                    update_tool_visibility()

                KEY_R:

                    get_tree().reload_current_scene()

                KEY_ESCAPE:

                    if (
                        Input.mouse_mode
                        == Input.MOUSE_MODE_CAPTURED
                    ):

                        Input.mouse_mode = (
                            Input.MOUSE_MODE_VISIBLE
                        )

                        firing = false

                    else:

                        Input.mouse_mode = (
                            Input.MOUSE_MODE_CAPTURED
                        )

    if event is InputEventMouseMotion:

        if (
            Input.mouse_mode
            == Input.MOUSE_MODE_CAPTURED
        ):

            rotate_camera(event.relative)

    if event is InputEventMouseButton:

        if event.button_index == MOUSE_BUTTON_LEFT:

            if event.pressed:

                Input.mouse_mode = (
                    Input.MOUSE_MODE_CAPTURED
                )

            firing = event.pressed

    if event is InputEventScreenTouch:

        handle_touch(event)

    if event is InputEventScreenDrag:

        handle_drag(event)


# ==========================================
# СЕНСОРНОЕ УПРАВЛЕНИЕ
# ==========================================

func handle_touch(
    event: InputEventScreenTouch
):

    var size = hud.size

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

        var vehicle_pos = Vector2(
            size.x - 115,
            size.y - 300
        )

        var switch_pos = Vector2(
            size.x - 270,
            size.y - 255
        )

        var restart_pos = Vector2(
            size.x - 55,
            55
        )

        var run_pos = Vector2(
            130,
            size.y - 325
        )

        # Перезапуск

        if pos.distance_to(restart_pos) < 40.0:

            get_tree().reload_current_scene()

            return

        # Посадка в машину

        if pos.distance_to(vehicle_pos) < 64.0:

            vehicle_action()

            return

        # Основное действие

        if pos.distance_to(fire_pos) < 86.0:

            fire_id = event.index

            firing = true

            return

        if not is_driving():

            # Прыжок

            if pos.distance_to(jump_pos) < 62.0:

                jump_request = true

                return

            # Смена инструмента

            if pos.distance_to(switch_pos) < 60.0:

                switch_tool()

                return

            # Бег

            if pos.distance_to(run_pos) < 58.0:

                run_id = event.index

                running = true

                return

        # Джойстик

        if (
            pos.x < size.x * 0.43
            and move_id == -1
        ):

            move_id = event.index

            stick_start = pos

            stick_vector = Vector2.ZERO

            hud.queue_redraw()

            return

        # Поворот камеры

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

        if event.index == run_id:

            run_id = -1

            running = false

        hud.queue_redraw()


func handle_drag(
    event: InputEventScreenDrag
):

    if event.index == move_id:

        stick_vector = (
            (event.position - stick_start)
            / 85.0
        ).limit_length(1.0)

        hud.queue_redraw()

    elif event.index == look_id:

        rotate_camera(
            event.relative
        )


# ==========================================
# СБРОС УПРАВЛЕНИЯ ПРИ СВОРАЧИВАНИИ
# ==========================================

func _notification(what):

    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:

        move_id = -1
        look_id = -1
        fire_id = -1
        run_id = -1

        firing = false
        running = false

        jump_request = false

        stick_vector = Vector2.ZERO