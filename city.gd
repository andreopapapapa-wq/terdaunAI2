extends Node3D

var host

var road_mat: StandardMaterial3D
var pavement_mat: StandardMaterial3D
var concrete_mat: StandardMaterial3D
var white_mat: StandardMaterial3D
var yellow_mat: StandardMaterial3D
var dark_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var lamp_mat: StandardMaterial3D
var grass_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var tire_mat: StandardMaterial3D
var train_mat: StandardMaterial3D

var cars: Array = []

var train: AnimatableBody3D
var train_time = 0.0

var active_car: VehicleBody3D
var car_camera: Camera3D

var rng = RandomNumberGenerator.new()

var palettes = [
    "#c7bdae",
    "#969a9d",
    "#adb0b0",
    "#bca38c",
    "#727d89",
    "#d4d0c3",
    "#a6a29b",
    "#a98870"
]


func build(game):
    host = game

    rng.seed = 238719

    create_materials()
    create_roads()
    create_buildings()
    create_street_lights()
    create_trees()
    create_metro()
    create_vehicles()
    create_industrial_area()
    create_vehicle_camera()


func make_material(
    color: String,
    roughness: float = 0.8,
    metallic: float = 0.0
) -> StandardMaterial3D:

    var mat = StandardMaterial3D.new()

    mat.albedo_color = Color(color)
    mat.roughness = roughness
    mat.metallic = metallic

    return mat


func create_materials():
    road_mat = make_material(
        "#35393e",
        0.94
    )

    pavement_mat = make_material(
        "#a4a3a0",
        0.95
    )

    concrete_mat = make_material(
        "#85898c",
        0.93
    )

    white_mat = make_material(
        "#e4e3d9",
        0.7
    )

    yellow_mat = make_material(
        "#e7aa22",
        0.7
    )

    dark_mat = make_material(
        "#252c32",
        0.6,
        0.3
    )

    steel_mat = make_material(
        "#7c858d",
        0.32,
        0.8
    )

    glass_mat = make_material(
        "#263d50",
        0.12,
        0.45
    )

    tire_mat = make_material(
        "#17191b",
        0.95
    )

    grass_mat = make_material(
        "#496c3e",
        0.95
    )

    wood_mat = make_material(
        "#725138",
        0.95
    )

    train_mat = make_material(
        "#c8d0d4",
        0.36,
        0.58
    )

    lamp_mat = make_material(
        "#fff3d3",
        0.3
    )

    lamp_mat.emission_enabled = true
    lamp_mat.emission = Color("#ffdfad")
    lamp_mat.emission_energy_multiplier = 2.0


func visual_box(
    parent: Node3D,
    pos: Vector3,
    size: Vector3,
    mat: Material
) -> MeshInstance3D:

    var node = MeshInstance3D.new()
    var mesh = BoxMesh.new()

    mesh.size = size
    mesh.material = mat

    node.mesh = mesh
    node.position = pos

    parent.add_child(node)

    return node


func collision_box(
    parent: CollisionObject3D,
    pos: Vector3,
    size: Vector3
):
    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()

    shape.size = size

    collision.shape = shape
    collision.position = pos

    parent.add_child(collision)

    return collision


func static_box(
    pos: Vector3,
    size: Vector3,
    mat: Material
) -> StaticBody3D:

    var body = StaticBody3D.new()

    add_child(body)

    body.position = pos

    visual_box(
        body,
        Vector3.ZERO,
        size,
        mat
    )

    collision_box(
        body,
        Vector3.ZERO,
        size
    )

    return body


# ==========================================
# ДОРОЖНАЯ СЕТЬ
# ==========================================

