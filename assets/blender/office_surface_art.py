"""Original, deterministic raster artwork packed into the office .blend and GLB."""

import numpy as np


def wood(width, height, tint, planks=False):
    rng = np.random.default_rng(1307)
    y, x = np.mgrid[0:height, 0:width]
    rows = 7 if planks else 1
    row = np.minimum(y * rows // height, rows - 1)
    local_y = y - row * height / rows
    drift = 2.9 * np.sin(x * .013 + row * 4) + 1.7 * np.sin(x * .037 - row * 7)
    grain = local_y + drift
    for cx, cy in [(width * .26, height * .30), (width * .77, height * .61)]:
        radius = ((x - cx) / 25) ** 2 + ((y - cy) / 6) ** 2
        grain += 6 * np.exp(-.12 * radius) * np.sign(y - cy)
    value = .87 + .082 * np.sin(grain * .69) + .047 * np.sin(grain * 1.77)
    value += .04 * np.sin(local_y * .17 + drift * .6) + rng.normal(0, .016, x.shape)
    if planks:
        joint = width * (.23 + (row * .37) % .57)
        value *= rng.uniform(.84, 1.14, rows)[row] * np.where(x < joint, .97, 1.04)
        value *= np.where((local_y < 1.6) | (abs(x - joint) < 1.2), .63, 1)
        value *= np.where((local_y > 1.6) & (local_y < 3), 1.08, 1)
    return value[..., None] * np.asarray(tint)


def rug():
    rng = np.random.default_rng(229)
    y, x = np.mgrid[0:512, 0:768]
    u = (x + .5) / 768
    v = (y + .5) / 512
    edge = np.minimum(np.minimum(u, 1 - u) * 1.5, np.minimum(v, 1 - v))
    palette = np.array([[.28, .10, .105], [.41, .16, .16], [.16, .19, .17],
                        [.61, .46, .30], [.48, .31, .22], [.14, .105, .10]])
    tile_x = (u * 7.0) % 1 - .5
    tile_y = (v * 5.0) % 1 - .5
    theta = np.arctan2(tile_y, tile_x)
    petal = np.hypot(tile_x, tile_y) - (.20 + .095 * np.cos(theta * 6))
    index = np.where(petal < 0, 1, 0)
    index[abs(petal) < .025] = 4
    index[np.hypot(tile_x, tile_y) < .06] = 3
    a, b = abs(u - .5), abs(v - .5)
    medallion = a + b * .73 + .012 * np.cos(b * 122)
    index[medallion < .17] = 2
    index[abs(medallion - .17) < .009] = 3
    index[abs(medallion - .12) < .008] = 4
    index[medallion < .064] = 1
    index[abs(medallion - .055) < .008] = 3
    border = (edge < .088) & (edge > .023)
    along = np.where(abs(u - .5) * 1.5 > abs(v - .5), v, u)
    vine = .051 + .019 * np.sin(along * 2 * np.pi * 13)
    index[border] = 5
    index[border & (abs(edge - vine) < .008)] = 4
    index[border & (abs(edge - .052) < .022) & ((along * 26) % 1 < .18)] = 3
    index[(abs(edge - .089) < .005) | (abs(edge - .022) < .004)] = 3
    index[edge < .012] = 4
    fibers = .90 + .08 * ((x + y) % 2) + rng.uniform(-.10, .10, x.shape)
    return palette[index] * fibers[..., None]


def city():
    rng = np.random.default_rng(641)
    y, x = np.mgrid[0:512, 0:1024]
    haze = np.exp(-((x - 570) / 520) ** 2 - ((y - 182) / 215) ** 2)
    image = np.array([.035, .075, .14]) + haze[..., None] * [.12, .19, .29]
    for layer, count in enumerate((36, 23, 13)):
        for left in np.linspace(-40, 1010, count).astype(int):
            left += int(rng.integers(-12, 15))
            width = int(rng.integers(27, 52) + layer * 15)
            top = int(rng.integers(135 - layer * 34, 390 - layer * 51))
            right = min(1024, left + width)
            left = max(0, left)
            if right <= left:
                continue
            shade = np.asarray([.094, .153, .218]) * (.98 - layer * .20)
            image[:top, left:right] = shade * rng.uniform(.73, 1.25)
            lip = max(left + 1, right - 5)
            image[:top, lip:right] *= .66
            image[top:top + 2, left:right] = shade * 1.28
            if rng.random() < .32 and right - left > 14:
                mid = (left + right) // 2
                image[top:top + 12, mid - 7:mid + 8] = shade * .85
                image[top + 12:top + 27, mid:mid + 1] = shade * .9
            for wy in range(9, top - 7, 12 + layer * 3):
                for wx in range(left + 5, right - 5, 8 + layer * 2):
                    if rng.random() > .34:
                        continue
                    tint = np.array([.90, .68, .40]) if rng.random() < .50 else np.array([.40, .65, .82])
                    tint *= rng.uniform(.38, .92)
                    image[wy - 2:wy + 6, wx - 2:wx + 6] += tint * .13
                    image[wy:wy + 4, wx:wx + 4] = tint
    image = image * .84 + haze[..., None] * [.035, .070, .10]
    for _ in range(390):
        rx, ry = rng.integers((4, 0), (1017, 511))
        length = int(rng.integers(6, 69))
        for k in range(min(length, 512 - ry)):
            sx = rx + k // 15
            strength = (1 - k / length) * rng.uniform(.30, .52)
            image[ry + k, sx] += np.array([.19, .25, .32]) * strength
    image += rng.normal(0, .009, (512, 1024, 1))
    return image


def archive_still(kind, print_border):
    """Small monochrome illustrations for inactive monitors and board dressing."""
    rng = np.random.default_rng(215 + kind)
    y, x = np.mgrid[0:160, 0:224]
    u, v = x / 224, y / 160
    vanishing = (.24 + .14 * kind) % .77
    inset = (abs(u - vanishing) < .20) & (v > .33) & (v < .79)
    tone = np.where(v > .40 + .46 * abs(u - vanishing), .28, .17)
    tone += np.where(v > .72 + .19 * abs(u - vanishing), -.125, 0)
    tone[inset] = .42
    seam = inset & ((x + 3) % 22 < 2)
    tone[seam] *= .69
    plank = (v < .40) & (abs((u - vanishing) / (1.18 - v) * 13 % 1 - .5) < .018)
    tone[plank] *= .77
    for index in range(2 + kind % 3):
        left, bottom = rng.integers((23, 31), (170, 67))
        span, tall = rng.integers((16, 23), (48, 62))
        mask = (x > left) & (x < left + span) & (y > bottom) & (y < bottom + tall)
        tone[mask] = .15 + index * .074
        tone[mask & (x < left + 4)] *= .60
        tone[mask & ((y > bottom + tall - 4) | (y < bottom + 3))] += .09
    grain = rng.normal(0, .027, x.shape)
    if print_border:
        image = (tone + grain)[..., None] * [1.14, 1.02, .86]
        image[(x < 8) | (x > 216) | (y < 16) | (y > 152)] = [.82, .76, .64]
        return image
    scan = np.where(y % 4 == 0, .84, 1.0)
    marker = ((y > 139) & (y < 145) & (x > 11) & (x < 42) & ((x + kind) % 6 < 4))
    tone[marker] = .74
    return ((tone + grain) * scan)[..., None] * [.75, 1.01, 1.10]


def memo():
    rng = np.random.default_rng(381)
    y, x = np.mgrid[0:256, 0:192]
    tone = rng.uniform(.92, 1.02, x.shape)
    tone *= .94 + .06 * np.cos((y - 126) / 90) * np.cos((x - 96) / 80)
    image = tone[..., None] * np.array([.78, .70, .52])
    image[204:210, 20:97] *= [.36, .41, .47]
    image[189:192, 20:172] *= [.57, .41, .38]
    for row in range(7):
        cursor = 21
        top = 173 - row * 15
        while cursor < (166 if row % 3 else 129):
            for _ in range(int(rng.integers(2, 7))):
                pattern = rng.random((7, 3)) > .40
                image[top - 7:top, cursor:cursor + 3][pattern] *= .42
                cursor += 5
            cursor += 6
    image[40:43, 104:155] *= [.66, .45, .43]
    return image


def framed_print(plan):
    rng = np.random.default_rng(641 if plan else 893)
    y, x = np.mgrid[0:256, 0:400]
    field = (.92 + .05 * np.cos((x - 180) / 95) + rng.uniform(-.04, .035, x.shape))
    if plan:
        ink = ((x % 16 == 0) | (y % 16 == 0)) & (x > 22) & (x < 377) & (y > 20) & (y < 235)
        field[ink] *= .90
        for left, right, bottom, top in ((48, 346, 44, 207), (92, 246, 77, 161),
                                          (244, 313, 94, 207), (47, 94, 111, 156)):
            box = (((abs(x-left) < 2) | (abs(x-right) < 2)) & (y >= bottom) & (y <= top)
                   | ((abs(y-bottom) < 2) | (abs(y-top) < 2)) & (x >= left) & (x <= right))
            field[box] *= .41
        field[(y == 26) & (x > 70) & (x < 321) & ((x % 6) < 3)] *= .38
    else:
        for _ in range(43):
            left, bottom = rng.integers((23, 29), (355, 205))
            width, height = rng.integers((12, 9), (29, 35))
            scale = rng.uniform(.50, .84)
            field[bottom:bottom+height, left:left+width] *= scale
        street = abs(y - (33 + .35 * x + 16 * np.sin(x / 68))) < 7
        field[street] = .90
        field[(abs(y - (33 + .35 * x + 16 * np.sin(x / 68))) < 2) & (x % 14 < 9)] *= .48
    field[(x < 11) | (x > 388) | (y < 11) | (y > 244)] *= .74
    return field[..., None] * np.array([.69, .66, .535] if plan else [.67, .68, .56])
