"""The logo: thick toy letters with our four aliens on them. Blender draws it from the game's own models and font.

  sh tools/logo/make.sh        draws everything and puts it where it belongs
  blender -b --factory-startup -P tools/logo/logo.py -- logo|icon OUT.png [WIDTH] [SAMPLES]
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:]
WHAT, OUT = ARGS[0], os.path.abspath(ARGS[1])
WIDTH = int(ARGS[2]) if len(ARGS) > 2 else 1200
SAMPLES = int(ARGS[3]) if len(ARGS) > 3 else 48
FONT = os.environ["LOGO_FONT"]  # Fredoka at weight 700, made by make.sh

INK = "2b2050"
RED, BLUE, GOLD, PURPLE, GREEN, ORANGE = "f0483e", "3fb4f2", "ffbe2e", "8a5be0", "58c46a", "ff8a3a"


def rgb(code):  # "f0483e" to the linear numbers Blender wants
    parts = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(p / 12.92 if p <= .04045 else ((p + .055) / 1.055) ** 2.4 for p in parts)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def material(name, color=None, attribute=None, rough=.3, coat=.35, glass=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = .12
    if color:
        b.inputs["Base Color"].default_value = (*color, 1)
    if attribute:
        n = m.node_tree.nodes.new("ShaderNodeAttribute")
        n.attribute_name = attribute
        m.node_tree.links.new(n.outputs["Color"], b.inputs["Base Color"])
        b.inputs["Subsurface Weight"].default_value = .06
        b.inputs["Subsurface Scale"].default_value = .1
    if glass:
        b.inputs["Alpha"].default_value = .13
        b.inputs["Roughness"].default_value = .03
    return m


def paint(mesh, colors):
    layer = mesh.attributes.new("paint", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(colors):
        layer.data[i].color = (*c, 1)


# ---- letters ----

def letter(char, size, at, tilt, color, depth=.12):
    """One letter with its dark backing plate. `at` is the middle of its foot."""
    for part, grow, thick, back, shade in (("front", -.034, depth, 0.0, color), ("plate", .046, .06, .20, INK)):
        curve = bpy.data.curves.new(char + part, "FONT")
        curve.body, curve.font, curve.align_x = char, bpy.data.fonts.load(FONT, check_existing=True), "CENTER"
        curve.size, curve.extrude, curve.offset = size, thick, grow * size
        curve.bevel_depth, curve.bevel_resolution, curve.resolution_u = (.055 if part == "front" else .03) * size, 6, 16
        curve.materials.append(material(char + part, rgb(shade), rough=.26 if part == "front" else .5, coat=.6 if part == "front" else .1))
        node = bpy.data.objects.new(char + part, curve)
        bpy.context.collection.objects.link(node)
        node.matrix_world = Matrix.Translation(Vector(at) + Vector((0, back, 0))) @ Matrix.Rotation(math.radians(tilt), 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "X")


def word(text, size, z, colors, tilts, hops, tight=.90):
    import json
    wide = json.loads(os.environ["LOGO_WIDTHS"])  # how wide each letter is, from the font
    steps = [wide[c] * size * tight for c in text]
    x = -sum(steps) / 2 + (.06 * size if "VA" in text else 0)
    places = []
    for i, c in enumerate(text):
        letter(c, size, (x + steps[i] / 2, -.02 * (i % 2), z + hops[i]), tilts[i], colors[i])
        places.append(x + steps[i] / 2)
        x += steps[i] - (.12 * size if text[i:i + 2] == "VA" else 0)  # these two lean the same way
    return places


# ---- aliens ----

def alien(kind, color, at, size=1.0, yaw=0.0, lean=0.0, arms=(0, 0), head=(0, 0), look=(0, 0), lid=.8, tilt=0.0):
    """arms: how far the left and right arm go up, in degrees. yaw: plus = towards the right of the picture."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "game", "assets", "characters", kind + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update()
    rig = next(o for o in new if o.type == "ARMATURE")
    body = next(o for o in new if o.type == "MESH" and o.name.startswith("body"))
    main = rgb(color)
    paint_body(body, kind, main)
    for bone, angle, axis in (("arm_L", -arms[0], "Y"), ("arm_R", arms[1], "Y"), ("head", head[0], "Y"), ("head", head[1], "X")):
        turn_bone(rig, bone, angle, axis)
    for o in new:
        if o.type == "EMPTY" and o.name.startswith("eye"):
            make_eye(o, kind, main, look, lid, tilt)
        elif o.type == "EMPTY" and o.name.startswith("dome"):
            ball = sphere(64)
            ball.materials.append(material("glass", (.85, .96, 1), glass=True, coat=0))
            node = bpy.data.objects.new("dome", ball)
            bpy.context.collection.objects.link(node)
            node.parent = o
        elif o.type == "MESH" and o is not body:
            bpy.data.objects.remove(o)
    rig.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(size, 4) @ rig.matrix_world