func create_roads():

    # Центральный участок города

    static_box(
        Vector3(-22.5, -0.5, 0),
        Vector3(95, 1, 160),
        road_mat
    )

    # Правая часть за метро

    static_box(
        Vector3(54.5, -0.5, 0),
        Vector3(31, 1, 160),
        road_mat
    )

    # Тротуары вдоль проспекта

    for side in [-1, 1]:

        for z in [-55, 0, 55]:

            var length = 40.0

            if z == 0:
                length = 54.0

            static_box(
                Vector3(side * 8.1, 0.08, z),
                Vector3(3.6, 0.16, length),
                pavement_mat
            )

            static_box(
                Vector3(side * 6.25, 0.11, z),
                Vector3(0.2, 0.22, length),
                concrete_mat
            )

    # Разделительные полосы

    for z in range(-76, 77, 5):

        if abs(abs(z) - 32) < 6:
            continue

        visual_box(
            self,
            Vector3(0, 0.015, z),
            Vector3(0.13, 0.025, 2.9),
            white_mat
        )

        for side in [-1, 1]:

            visual_box(
                self,
                Vector3(side * 5.8, 0.015, z),
                Vector3(0.11, 0.025, 4.9),
                white_mat
            )

    # Пешеходные переходы

    for z in [-37, -27, 27, 37]:

        for x in range(-5, 6):

            visual_box(
                self,
                Vector3(x, 0.025, z),
                Vector3(0.55, 0.03, 3.2),
                white_mat
            )

    # Разметка поперечных улиц

    for z in [-32, 32]:

        for x in range(-65, 23, 5):

            if abs(x) < 8:
                continue

            visual_box(
                self,
                Vector3(x, 0.02, z),
                Vector3(2.8, 0.025, 0.12),
                white_mat
            )


# ==========================================
# АРХИТЕКТУРА
# ==========================================

func create_buildings():

    for z in [-66, -49, -17, 0, 17, 49, 66]:

        create_building(
            Vector3(-17, 0, z),
            Vector3(
                13,
                rng.randi_range(5, 11) * 3.2,
                14
            )
        )

        if z != 0:

            create_building(
                Vector3(17, 0, z),
                Vector3(
                    12,
                    rng.randi_range(4, 12) * 3.2,
                    14
                )
            )

    # Второй ряд домов

    for z in [-62, -45, -15, 4, 21, 49, 66]:

        create_building(
            Vector3(-40, 0, z),
            Vector3(
                17,
                rng.randi_range(5, 15) * 3.2,
                14
            )
        )

    # Дальний деловой район

    for z in [-63, -42, -18, 5, 29, 52]:

        create_building(
            Vector3(53, 0, z),
            Vector3(
                18,
                rng.randi_range(8, 19) * 3.2,
                17
            )
        )


func create_building(
    pos: Vector3,
    size: Vector3
):
    var mat = ShaderMaterial.new()

    mat.shader = preload(
        "res://facade.gdshader"
    )

    var color_index = rng.randi_range(
        0,
        palettes.size() - 1
    )

    mat.set_shader_parameter(
        "wall_color",
        Color(palettes[color_index])
    )

    mat.set_shader_parameter(
        "building_seed",
        rng.randf_range(0.0, 500.0)
    )

    mat.set_shader_parameter(
        "window_width",
        rng.randf_range(2.0, 3.0)
    )

    mat.set_shader_parameter(
        "floor_height",
        3.2
    )

    var center = pos + Vector3(
        0,
        size.y * 0.5,
        0
    )

    static_box(
        center,
        size,
        mat
    )

    # Крыша

    visual_box(
        self,
        pos + Vector3(0, size.y + 0.18, 0),
        Vector3(
            size.x + 0.35,
            0.36,
            size.z + 0.35
        ),
        concrete_mat
    )

    # Техническая надстройка

    visual_box(
        self,
        pos + Vector3(0, size.y + 1.4, 0),
        Vector3(4.5, 2.8, 5.0),
        dark_mat
    )

    # Вентиляционное оборудование

    for i in range(2):

        visual_box(
            self,
            pos + Vector3(
                -3.4,
                size.y + 0.9,
                -3 + i * 5
            ),
            Vector3(1.6, 1.4, 2.2),
            steel_mat
        )

    # Вход, обращённый к проспекту

    var side = -sign(pos.x)

    var entry_x = side * (
        size.x * 0.5 + 0.04
    )

    visual_box(
        self,
        pos + Vector3(entry_x, 1.6, 0),
        Vector3(0.12, 3.2, 3.5),
        glass_mat
    )

    visual_box(
        self,
        pos + Vector3(
            entry_x + side * 0.8,
            3.4,
            0
        ),
        Vector3(1.8, 0.2, 4.5),
        dark_mat
    )


