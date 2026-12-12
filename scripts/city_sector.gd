extends Node3D
## Streamed city sector: visible terrain, drivable roads and solid building footprints.
const SIZE := 250.0
const BUILDINGS := [
 "res://assets/city/building-a.glb","res://assets/city/building-c.glb",
 "res://assets/city/building-e.glb","res://assets/city/building-g.glb",
 "res://assets/city/building-i.glb","res://assets/city/building-k.glb",
 "res://assets/city/building-m.glb","res://assets/city/building-skyscraper-a.glb",
 "res://assets/city/building-skyscraper-c.glb","res://assets/city/suburban-building-type-a.glb",
 "res://assets/city/suburban-building-type-d.glb","res://assets/city/suburban-building-type-g.glb",
 "res://assets/city/suburban-building-type-j.glb","res://assets/city/suburban-building-type-m.glb",
 "res://assets/city/suburban-building-type-p.glb","res://assets/city/suburban-building-type-s.glb"
]
const CARS := ["res://assets/cars/sedan.glb","res://assets/cars/hatchback-sports.glb","res://assets/cars/suv.glb","res://assets/cars/taxi.glb","res://assets/cars/van.glb"]
const TREES := ["res://assets/city/suburban-tree-large.glb","res://assets/city/suburban-tree-small.glb"]
const STREET_PROPS := ["res://assets/roads/traffic-light.glb","res://assets/roads/electricity-pole.glb"]
const PEOPLE := ["res://assets/people/character-a.glb","res://assets/people/character-c.glb","res://assets/people/character-e.glb","res://assets/people/character-g.glb","res://assets/people/character-i.glb","res://assets/people/character-k.glb","res://assets/people/character-m.glb","res://assets/people/character-o.glb"]
var rng := RandomNumberGenerator.new()

func _ready() -> void:
 var bits := name.split("_")
 var sx := int(bits[1]) if bits.size() > 1 else 0
 var sz := int(bits[2]) if bits.size() > 2 else 0
 rng.seed = int(sx * 73856093 + sz * 19349663 + 9176)
 _make_ground()
 _build_roads()
 _build_blocks()
 _build_parked_traffic()
 _build_street_props()
 _build_pedestrians()

func _material(color: Color, roughness := 0.92) -> StandardMaterial3D:
 var m := StandardMaterial3D.new()
 m.albedo_color = color
 m.roughness = roughness
 return m

func _make_ground() -> void:
 # A visible, continuous terrain surface sits exactly on top of its matching collider.
 var ground := MeshInstance3D.new()
 ground.name = "VisibleGround"
 var plane := PlaneMesh.new()
 plane.size = Vector2(SIZE, SIZE)
 ground.mesh = plane
 ground.position.y = -0.015
 ground.material_override = _material(Color(0.24, 0.27, 0.23))
 ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(ground)
 var body := StaticBody3D.new()
 body.name = "GroundCollision"
 var shape := CollisionShape3D.new()
 var box := BoxShape3D.new()
 box.size = Vector3(SIZE, 0.5, SIZE)
 shape.shape = box
 shape.position.y = -0.25
 body.add_child(shape)
 add_child(body)

func _add_road_strip(pos: Vector3, size: Vector3) -> void:
 var road := MeshInstance3D.new()
 var mesh := BoxMesh.new()
 mesh.size = size
 road.mesh = mesh
 road.position = pos
 road.material_override = _material(Color(0.105, 0.115, 0.12), 0.98)
 road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(road)
 var body := StaticBody3D.new()
 body.position = pos
 var collision := CollisionShape3D.new()
 var shape := BoxShape3D.new()
 shape.size = Vector3(size.x, maxf(size.y, 0.4), size.z)
 collision.shape = shape
 body.add_child(collision)
 add_child(body)

func _build_roads() -> void:
 # Broad asphalt avenues cross every sector and remain physically level with the ground.
 _add_road_strip(Vector3(0, 0.025, 0), Vector3(SIZE, 0.12, 18.0))
 _add_road_strip(Vector3(0, 0.03, 0), Vector3(18.0, 0.13, SIZE))
 var line_mat := _material(Color(0.88, 0.82, 0.62))
 for i in range(19):
  var p := -112.0 + float(i) * 12.5
  for axis in [0, 1]:
   var mark := MeshInstance3D.new()
   var mesh := BoxMesh.new()
   mesh.size = Vector3(3.2, 0.025, 0.18) if axis == 0 else Vector3(0.18, 0.025, 3.2)
   mark.mesh = mesh
   mark.position = Vector3(p, 0.105, 0) if axis == 0 else Vector3(0, 0.11, p)
   mark.material_override = line_mat
   add_child(mark)
 # Continuous sidewalks, curb strips and pedestrian crossings.
 for side in [-1.0, 1.0]:
  _add_road_strip(Vector3(side * 12.0, 0.12, 0), Vector3(5.5, 0.24, SIZE))
  _add_road_strip(Vector3(0, 0.12, side * 12.0), Vector3(SIZE, 0.24, 5.5))
 var curb_mat := _material(Color(0.54, 0.55, 0.51))
 for side in [-1.0, 1.0]:
  _add_road_strip(Vector3(side * 15.0, 0.20, 0), Vector3(0.32, 0.32, SIZE))
  _add_road_strip(Vector3(0, 0.20, side * 15.0), Vector3(SIZE, 0.32, 0.32))
 # Zebra crossings at all four approaches to each intersection.
 var cross_mat := _material(Color(0.88, 0.88, 0.82))
 for side in [-1.0, 1.0]:
  for n in range(6):
   var offset := -5.0 + float(n) * 2.0
   var a := MeshInstance3D.new()
   var am := BoxMesh.new()
   am.size = Vector3(0.95, 0.035, 5.0)
   a.mesh = am
   a.position = Vector3(offset, 0.115, side * 8.7)
   a.material_override = cross_mat
   add_child(a)
   var b := MeshInstance3D.new()
   var bm := BoxMesh.new()
   bm.size = Vector3(5.0, 0.035, 0.95)
   b.mesh = bm
   b.position = Vector3(side * 8.7, 0.12, offset)
   b.material_override = cross_mat
   add_child(b)

