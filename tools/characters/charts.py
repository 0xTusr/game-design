"""Cuts a round surface into patches that lie flat well: about `count` of them, each facing roughly one way, with short borders.
Patches grow from their middles over the triangles; then every middle moves to the heart of its patch and they grow again."""
import heapq
import numpy as np
from numba import njit


@njit(cache=True)
def _grow(near, mid, nor, seeds, ways, bend):
    n = len(near); own = np.full(n, -1, np.int64); cost = np.full(n, 1e30); heap = [(0.0, -1, -1)]
    for k in range(len(seeds)):
        cost[seeds[k]] = 0.0; heapq.heappush(heap, (0.0, int(seeds[k]), k))
    while heap:
        c, t, k = heapq.heappop(heap)
        if t < 0 or own[t] >= 0: continue
        own[t] = k
        for j in range(3):
            o = near[t, j]
            if o < 0 or own[o] >= 0: continue
            d = np.sqrt(((mid[t] - mid[o]) ** 2).sum()); off = 1.0 - (nor[o] * ways[k]).sum()
            e = c + d * (1.0 + bend * off * off * off)
            if e < cost[o]: cost[o] = e; heapq.heappush(heap, (e, int(o), k))
    return own, cost


def neighbours(f):
    a = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); a.sort(1)
    key = a[:, 0].astype(np.int64) * (int(f.max()) + 1) + a[:, 1]; order = np.argsort(key, kind="stable"); k = key[order]
    near = np.full(3 * len(f), -1, np.int64); same = np.nonzero(k[1:] == k[:-1])[0]
    near[order[same]] = order[same + 1] % len(f); near[order[same + 1]] = order[same] % len(f)
    return near.reshape(3, len(f)).T.copy()


def charts(v, f, count=38, bend=14.0, rounds=9):
    near = neighbours(f); p = v[f].astype(np.float64); mid = p.mean(1)
    nor = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); area = np.linalg.norm(nor, axis=1, keepdims=True); nor /= np.maximum(area, 1e-15)
    seeds = [int(np.argmax(mid[:, 1]))]; far = np.full(len(f), 1e30)  # spread out, over places and over directions
    for _ in range(count - 1):
        s = seeds[-1]; far = np.minimum(far, ((mid - mid[s]) ** 2).sum(1) + .012 * ((nor - nor[s]) ** 2).sum(1)); seeds.append(int(np.argmax(far)))
    seeds = np.array(seeds); ways = nor[seeds]
    for r in range(rounds):
        own, cost = _grow(near, mid, nor, seeds, ways, bend)
        for piece in np.unique(own[own >= 0]) if r < rounds - 1 else []:
            on = np.nonzero(own == piece)[0]; way = (nor[on] * area[on]).sum(0); way /= max(np.linalg.norm(way), 1e-9)
            heart = (mid[on] * area[on]).sum(0) / area[on].sum()
            ways[piece] = way; seeds[piece] = on[np.argmin(((mid[on] - heart) ** 2).sum(1) + .02 * (1 - nor[on] @ way))]
    left = np.nonzero(own < 0)[0]  # loose bits nobody reached: each two patches, front and back: a closed ball does not lie flat
    label = own.max() + 1
    for t in left:
        if own[t] >= 0: continue
        todo = [t]; own[t] = label
        while todo:
            for o in near[todo.pop()]:
                if o >= 0 and own[o] < 0 and (nor[o, 2] > 0) == (nor[t, 2] > 0): own[o] = label; todo.append(o)
        label += 1
    return own