# ==========================================
# УЛИЧНЫЕ ФОНАРИ
# ==========================================

func create_street_lights():

    for z in range(-70, 71, 14):

        if abs(abs(z) - 32) < 6:
            continue

        for side in [-1, 1]:

            var x = side * 7.0

            var pole = MeshInstance3D.new()
            var cylinder = CylinderMesh.new()

            cylinder.top_radius = 0.07
            cylinder.bottom_radius = 0.13
            cylinder.height = 6.4
            cylinder.radial_segments = 8
            cylinder.material = steel_mat

            pole.mesh = cylinder
            pole.position = Vector3(x, 3.3, z)

            add_child(pole)

            visual_box(
                self,
                Vector3(
                    x - side * 0.7,
                    6.45,
                    z
                ),
                Vector3(1.6, 0.12, 0.12),
                steel_mat
            )

            visual_box(
                self,
                Vector3(
                    x - side * 1.5,
                    6.36,
                    z
                ),
                Vector3(0.95, 0.13, 0.43),
                lamp_mat
            )


# ==========================================
# ДЕРЕВЬЯ
# ==========================================

func create_trees():

    for z in range(-68, 69, 10):

        if abs(abs(z) - 32) < 6:
            continue

        for side in [-1, 1]:

            var x = side * 9.0

            var trunk = MeshInstance3D.new()
            var cylinder = CylinderMesh.new()

            cylinder.top_radius = 0.13
            cylinder.bottom_radius = 0.24
            cylinder.height = 3.0
            cylinder.radial_segments = 8
            cylinder.material = wood_mat

            trunk.mesh = cylinder
            trunk.position = Vector3(x, 1.6, z)

            add_child(trunk)

            var leaves = MeshInstance3D.new()
            var crown = SphereMesh.new()

            crown.radius = rng.randf_range(1.2, 1.65)
            crown.height = 3.4
            crown.radial_segments = 10
            crown.rings = 6
            crown.material = grass_mat

            leaves.mesh = crown
            leaves.position = Vector3(x, 4.0, z)

            add_child(leaves)


# ==========================================
# АВТОМОБИЛИ
# ==========================================

func create_vehicles():

    create_car(
        Vector3(3.2, 1.05, 10),
        "#b82c24"
    )

    create_car(
        Vector3(-3.3, 1.05, -14),
        "#254a79"
    )

    create_car(
        Vector3(3.2, 1.05, -45),
        "#d0d3d4"
    )

    create_car(
        Vector3(-3.3, 1.05, 46),
        "#303338"
    )