func _instance_model(path: String, parent: Node3D, at: Vector3, scale_value: Vector3 = Vector3.ONE, rotation_y: float = 0.0) -> Node3D:
 var packed := load(path) as PackedScene
 if packed == null:
  push_warning("Missing city asset: " + path)
  return null
 var model := packed.instantiate() as Node3D
 if model == null:
  return null
 parent.add_child(model)
 model.position = at
 model.scale = scale_value
 model.rotation.y = rotation_y
 return model

func _add_building_collision(at: Vector3, tall: bool, footprint: float) -> void:
 # GLB meshes are render-only in Godot; add a matching solid footprint so players cannot walk through them.
 var body := StaticBody3D.new()
 body.name = "BuildingCollision"
 body.position = at + Vector3(0, (25.0 if tall else 14.0) * 0.5, 0)
 var collision := CollisionShape3D.new()
 var shape := BoxShape3D.new()
 shape.size = Vector3(footprint, 25.0 if tall else 14.0, footprint)
 collision.shape = shape
 body.add_child(collision)
 add_child(body)

func _build_blocks() -> void:
 for bx in [-1.0, 1.0]:
  for bz in [-1.0, 1.0]:
   var center := Vector3(bx * 68.0, 0, bz * 68.0)
   var count := rng.randi_range(3, 5)
   for n in range(count):
    var asset: String = BUILDINGS[rng.randi_range(0, BUILDINGS.size() - 1)]
    var p := center + Vector3(rng.randf_range(-22, 22), 0, rng.randf_range(-22, 22))
    var tall: bool = asset.contains("skyscraper")
    var model_scale := rng.randf_range(7.0, 10.5) if tall else rng.randf_range(8.0, 12.0)
    _instance_model(asset, self, p, Vector3.ONE * model_scale, rng.randf_range(0, TAU))
    _add_building_collision(p, tall, model_scale * 1.55)
   for n in range(4):
    var tree_path: String = TREES[rng.randi_range(0, TREES.size() - 1)]
    var p := center + Vector3(rng.randf_range(-32, 32), 0, rng.randf_range(-32, 32))
    var tree_scale := rng.randf_range(5.0, 8.0)
    _instance_model(tree_path, self, p, Vector3.ONE * tree_scale, rng.randf_range(0, TAU))

func _build_parked_traffic() -> void:
 for i in range(6):
  var asset: String = CARS[rng.randi_range(0, CARS.size() - 1)]
  var packed := load(asset) as PackedScene
  if packed == null:
   continue
  var car := CharacterBody3D.new()
  car.name = "TrafficCar_%02d" % i
  car.set_script(load("res://scripts/city_traffic.gd"))
  car.position = Vector3(0, 0.1, 0)
  car.set("speed", rng.randf_range(5.5, 9.0))
  car.set("lane_radius", 72.0 + float(i) * 22.0)
  var visual := packed.instantiate() as Node3D
  if visual != null:
   car.add_child(visual)
   visual.scale = Vector3.ONE * 3.0
  add_child(car)

func _build_street_props() -> void:
 for side in [-1.0, 1.0]:
  _instance_model(STREET_PROPS[0], self, Vector3(side * 18.0, 0.0, side * 18.0), Vector3.ONE * 2.4, PI * 0.25)
  _instance_model(STREET_PROPS[1], self, Vector3(side * 112.0, 0.0, side * 112.0), Vector3.ONE * 2.6, PI * 0.25)

func _build_pedestrians() -> void:
 for i in range(8):
  var actor := CharacterBody3D.new()
  actor.set_script(load("res://scripts/city_pedestrian.gd"))
  actor.name = "Pedestrian_%02d" % i
  var collider := CollisionShape3D.new()
  var capsule := CapsuleShape3D.new()
  capsule.radius = 0.28
  capsule.height = 1.7
  collider.shape = capsule
  collider.position.y = 0.85
  actor.add_child(collider)
  var visual := load(PEOPLE[rng.randi_range(0, PEOPLE.size() - 1)]) as PackedScene
  if visual != null:
   var character := visual.instantiate() as Node3D
   if character != null:
    actor.add_child(character)
    character.scale = Vector3.ONE * 1.35
  add_child(actor)
  actor.position = Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
  actor.set_meta("walk_target", actor.position + Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-25, 25)))
