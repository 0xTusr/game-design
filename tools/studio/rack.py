"""The rack the hats and glasses stand on: two uprights on feet, four boards, and under every end of a board a bracket with a peg."""
from wood import *

WIDE, HIGH, DEEP = 4.4, 4.62, .78
BOARDS = (1.40, 2.90, 4.34)       # the top of each: LobbyRooms puts the hats there
OAK, OAK2, BRASS = oak(), oak(), brass()
OAK.paint = lengthwise; OAK2.paint = upright


def build():
    a = Asset("rack"); a.floor = True
    for z in BOARDS:
        a.part(lambda q, z=z: box((WIDE, DEEP, .11), (0, 0, z - .055), .028, q), OAK)
        # a strip along the front, so nothing rolls off, with a groove on top
        a.part(lambda q, z=z: box((WIDE - .10, .05, .10), (0, -DEEP / 2 + .06, z + .025), .018, q), OAK)
    for s in (-1, 1):
        x = s * (WIDE / 2 - .46)
        a.part(lambda q, x=x: box((.17, .15, HIGH + .15), (x, DEEP / 2 + .02, (HIGH + .15) / 2 + .06), .03, q), OAK2)
        a.part(lambda q, x=x: box((.24, 1.02, .13), (x, .10, .065), .035, q), OAK)
        a.part(lambda q, x=x: lathe([(0, 0)] + soft_line([(.085, 0), (.10, .03), (.07, .06), (.055, .085), (.095, .14), (.10, .20), (.06, .26), (0, .275)], q, 1, 4), 12 * (2 if q > 1 else 1)).move(x, DEEP / 2 + .02, HIGH + .19), BRASS)
        for z in BOARDS:
            y0, y1 = DEEP / 2 - .05, -DEEP / 2 + .20
            # a curled bracket: up the post, out under the board, and a bow between the two
            a.part(lambda q, x=x, z=z, y0=y0: box((.10, .035, .56), (x, y0 - .012, z - .39), .012, q), BRASS)
            a.part(lambda q, x=x, z=z, y0=y0, y1=y1: box((.10, y0 - y1, .03), (x, (y0 + y1) / 2, z - .127), .010, q), BRASS)
            a.part(lambda q, x=x, z=z, y0=y0, y1=y1: tube([(x, y0 - .02, z - .62), (x, y0 - .13, z - .50), (x, y1 + .22, z - .27), (x, y1 + .06, z - .15)], [.020, .028, .028, .020], 6 * (2 if q > 1 else 1), 4 * (2 if q > 1 else 1)), BRASS)
            a.part(lambda q, x=x, z=z, y0=y0: join([ball((.026, .016, .026), (x, y0 - .034, z + d), 8, 1 if q == 1 else 2) for d in (-.22, -.56)]), BRASS)
    # two crossed laths behind, or it would lean
    for s in (-1, 1):
        a.part(lambda q, s=s: box((3.72, .045, .11), (0, 0, 0), .014, q).turn(y=s * 21).move(0, DEEP / 2 + (.075 if s > 0 else .12), 2.1), OAK)
    a.build(1024)


if __name__ == "__main__":
    build()