func create_car(
    pos: Vector3,
    color: String
):
    var car = VehicleBody3D.new()

    car.mass = 1250.0

    car.center_of_mass_mode = (
        RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
    )

    car.center_of_mass = Vector3(
        0,
        -0.28,
        0
    )

    car.angular_damp = 0.6
    car.linear_damp = 0.08

    add_child(car)

    car.position = pos

    var paint = make_material(
        color,
        0.25,
        0.42
    )

    # Нижняя часть кузова

    visual_box(
        car,
        Vector3(0, 0.04, 0),
        Vector3(1.84, 0.56, 4.3),
        paint
    )

    collision_box(
        car,
        Vector3(0, 0.04, 0),
        Vector3(1.78, 0.56, 4.18)
    )

    # Салон

    visual_box(
        car,
        Vector3(0, 0.58, -0.12),
        Vector3(1.61, 0.65, 2.35),
        glass_mat
    )

    collision_box(
        car,
        Vector3(0, 0.58, -0.12),
        Vector3(1.55, 0.63, 2.25)
    )

    # Крыша

    visual_box(
        car,
        Vector3(0, 0.94, -0.12),
        Vector3(1.65, 0.12, 2.38),
        paint
    )

    # Передний и задний бамперы

    for side in [-1, 1]:

        visual_box(
            car,
            Vector3(0, -0.06, side * 2.15),
            Vector3(1.85, 0.2, 0.13),
            dark_mat
        )

    # Фары

    for side in [-1, 1]:

        visual_box(
            car,
            Vector3(side * 0.59, 0.19, 2.16),
            Vector3(0.49, 0.16, 0.06),
            lamp_mat
        )

        visual_box(
            car,
            Vector3(side * 0.59, 0.19, -2.16),
            Vector3(0.49, 0.16, 0.06),
            make_material("#b80a09")
        )

        # Зеркала

        visual_box(
            car,
            Vector3(side * 0.94, 0.55, 0.68),
            Vector3(0.22, 0.14, 0.24),
            dark_mat
        )

    # Четыре физических колеса

    for x in [-0.84, 0.84]:

        for z in [-1.36, 1.36]:

            var wheel = VehicleWheel3D.new()

            wheel.position = Vector3(
                x,
                0.03,
                z
            )

            wheel.wheel_radius = 0.35
            wheel.wheel_rest_length = 0.28

            wheel.suspension_stiffness = 38.0
            wheel.suspension_travel = 0.22
            wheel.suspension_max_force = 9000.0

            wheel.damping_compression = 4.5
            wheel.damping_relaxation = 5.0

            wheel.wheel_friction_slip = 2.3

            wheel.use_as_traction = true
            wheel.use_as_steering = z > 0

            car.add_child(wheel)

            var tire = MeshInstance3D.new()
            var cylinder = CylinderMesh.new()

            cylinder.top_radius = 0.35
            cylinder.bottom_radius = 0.35
            cylinder.height = 0.23
            cylinder.radial_segments = 16
            cylinder.material = tire_mat

            tire.mesh = cylinder

            tire.rotation.z = PI * 0.5

            wheel.add_child(tire)

            var rim = MeshInstance3D.new()
            var rim_mesh = CylinderMesh.new()

            rim_mesh.top_radius = 0.22
            rim_mesh.bottom_radius = 0.22
            rim_mesh.height = 0.25
            rim_mesh.radial_segments = 12
            rim_mesh.material = steel_mat

            rim.mesh = rim_mesh
            rim.rotation.z = PI * 0.5

            wheel.add_child(rim)

    car.brake = 40.0

    cars.append(car)


func create_vehicle_camera():

    car_camera = Camera3D.new()

    car_camera.fov = 73.0
    car_camera.near = 0.1
    car_camera.far = 240.0

    add_child(car_camera)

    car_camera.current = false


func toggle_vehicle():

    if active_car != null:

        var exit_pos = (
            active_car.global_position
            + active_car.global_transform.basis.x * 2.4
            + Vector3.UP * 1.2
        )

        active_car.engine_force = 0
        active_car.brake = 45.0

        host.player.global_position = exit_pos

        host.player.collision_layer = 1
        host.player.collision_mask = 1

        host.player.velocity = Vector3.ZERO

        active_car = null

        host.camera.current = true

        return

    var nearest: VehicleBody3D
    var distance = 4.5

    for car in cars:

        var d = host.player.global_position.distance_to(
            car.global_position
        )

        if d < distance:

            distance = d
            nearest = car

    if nearest != null:

        active_car = nearest

        host.player.collision_layer = 0
        host.player.collision_mask = 0

        active_car.brake = 0

        car_camera.global_position = (
            active_car.global_position
            - active_car.global_transform.basis.z * 7.0
            + Vector3.UP * 3.2
        )

        car_camera.current = true


