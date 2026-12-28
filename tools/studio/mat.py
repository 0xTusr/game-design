"""The foam mat of the room: real pieces that hook into each other, every edge rounded, in a floor of 18 x 14.4 m. Nothing is baked: the corners carry the shade (red) and which piece it is (green), foam.png is the grain."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
from studio import GAME

CELL, NX, NZ, GAP, SOFT = 1.8, 10, 8, .014, .038
rng = np.random.default_rng(11)


def knob():
    """The tab of a puzzle piece, along x from 0 to 1, how far out in y (metres): a neck and a round head."""
    r, neck = .21, .125
    head = [(CELL / 2 - r * math.sin(t), .205 - r * .94 * math.cos(t)) for t in np.radians(np.linspace(52, 308, 13))]
    return [(CELL / 2 - neck, 0)] + head + [(CELL / 2 + neck, 0)]


def side(p, q, way):
    """From corner p to corner q (points), the tab to the left (way 1), to the right (-1) or none (0)."""
    p, q = np.array(p, float), np.array(q, float); d = (q - p) / CELL; n = np.array([-d[1], d[0]])
    out = [tuple(p)]
    if way:
        for x, y in knob(): out.append(tuple(p + d * x + n * y * way))
    return out


def inset(o, by):
    """Every point of the outline moved inwards."""
    o = np.array(o); a, b = np.roll(o, 1, 0), np.roll(o, -1, 0)
    e1, e2 = o - a, b - o; e1 /= np.linalg.norm(e1, axis=1, keepdims=True); e2 /= np.linalg.norm(e2, axis=1, keepdims=True)
    n1, n2 = np.stack([-e1[:, 1], e1[:, 0]], -1), np.stack([-e2[:, 1], e2[:, 0]], -1)
    m = n1 + n2; m /= np.linalg.norm(m, axis=1, keepdims=True); k = np.clip((m * n1).sum(1), .5, 1)
    return o + m * (by / k)[:, None]


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    across = rng.choice([-1, 1], (NX, NZ + 1)); down = rng.choice([-1, 1], (NX + 1, NZ))
    across[:, 0] = across[:, -1] = 0; down[0, :] = down[-1, :] = 0
    bm = bmesh.new(); col = bm.loops.layers.color.new("shade")
    for i in range(NX):
        for j in range(NZ):
            x0, y0 = (i - NX / 2) * CELL, (j - NZ / 2) * CELL; x1, y1 = x0 + CELL, y0 + CELL
            o = side((x0, y0), (x1, y0), across[i, j]) + side((x1, y0), (x1, y1), down[i + 1, j])
            top = [tuple(c) for c in side((x0, y1), (x1, y1), across[i, j + 1])[1:]][::-1]; left = [tuple(c) for c in side((x0, y0), (x0, y1), down[i, j])[1:]][::-1]
            o = o + [(x1, y1)] + top + [(x0, y1)] + left
            o = [c for k, c in enumerate(o) if math.dist(c, o[k - 1]) > 1e-4]
            # rings from the gap up over the round edge to the top
            rings = [(GAP * .5, -.13, .30), (GAP * .5, -SOFT, .62), (GAP * .5 + SOFT * .30, -SOFT * .30, .88), (GAP * .5 + SOFT, 0, 1.0)]
            tilt = rng.uniform(-.0016, .0016, 2); lift = rng.uniform(-.003, .003)
            rows = []
            for by, z, s in rings:
                p = inset(o, by); rows.append(([bm.verts.new((a, b, z + lift + tilt @ np.array([a - x0 - .9, b - y0 - .9]))) for a, b in p], s))
            tone = ((i + j) % 2) * .5 + rng.uniform(0, .45)
            k = len(o)
            for (r0, s0), (r1, s1) in zip(rows, rows[1:]):
                for a in range(k):
                    b = (a + 1) % k; f = bm.faces.new((r0[a], r0[b], r1[b], r1[a])); f.smooth = True
                    for lp, s in zip(f.loops, (s0, s0, s1, s1)): lp[col] = (s, tone, 0, 1)
            top_ = rows[-1][0]
            for t in tessellate_polygon([[Vector((v.co.x, v.co.y, 0)) for v in top_]]):
                f = bm.faces.new([top_[c] for c in t]); f.smooth = True
                f.normal_update()
                if f.normal.z < 0: f.normal_flip()
                for lp in f.loops: lp[col] = (1, tone, 0, 1)
    me = bpy.data.meshes.new("mat"); bm.to_mesh(me); bm.free()
    # the flat top stays flat: its corners look straight up
    ns = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("normal", ns); ns = ns.reshape(-1, 3)
    co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    ns[co[:, 2] > -.006] = (0, 0, 1)
    me.normals_split_custom_set_from_vertices([tuple(c) for c in ns])
    ob = bpy.data.objects.new("mat", me); bpy.context.scene.collection.objects.link(ob); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(GAME, "studio", "mat.glb"), export_format="GLB", use_selection=True, export_normals=True, export_texcoords=False, export_yup=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="NONE")
    print(f"STUDIO mat: {len(me.polygons)} faces")


if __name__ == "__main__":
    build()
