"""Plays the board rules of docs/design/02 thousands of times, without the game. Minigames and the scramble are skill plus luck.
    python tools/board/sim.py            the rules, 2 to 8 players
    python tools/board/sim.py compare    also the first draft and what each rule does
"""
import random, sys

RULES = dict(dice=2, price=20, start=10, rounds=6, spots=lambda n: 1 if n <= 4 else 2, loop=lambda n: 20 if n <= 4 else 26 if n <= 6 else 32,
             first=10, last=6, green=6, both_ways=True, last_double=True, sale=1, help_last=lambda n: 1 if n <= 4 else 2,
             spill=5, shove=0.3, rent=3, flag_part=True, cat="leader", skill=0.7)
TILES = ["green"] * 8 + ["red"] * 4 + ["gadget"] * 4 + ["duel"] * 2 + ["surprise"] * 2


def match(n, r, rng):
    size = r["loop"](n)
    board = [rng.choice(TILES) for _ in range(size)]
    skill = [rng.gauss(0, r["skill"]) for _ in range(n)]
    pos, money, parts, gadgets, flags = [0] * n, [r["start"]] * n, [0] * n, [0] * n, {}
    spots, trail = [], []
    rank = lambda i: (parts[i], money[i], rng.random())
    others = lambda i: [j for j in range(n) if j != i]

    def new_spot():
        free = [t for t in range(size) if t not in spots and all(min((t - p) % size, (p - t) % size) > 3 for p in pos)]
        return rng.choice(free or [t for t in range(size) if t not in spots])

    def spill(i, much):                             # marbles roll away, the others grab them
        much = min(much, money[i]); money[i] -= much
        for _ in range(much):
            money[rng.choice(others(i))] += 1

    for _ in range(r["spots"](n)):
        spots.append(new_spot())
    for turn in range(r["rounds"]):
        order = sorted(range(n), key=rank, reverse=True)
        trail.append(order[0])
        if r["help_last"] and turn > 0:
            for i in order[-r["help_last"](n):]:
                gadgets[i] = min(3, gadgets[i] + 1)
        sold, duels = set(), []
        for i in range(n):                          # the scramble: run, buy, use a gadget
            if gadgets[i] and rng.random() < 0.7:
                gadgets[i] -= 1
                foe = order[0] if order[0] != i and rng.random() < 0.5 else rng.choice(others(i))
                take = min(6, money[foe]); money[foe] -= take; money[i] += take
            roll = sum(rng.randint(1, 6) for _ in range(r["dice"]))
            best = None
            for way in ((1, -1) if r["both_ways"] else (1,)):
                passed = [s for s in spots if 0 < ((s - pos[i]) * way) % size <= roll]
                end = (pos[i] + way * roll) % size
                near = min(min((s - end) % size, (end - s) % size) for s in spots)
                score = (bool(passed) and money[i] >= r["price"], -near, rng.random())
                if best is None or score > best[0]:
                    best = (score, passed, end)
            pos[i] = best[2]
            for s in best[1]:
                if money[i] >= r["price"]:
                    money[i] -= r["price"]; parts[i] += 1; sold.add(s)
        for i in range(n):                          # shoved onto the next tile in the last seconds
            if rng.random() < r["shove"] / (1 + 2.7 ** (skill[i])) * 2:
                pos[i] = (pos[i] + rng.choice((-1, 1))) % size
        if r["cat"] and turn % 2 == 1:              # the cat goes for the leader, and gets others on the way
            target = order[0] if r["cat"] == "leader" else rng.randrange(n)
            for i in range(n):
                if rng.random() < (0.5 if i == target else 0.12):
                    spill(i, 8)
        for i in range(n):
            here, tile = pos[i], board[pos[i]]
            if r["rent"]:
                owner = flags.get(here)
                if owner is not None and owner != i:
                    pay = min(r["rent"], money[i]); money[i] -= pay; money[owner] += pay
                flags[here] = i
            if tile == "green": money[i] += r["green"]
            elif tile == "red": spill(i, r["spill"])
            elif tile == "gadget": gadgets[i] = min(3, gadgets[i] + 1)
            elif tile == "duel": duels.append((i, rng.choice(others(i))))
        for s in sold:
            spots.remove(s); spots.append(new_spot())
        placed = sorted(range(n), key=lambda i: skill[i] + rng.gauss(0, 1), reverse=True)
        factor = 2 if r["last_double"] and turn == r["rounds"] - 1 else 1
        for place, i in enumerate(placed):
            money[i] += factor * round(r["first"] + (r["last"] - r["first"]) * place / (n - 1))
        for a, b in duels:
            win, lose = (a, b) if placed.index(a) < placed.index(b) else (b, a)
            take = min(8, money[lose]); money[lose] -= take; money[win] += take
    for i in range(n):                              # closing sale
        extra = min(r["sale"], money[i] // r["price"]); parts[i] += extra; money[i] -= extra * r["price"]
    if r["rent"] and r["flag_part"]:                # most flags: one more part (shared by everybody with that many)
        count = [sum(o == i for o in flags.values()) for i in range(n)]
        for i in range(n):
            parts[i] += count[i] == max(count)
    end = sorted(range(n), key=rank, reverse=True)
    best, worst = max(range(n), key=lambda i: skill[i]), min(range(n), key=lambda i: skill[i])
    return dict(winner=parts[end[0]], none=sum(c == 0 for c in parts) / n, tie=parts[end[0]] == parts[end[1]],
                half=trail[r["rounds"] // 2] != end[0], late=trail[-1] != end[0], best=end[0] == best, worst=end[0] == worst)


def table(name, r, count=2000):
    print(f"\n{name}\nplayers  winner has  without a part  tie on parts  leader at half loses  leader before last round loses  best player wins  worst wins")
    for n in (2, 4, 8) if "compare" in sys.argv else (2, 3, 4, 6, 8):
        rng = random.Random(n)
        rows = [match(n, r, rng) for _ in range(count)]
        a = {k: sum(x[k] for x in rows) / count for k in rows[0]}
        print(f"{n:>7}  {a['winner']:>10.1f}  {a['none']:>14.0%}  {a['tie']:>12.0%}  {a['half']:>20.0%}  {a['late']:>29.0%}  {a['best']:>16.0%}  {a['worst']:>10.0%}")


table("The rules", RULES)
if "compare" in sys.argv:
    table("First draft: one die, one way round, part for 30, one place", {**RULES, "dice": 1, "price": 30, "both_ways": False, "last_double": False, "sale": 0,
          "help_last": None, "spots": lambda n: 1, "loop": lambda n: 34 if n > 3 else 6 * n + 10, "rent": 0, "cat": None, "shove": 0})
    table("Without flags", {**RULES, "rent": 0})
    table("Flags, but no part for the most flags", {**RULES, "flag_part": False})
    table("Flags cost 6 instead of 3", {**RULES, "rent": 6})
    table("The cat goes for anybody", {**RULES, "cat": "anybody"})