func drive(delta: float):

    if active_car == null:
        return

    var throttle = (
        float(Input.is_physical_key_pressed(KEY_W))
        - float(Input.is_physical_key_pressed(KEY_S))
    )

    var steering_input = (
        float(Input.is_physical_key_pressed(KEY_A))
        - float(Input.is_physical_key_pressed(KEY_D))
    )

    throttle -= host.stick_vector.y
    steering_input -= host.stick_vector.x

    throttle = clamp(throttle, -1.0, 1.0)

    steering_input = clamp(
        steering_input,
        -1.0,
        1.0
    )

    active_car.engine_force = throttle * 460.0

    active_car.steering = move_toward(
        active_car.steering,
        steering_input * 0.48,
        delta * 2.1
    )

    if (
        Input.is_physical_key_pressed(KEY_SPACE)
        or host.firing
    ):
        active_car.brake = 55.0
    else:
        active_car.brake = 0.0

    var basis = active_car.global_transform.basis

    var desired_camera_pos = (
        active_car.global_position
        - basis.z * 7.0
        + Vector3.UP * 3.5
    )

    car_camera.global_position = (
        car_camera.global_position.lerp(
            desired_camera_pos,
            min(delta * 7.0, 1.0)
        )
    )

    car_camera.look_at(
        active_car.global_position
        + Vector3.UP * 0.8
        + basis.z * 2.0,
        Vector3.UP
    )

    host.player.global_position = (
        active_car.global_position
        + Vector3.UP
    )


# ==========================================
# МЕТРО
# ==========================================

func create_metro():

    # Станция находится на 6 метров
    # ниже уровня улиц.

    static_box(
        Vector3(32, -7.6, 0),
        Vector3(14, 0.8, 160),
        concrete_mat
    )

    # Платформа

    static_box(
        Vector3(27.55, -6.25, 0),
        Vector3(5.1, 0.5, 65),
        pavement_mat
    )

    # Предупреждающая линия

    visual_box(
        self,
        Vector3(29.8, -5.985, 0),
        Vector3(0.22, 0.025, 64),
        yellow_mat
    )

    # Спуск на станцию

    var ramp = static_box(
        Vector3(27.4, -3.1, -12),
        Vector3(3.8, 0.25, 24.74),
        concrete_mat
    )

    ramp.rotation.x = atan(6.0 / 24.0)

    # Рельсы

    for x in [31.25, 32.75]:

        visual_box(
            self,
            Vector3(x, -6.92, 0),
            Vector3(0.16, 0.24, 158),
            steel_mat
        )

    # Шпалы

    for z in range(-78, 79, 2):

        visual_box(
            self,
            Vector3(32, -7.06, z),
            Vector3(2.7, 0.18, 0.38),
            wood_mat
        )

    # Стена за поездом

    static_box(
        Vector3(36, -3.6, 0),
        Vector3(0.45, 7.2, 158),
        concrete_mat
    )

    # Навес станции

    static_box(
        Vector3(31, -0.7, 14),
        Vector3(10, 0.4, 26),
        concrete_mat
    )

    for z in range(4, 27, 6):

        static_box(
            Vector3(26.4, -3.3, z),
            Vector3(0.45, 5.4, 0.45),
            concrete_mat
        )

        visual_box(
            self,
            Vector3(29, -1.0, z),
            Vector3(0.35, 0.12, 3.2),
            lamp_mat
        )

    # Указатель станции

    var sign_label = Label3D.new()

    sign_label.text = "METRO"
    sign_label.font_size = 90
    sign_label.pixel_size = 0.018
    sign_label.modulate = Color("#ff3939")

    sign_label.position = Vector3(
        27.4,
        2.5,
        -24
    )

    add_child(sign_label)

    create_train()


