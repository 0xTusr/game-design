"""Runs inside Blender for skin.py: cuts the surface open along the borders of its patches (charts.py) and lays them flat, none over another."""
import os, sys
import bpy
import numpy as np



def doubled(t, size=200):
    """How much of this patch lies on top of itself (triangles laid flat)."""
    q = t.astype(np.float64) - t.min((0, 1)); q = q * (size / max(q.max(), 1e-12)); hits = np.zeros((size + 1, size + 1), np.int32)
    for a, b, c in q:
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        x, y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        w0 = ((b[0] - x) * (c[1] - y) - (b[1] - y) * (c[0] - x)) / area; w1 = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area
        hits[y0:y1, x0:x1] += (w0 > .001) & (w1 > .001) & (1 - w0 - w1 > .001)
    return (hits > 1).sum() / max((hits > 0).sum(), 1)


def halves(mid, nor):
    """Two groups of triangles, by where they are and which way they face. Gives back who is in the second."""
    x = np.concatenate([(mid - mid.mean(0)) / max(np.ptp(mid, 0).max(), 1e-9) * 2, nor * .8], 1)
    axis = np.linalg.svd(x - x.mean(0), full_matrices=False)[2][0]; side = (x - x.mean(0)) @ axis > 0
    for _ in range(12):
        if side.all() or not side.any(): break
        side = ((x - x[side].mean(0)) ** 2).sum(1) < ((x - x[~side].mean(0)) ** 2).sum(1)
    if side.all() or not side.any(): side = np.arange(len(x)) >= len(x) // 2
    return side


def calm(side, on, beside):
    """Makes two scattered groups two whole pieces: crumbs go over to whatever lies round them."""
    place = np.full(len(beside), -1, np.int64); place[on] = np.arange(len(on)); near = np.where(beside[on] >= 0, place[beside[on]], -1)
    for _ in range(6):
        other = np.where(near >= 0, side[near], side[:, None]); side = other.sum(1) + side * 1.0 >= 2
    for _ in range(3):
        group = np.full(len(on), -1); size = []
        for t in range(len(on)):
            if group[t] >= 0: continue
            todo = [t]; group[t] = len(size); n = 0
            while todo:
                k = todo.pop(); n += 1
                for o in near[k]:
                    if o >= 0 and group[o] < 0 and side[o] == side[k]: group[o] = group[t]; todo.append(o)
            size.append(n)
        small = np.array(size)[group] < max(6, len(on) * .06)
        if not small.any(): break
        flip = small & (np.where(near >= 0, side[near] != side[:, None], False).any(1)); side = np.where(np.isin(group, np.unique(group[flip])), ~side, side)
    return side


folder, count = sys.argv[sys.argv.index("--") + 1:][:2]
for i in range(int(count)):
    d = np.load(os.path.join(folder, f"{i}.npz")); own = d["own"]
    me = bpy.data.meshes.new("m"); me.from_pydata(d["v"].tolist(), [], d["f"].tolist()); me.uv_layers.new(name="place")
    ob = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(ob)
    order = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", order); assert (order.reshape(-1, 3) == d["f"]).all()
    edge = np.empty(len(me.loops), np.int32); me.loops.foreach_get("edge_index", edge)
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    uv = np.empty(len(me.loops) * 2, np.float32); p = d["v"][d["f"]]; mid = p.mean(1); nor = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)
    of = np.argsort(edge, kind="stable"); same = np.nonzero(edge[of][1:] == edge[of][:-1])[0]
    beside = np.full(len(edge), -1, np.int64); beside[of[same]] = of[same + 1] // 3; beside[of[same + 1]] = of[same] // 3; beside = beside.reshape(-1, 3)  # the three triangles next to each
    for again in range(9):  # a patch that folds over itself when it is laid flat is cut in two, until none does
        low, high = np.full(len(me.edges), 1 << 30), np.full(len(me.edges), -1)
        np.minimum.at(low, edge, np.repeat(own, 3)); np.maximum.at(high, edge, np.repeat(own, 3))
        me.edges.foreach_set("use_seam", low != high)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.unwrap(method="ANGLE_BASED", fill_holes=True, correct_aspect=False, margin=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
        me.uv_layers["place"].data.foreach_get("uv", uv); t = uv.reshape(-1, 3, 2)
        bad = [piece for piece in np.unique(own) if doubled(t[own == piece]) > .002]
        if not bad or again == 8: break
        for piece in bad:
            on = np.nonzero(own == piece)[0]
            if len(on) < 8: continue
            side = calm(halves(mid[on], nor[on]), on, beside)
            if side.any() and not side.all(): own[on[side]] = own.max() + 1
    seen = np.zeros(len(own), bool); bits = []  # how many bits that hang together
    for t in range(len(own)):
        if seen[t]: continue
        todo = [t]; seen[t] = True; n = 0
        while todo:
            k = todo.pop(); n += 1
            for o in beside[k]:
                if o >= 0 and not seen[o] and own[o] == own[k]: seen[o] = True; todo.append(o)
        bits.append(n)
    print(f"UNFOLD {i}: {len(bits)} bits ({sum(b < 6 for b in bits)} crumbs), {len(np.unique(own))} patches, cut {again} times, still folded {len(bad)}")
    # every patch as large as it is on the toy (Blender's own way of doing this blows slivers up until nothing else fits)
    layer = me.uv_layers["place"].data; uv = uv.reshape(-1, 3, 2)
    for piece in np.unique(own):
        on = own == piece; q, t = p[on], uv[on]
        real = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1).sum(); a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        flat = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum(); long = np.ptp(t.reshape(-1, 2), 0).max()
        uv[on] = t * min((real / max(flat, 1e-12)) ** .5, 1.6 * np.linalg.norm(np.ptp(q.reshape(-1, 3), 0)) / max(long, 1e-9))
    layer.foreach_set("uv", uv.reshape(-1)); bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="ADD", margin=0.0025, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers["place"].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 3, 2); uv[..., 1] = 1 - uv[..., 1]  # Blender counts from below, glTF from above
    np.save(os.path.join(folder, f"{i}_uv.npy"), uv)
    bpy.data.objects.remove(ob, do_unlink=True)