def turn_bone(rig, name, degrees, axis):
    if not degrees:
        return
    bone = rig.pose.bones[name]
    spot = Matrix.Translation(bone.matrix.translation)
    bone.matrix = spot @ Matrix.Rotation(math.radians(degrees), 4, axis) @ spot.inverted() @ bone.matrix
    bpy.context.view_layer.update()


def accent_of(kind, main):
    from colorsys import hsv_to_rgb, rgb_to_hsv
    h, s, v = rgb_to_hsv(*main)
    return {"sprout": mix(main, rgb("ff8cbf"), .75), "chomp": mix(main, rgb("ffedbf"), .55),
            "bubble": hsv_to_rgb((h + .12) % 1, s * .55, .95)}.get(kind, hsv_to_rgb((h - .03) % 1, min(s * 1.1, 1), v * .55))


def paint_body(body, kind, main):
    """The same recipe as game/shaders/toy_skin.gdshader: red = belly, green = accent, blue = mouth, alpha = crease."""
    mesh = body.data
    masks = mesh.color_attributes[0]
    per_corner = masks.domain == "CORNER"
    seen = [None] * len(mesh.vertices)
    for i, loop in enumerate(mesh.loops):
        seen[loop.vertex_index] = tuple(masks.data[i if per_corner else loop.vertex_index].color)
    belly, accent, mouth, shade = mix(main, rgb("fff2d6"), .78), accent_of(kind, main), rgb("540a1f"), (.62, .42, .85)
    colors = []
    for v, m in zip(mesh.vertices, seen):
        m = m or (0, 0, 0, 1)
        c = mix(mix(mix(main, belly, m[0]), accent, m[1]), mouth, m[2])
        c = mix(c, tuple(x * y for x, y in zip(c, shade)), (1 - smooth(0, .85, v.co.z / 1.4)) * .15)
        colors.append(mix(c, tuple(x * y * .8 for x, y in zip(c, shade)), (1 - smooth(.15, .95, m[3])) * .55))
    paint(mesh, colors)
    mesh.materials.clear()
    mesh.materials.append(material("skin", attribute="paint", rough=.33, coat=.3))
    for p in mesh.polygons:
        p.use_smooth = True


def sphere(steps):
    import bmesh
    mesh, bm = bpy.data.meshes.new("ball"), bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=steps * 2, v_segments=steps, radius=1, matrix=Matrix.Rotation(math.radians(90), 4, "X"))
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    return mesh


