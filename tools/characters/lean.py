"""Makes a mesh lean: takes away every triangle nobody would miss, and keeps shape, colour borders and soft shadows.

`lean(v, a, f, near, tint)` collapses edges as long as nothing moves more than `near` metres and no colour changes more than about
near / tint. It measures both at once (Garland & Heckbert's error quadrics, in place + colour). Our clay comes out of a grid of cubes with
the same tiny triangles on a flat wall as on a corner: a crate had 104,000, and needs 4,000.
"""
import numpy as np
from numba import njit


@njit(cache=True)
def _quadrics(p, f, d):
    n = len(p)
    q = np.zeros((n, d, d)); b = np.zeros((n, d)); c = np.zeros(n); w = np.zeros(n)
    for t in range(len(f)):
        x, y, z = p[f[t, 0]], p[f[t, 1]], p[f[t, 2]]
        e1 = y - x; l1 = np.sqrt((e1 * e1).sum())
        if l1 < 1e-12: continue
        e1 = e1 / l1
        r = z - x; e2 = r - e1 * (e1 * r).sum(); l2 = np.sqrt((e2 * e2).sum())
        if l2 < 1e-12: continue
        e2 = e2 / l2
        area = l1 * l2 * 0.5
        s1, s2 = (x * e1).sum(), (x * e2).sum()
        lin = e1 * s1 + e2 * s2 - x
        con = (x * x).sum() - s1 * s1 - s2 * s2
        for k in range(3):
            i = f[t, k]
            for m in range(d):
                b[i, m] += lin[m] * area
                for o in range(d):
                    q[i, m, o] += ((1.0 if m == o else 0.0) - e1[m] * e1[o] - e2[m] * e2[o]) * area
            c[i] += con * area; w[i] += area
    return q, b, c, w


@njit(cache=True)
def _cost(q, b, c, w, x):
    s = c
    d = len(x)
    for m in range(d):
        s += 2.0 * b[m] * x[m]
        for o in range(d):
            s += q[m, o] * x[m] * x[o]
    return max(s, 0.0) / max(w, 1e-15)


@njit(cache=True)
def _flips(p, f, list_, count, me, other, at):
    """Would a triangle round `me` turn over, or become a sliver, if `me` goes to `at`?"""
    for j in range(count):
        t = list_[j]
        i0, i1, i2 = f[t, 0], f[t, 1], f[t, 2]
        if i0 == other or i1 == other or i2 == other: continue
        if i1 == me: i0, i1, i2 = i1, i2, i0
        elif i2 == me: i0, i1, i2 = i2, i0, i1
        x, y, z = p[me, :3], p[i1, :3], p[i2, :3]
        u, v = y - x, z - x
        n0 = np.array([u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]])
        u, v = y - at[:3], z - at[:3]
        n1 = np.array([u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]])
        l0, l1 = np.sqrt((n0 * n0).sum()), np.sqrt((n1 * n1).sum())
        g = z - y
        long = max((u * u).sum(), (v * v).sum(), (g * g).sum())
        if l1 < 0.035 * long: return True
        if l0 > 1e-14 and (n0 * n1).sum() < 0.35 * l0 * l1: return True
    return False


@njit(cache=True)
def _round(p, f, q, b, c, w, most):
    """One pass: every edge that may go, the cheapest first, no two that touch each other."""
    n, m = len(p), len(f)
    start = np.zeros(n + 1, np.int64)
    for t in range(m):
        for k in range(3): start[f[t, k] + 1] += 1
    for i in range(n): start[i + 1] += start[i]
    fill = start[:-1].copy(); ring = np.empty(3 * m, np.int64)
    for t in range(m):
        for k in range(3):
            i = f[t, k]; ring[fill[i]] = t; fill[i] += 1
    edges = np.empty((3 * m, 2), np.int64); costs = np.empty(3 * m); ways = np.empty(3 * m, np.int64); count = 0
    for t in range(m):
        for k in range(3):
            i, j = f[t, k], f[t, (k + 1) % 3]
            if i > j: continue
            qq, bb, cc, ww = q[i] + q[j], b[i] + b[j], c[i] + c[j], w[i] + w[j]
            best, way = 1e30, 0
            for o in range(3):
                x = p[i] if o == 0 else (p[j] if o == 1 else (p[i] + p[j]) * 0.5)
                e = _cost(qq, bb, cc, ww, x)
                if e < best: best, way = e, o
            if best < most:
                g = p[i, :3] - p[j, :3]
                edges[count, 0] = i; edges[count, 1] = j; ways[count] = way
                costs[count] = best + 1e-4 * most * np.sqrt((g * g).sum()); count += 1
    order = np.argsort(costs[:count])
    busy = np.zeros(n, np.bool_); to = np.arange(n); done = 0
    mark = np.full(n, -1, np.int64)
    for s in range(count):
        e = order[s]; i, j = edges[e, 0], edges[e, 1]
        if busy[i] or busy[j]: continue
        # The two may share two neighbours only, or the mesh folds onto itself.
        shared = 0
        for r in range(start[i], start[i + 1]):
            for k in range(3): mark[f[ring[r], k]] = e
        for r in range(start[j], start[j + 1]):
            for k in range(3):
                v = f[ring[r], k]
                if v != i and v != j and mark[v] == e: shared += 1; mark[v] = -1
        if shared != 2: continue
        at = p[i].copy() if ways[e] == 0 else (p[j].copy() if ways[e] == 1 else (p[i] + p[j]) * 0.5)
        if _flips(p, f, ring[start[i]:start[i + 1]], start[i + 1] - start[i], i, j, at): continue
        if _flips(p, f, ring[start[j]:start[j + 1]], start[j + 1] - start[j], j, i, at): continue
        for r in range(start[i], start[i + 1]):
            for k in range(3): busy[f[ring[r], k]] = True
        for r in range(start[j], start[j + 1]):
            for k in range(3): busy[f[ring[r], k]] = True
        p[i] = at; q[i] += q[j]; b[i] += b[j]; c[i] += c[j]; w[i] += w[j]
        to[j] = i; done += 1
    keep = 0
    for t in range(m):
        x, y, z = to[f[t, 0]], to[f[t, 1]], to[f[t, 2]]
        if x != y and y != z and x != z:
            f[keep, 0] = x; f[keep, 1] = y; f[keep, 2] = z; keep += 1
    return done, keep


def lean(v, a, f, near=0.0015, tint=0.03):
    """v places, a colours (0 to 1), f triangles. Gives back places, colours, triangles."""
    p = np.concatenate([v, np.asarray(a) * tint], 1).astype(np.float64)
    f = f.astype(np.int64).copy()
    q, b, c, w = _quadrics(p, f, p.shape[1])
    for step in (0.05, 0.3, 1.0):  # the obvious ones first
        while True:
            done, keep = _round(p, f, q, b, c, w, (near * step) ** 2)
            f = f[:keep]
            if done < max(8, 0.004 * keep): break
    used, f = np.unique(f, return_inverse=True)
    p = p[used]
    return p[:, :3].astype(np.float32), (p[:, 3:] / tint).astype(np.float32), f.reshape(-1, 3).astype(np.uint32)