func create_train():

    train = AnimatableBody3D.new()

    train.sync_to_physics = true

    add_child(train)

    train.position = Vector3(32, -6, -48)

    # Три вагона

    for index in range(3):

        var z = (index - 1) * 13.0

        # Пол вагона

        visual_box(
            train,
            Vector3(0, -0.15, z),
            Vector3(3.6, 0.3, 12.2),
            dark_mat
        )

        collision_box(
            train,
            Vector3(0, -0.15, z),
            Vector3(3.6, 0.3, 12.2)
        )

        # Крыша

        visual_box(
            train,
            Vector3(0, 3.1, z),
            Vector3(3.6, 0.25, 12.3),
            train_mat
        )

        collision_box(
            train,
            Vector3(0, 3.1, z),
            Vector3(3.6, 0.25, 12.3)
        )

        # Противоположная стенка

        visual_box(
            train,
            Vector3(1.72, 1.5, z),
            Vector3(0.16, 3.0, 12.2),
            train_mat
        )

        collision_box(
            train,
            Vector3(1.72, 1.5, z),
            Vector3(0.16, 3.0, 12.2)
        )

        # Стенка со стороны платформы
        # с открытыми дверными проёмами

        for offset in [-4.35, 4.35]:

            visual_box(
                train,
                Vector3(
                    -1.72,
                    1.5,
                    z + offset
                ),
                Vector3(0.16, 3.0, 3.5),
                train_mat
            )

            collision_box(
                train,
                Vector3(
                    -1.72,
                    1.5,
                    z + offset
                ),
                Vector3(0.16, 3.0, 3.5)
            )

            visual_box(
                train,
                Vector3(
                    -1.82,
                    1.75,
                    z + offset
                ),
                Vector3(0.05, 1.15, 2.8),
                glass_mat
            )

        # Торцевые стенки

        for side in [-1, 1]:

            visual_box(
                train,
                Vector3(
                    0,
                    1.5,
                    z + side * 6.04
                ),
                Vector3(3.5, 3.0, 0.12),
                train_mat
            )

            collision_box(
                train,
                Vector3(
                    0,
                    1.5,
                    z + side * 6.04
                ),
                Vector3(3.5, 3.0, 0.12)
            )

        # Скамейки

        for seat in [-4.0, -1.4, 1.4, 4.0]:

            visual_box(
                train,
                Vector3(
                    1.15,
                    0.48,
                    z + seat
                ),
                Vector3(0.65, 0.3, 2.2),
                make_material("#315d86")
            )

        # Освещение салона

        visual_box(
            train,
            Vector3(0, 2.93, z),
            Vector3(0.27, 0.08, 10.5),
            lamp_mat
        )

        # Колёсные тележки

        for offset in [-4.2, 4.2]:

            visual_box(
                train,
                Vector3(
                    0,
                    -0.52,
                    z + offset
                ),
                Vector3(2.15, 0.48, 1.7),
                dark_mat
            )


func _physics_process(delta):

    if not is_instance_valid(train):
        return

    train_time = fmod(
        train_time + delta,
        48.0
    )

    var z = 0.0

    if train_time < 10.0:

        var t = train_time / 10.0

        z = lerp(
            -48.0,
            0.0,
            smoothstep(0.0, 1.0, t)
        )

    elif train_time < 19.0:

        z = 0.0

    elif train_time < 29.0:

        var t = (
            train_time - 19.0
        ) / 10.0

        z = lerp(
            0.0,
            48.0,
            smoothstep(0.0, 1.0, t)
        )

    elif train_time < 38.0:

        var t = (
            train_time - 29.0
        ) / 9.0

        z = lerp(
            48.0,
            0.0,
            smoothstep(0.0, 1.0, t)
        )

    elif train_time < 43.0:

        z = 0.0

    else:

        var t = (
            train_time - 43.0
        ) / 5.0

        z = lerp(
            0.0,
            -48.0,
            smoothstep(0.0, 1.0, t)
        )

    train.position = Vector3(
        32,
        -6,
        z
    )


# ==========================================
# РАЗРУШАЕМЫЙ ПРОМЫШЛЕННЫЙ РАЙОН
# ==========================================

func create_industrial_area():

    host.create_tower(
        -58,
        -48,
        8
    )

    host.create_tower(
        -58,
        -12,
        10
    )

    host.create_tower(
        -58,
        38,
        12
    )

    host.create_warehouse(
        -65,
        5
    )

    host.create_warehouse(
        -65,
        52
    )

    host.create_crates(
        -52,
        19
    )

    host.create_crates(
        -50,
        -37
    )