def make_eye(marker, kind, main, look, lid, tilt):
    """The same eye as game/shaders/cartoon_eye.gdshader, painted on the points of a fine ball that looks to -Y."""
    from colorsys import hsv_to_rgb, rgb_to_hsv
    h, _, _ = rgb_to_hsv(*main)
    iris = tuple(x ** 2.2 for x in hsv_to_rgb((h + .5) % 1, .65, .42))
    lids = accent_of(kind, main) if kind == "bubble" else main
    side = -1 if marker.name.startswith("eye_L") else 1
    cx, cy = look[0] * .35, look[1] * .35
    disc = lambda x, y, a, b, r: 1 - smooth(-.012, .012, math.hypot(x - a, y - b) - r)
    mesh, colors = sphere(150), []
    for v in mesh.vertices:
        x, y, front = v.co.x, v.co.z, v.co.y < 0
        c = (.98, .97, .95)
        if front:
            c = mix(c, tuple(min(q * (1.9 - 1.2 * smooth(-.6, .6, y - cy)), 1) for q in iris), disc(x, y, cx, cy, .60))
            c = mix(c, rgb("0d0817"), disc(x, y, cx, cy, .43))
            c = mix(c, (1, 1, 1), max(disc(x, y, cx - .17, cy + .24, .155), disc(x, y, cx + .16, cy - .20, .07)))
        top = lid + side * x * tilt
        cover = max(smooth(top - .02, top + .02, y), 1 - smooth(-.97, -.93, y), 1 - smooth(-.02, .02, -v.co.y) if kind == "gloop" else 0)
        colors.append(mix(c, lids, cover))
    paint(mesh, colors)
    mesh.materials.append(material("eye", attribute="paint", rough=.08, coat=.8))
    node = bpy.data.objects.new("eye", mesh)
    bpy.context.collection.objects.link(node)
    node.parent = marker


# ---- light, camera, picture ----

def light(kind, at, power, size, color=(1, 1, 1), to=(0, 0, 1.6)):
    data = bpy.data.lights.new(kind, "AREA")
    data.energy, data.size, data.color = power, size, color
    node = bpy.data.objects.new(kind, data)
    bpy.context.collection.objects.link(node)
    node.matrix_world = Matrix.Translation(at) @ (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_matrix().to_4x4()


def shoot(at, to, wide, shape):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("cam")
    data.lens_unit, data.angle = "FOV", 2 * math.atan(wide / 2 / (Vector(at) - Vector(to)).length)
    node = bpy.data.objects.new("cam", data)
    bpy.context.collection.objects.link(node)
    node.matrix_world = Matrix.Translation(at) @ (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    scene.camera = node
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", SAMPLES, True
    scene.cycles.transparent_max_bounces = 12
    scene.render.threads_mode, scene.render.threads = "FIXED", max(2, (os.cpu_count() or 8) // 3)  # leave the PC room to breathe
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = WIDTH, round(WIDTH * shape)
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.80, .84, 1, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .55
    scene.world = world
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
if WHAT == "logo":
    low = word("INVADERS", 1.62, .06, [BLUE, ORANGE, GREEN, RED, GOLD, PURPLE, BLUE, GREEN], [-5, 3, -3, 2, -2, 3, -3, 6], [.05, 0, .04, 0, .03, 0, .04, .02])
    word("PARTY", 2.05, 1.30, [RED, GOLD, BLUE, GREEN, PURPLE], [-6, 3, -3, 4, 7], [0, .1, .14, .1, 0])
    alien("gloop", RED, (low[0] - .10, -.30, 1.02), .80, yaw=14, lean=-5, arms=(10, 95), look=(.3, .1))
    alien("chomp", GOLD, (low[-1] + .14, -.30, 1.02), .82, yaw=-14, lean=5, arms=(100, 10), look=(-.3, .1), tilt=.12)
    alien("sprout", BLUE, (-1.02, .50, 2.34), .86, lean=-10, arms=(70, 60), look=(.1, -.2))
    alien("bubble", PURPLE, (.92, .50, 2.40), .86, lean=8, arms=(75, 75), look=(-.1, -.15))
    light("key", (-3.5, -6, 7), 620, 3.5, (1, .95, .87))
    light("fill", (5, -6, 2.5), 230, 5, (.86, .90, 1))
    light("rim", (1, 5, 6), 520, 4, (1, .93, .98))
    shoot((0, -26, 3.6), (0, 0, 1.94), 8.35, .505)
else:
    alien("gloop", RED, (0, 0, 0), 1, yaw=8, lean=-3, arms=(55, 70), look=(-.1, 0))
    light("key", (-2.5, -4, 4), 240, 2.5, (1, .95, .87), (0, 0, .9))
    light("fill", (3, -4, 1.5), 90, 3, (.86, .90, 1), (0, 0, .9))
    light("rim", (.5, 3, 3), 220, 3, (1, .93, .98), (0, 0, .9))
    shoot((0, -8, 1.35), (0, 0, .95), 2.05, 1)
