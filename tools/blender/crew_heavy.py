"""Mesh construction for the varsity-jacket hero."""

from math import cos, pi, sin


def build(m):
    skin = "8B492C"
    warm = "A65F39"
    dark_skin = "613322"
    shade = "39201A"
    hair = "211A1C"
    hair_light = "38292A"
    gold = "B87919"
    gold_light = "D79A32"
    gold_dark = "93601C"
    cream = "D1B494"
    cream_light = "E1C6A5"
    navy = "272536"
    rib = "21222C"
    pants = "323046"
    stitch = "DCBF92"

    def line(bone, color, points, radius, n=6):
        m.tube(bone, color, [(*point, radius) for point in points], n=n)

    def point(row, angle):
        z, rx, ry, cy, _ = row
        return (rx * sin(angle), cy + ry * cos(angle), z)

    # Cotton tee, standing collar and jacket with an open front.
    m.loft("Hips", navy, [
        (.92, .175, .121, 0, 0), (1.03, .246, .143, 0, 0),
        (1.12, .237, .143, 0, 0),
    ], n=20)
    m.loft("Spine", navy, [
        (1.02, .23, .142, 0, 0), (1.10, .243, .151, 0, 0),
        (1.19, .251, .157, 0, .005), (1.31, .278, .171, 0, .004),
        (1.38, .285, .155, 0, .004),
    ], n=24)
    m.loft("Chest", navy, [
        (1.27, .259, .158, 0, .004), (1.36, .29, .17, 0, .004),
        (1.46, .282, .153, 0, .003), (1.54, .20, .120, 0, .006),
        (1.569, .101, .089, 0, .005),
    ], n=24)
    m.loft("Neck", skin, [
        (1.52, .105, .084, 0, 0), (1.57, .096, .084, 0, .008),
        (1.62, .086, .079, 0, .016), (1.68, .085, .082, 0, .018),
    ], n=20)

    jacket = [
        (1.006, .235, .161, .002, .29), (1.015, .254, .175, 0, .26),
        (1.045, .256, .179, 0, .25), (1.075, .264, .18, 0, .25),
        (1.116, .275, .183, .002, .25), (1.174, .268, .186, .005, .24),
        (1.257, .279, .191, .002, .25), (1.356, .302, .194, .002, .26),
        (1.436, .322, .182, -.002, .27), (1.503, .348, .151, -.008, .29),
        (1.544, .332, .131, -.005, .33), (1.578, .242, .116, 0, .41),
        (1.603, .139, .108, .002, .52), (1.624, .098, .096, .004, .65),
    ]
    sections = 36

    def section_point(row, index):
        opening = row[4]
        return point(row, opening + (2 * pi - 2 * opening) * index / sections)

    for index, (bottom, top) in enumerate(zip(jacket, jacket[1:])):
        zone = "Spine" if index < 7 else "Chest"
        for segment in range(sections):
            color = rib if index < 3 or index >= 12 else gold
            if index in (3, 4, 8) and segment in (4, 5, 6, 29, 30, 31):
                color = "B57517"
            m.patch(zone, color, [
                section_point(bottom, segment + 1), section_point(bottom, segment),
                section_point(top, segment), section_point(top, segment + 1),
            ])

    for height, radius in [(1.024, .004), (1.038, .004), (1.056, .0035)]:
        row = (height, .257 if height < 1.045 else .261, .181, 0, .27)
        line("Spine", cream, [section_point(row, i) for i in range(sections + 1)], radius)
    for height, rx, ry in [(1.609, .126, .109), (1.620, .111, .103)]:
        row = (height, rx, ry, .004, .58)
        line("Chest", cream, [section_point(row, i) for i in range(sections + 1)], .0037)

    for sign in (-1, 1):
        for start, stop, zone in [(0, 8, "Spine"), (7, 14, "Chest")]:
            rim = [point(row, sign * row[4]) for row in jacket[start:stop]]
            line(zone, gold_dark, rim, .010)
            line(zone, gold_light, [(x + .009 * sign, y + .003, z) for x, y, z in rim], .0045)
        for index, row in enumerate(jacket[2:12:2]):
            x, y, z = point(row, sign * row[4])
            zone = "Spine" if index < 3 else "Chest"
            m.ball(zone, "6D512F", (x + .016 * sign, y + .008, z), (.011, .006, .011), n=10, rings=5)
            m.ball(zone, "D6C4AC", (x + .016 * sign, y + .012, z), (.008, .004, .008), n=10, rings=5)

        welt = [(sign * .159, .155, 1.089), (sign * .211, .128, 1.183)]
        line("Spine", gold_dark, welt, .012)
        line("Spine", cream, [(x, y + .008, z) for x, y, z in welt], .007)
        line("Spine", gold_light, [
            (sign * .122, .169, 1.102), (sign * .152, .159, 1.115),
            (sign * .191, .141, 1.124),
        ], .0035)
        line("Spine", gold_dark, [
            (sign * .196, .136, 1.053), (sign * .222, .114, 1.077),
            (sign * .238, .102, 1.114),
        ], .003)

    # The crew's diamond pin.
    pin = [(.172, .157, 1.466), (.199, .151, 1.433),
           (.172, .157, 1.397), (.146, .164, 1.433)]
    tip = (.172, .174, 1.433)
    for i, color in enumerate(("F1C567", "9D5A1E", "734619", "FFF0B3")):
        m.patch("Chest", color, [pin[i], pin[(i + 1) % 4], tip])

    # Ivory sleeves with contrasting repair panels and athletic ribbing.
    for side, sign in (("Left", 1), ("Right", -1)):
        upper = side + "UpperArm"
        lower = side + "LowerArm"
        hand = side + "Hand"
        m.loft(upper, cream, [
            (1.177, .098, .102, sign * .466, 0), (1.21, .106, .109, sign * .457, .002),
            (1.293, .111, .118, sign * .442, .004), (1.381, .11, .118, sign * .413, .001),
            (1.463, .105, .110, sign * .38, 0), (1.510, .087, .096, sign * .341, -.005),
            (1.548, .054, .068, sign * .305, -.006),
        ], n=18)
        m.loft(lower, cream, [
            (.967, .061, .062, sign * .498, .014), (1.012, .080, .081, sign * .497, .01),
            (1.045, .091, .092, sign * .488, .007), (1.069, .084, .092, sign * .48, .010),
            (1.112, .096, .10, sign * .48, .008), (1.172, .102, .108, sign * .471, .003),
            (1.221, .098, .103, sign * .463, .001),
        ], n=18)
        m.loft(lower, rib, [
            (.943, .054, .057, sign * .501, .014), (.954, .061, .064, sign * .502, .014),
            (1.002, .068, .070, sign * .5, .012), (1.016, .073, .075, sign * .497, .012),
        ], n=18)
        for z, width in [(.965, .063), (.986, .068), (1.004, .071)]:
            m.loft(lower, cream, [
                (z - .0035, width, width + .004, sign * .50, .013),
                (z + .0035, width, width + .004, sign * .50, .013),
            ], n=18)
        m.ball(lower, "4F5259", (sign * .552, .057, 1.147), (.039, .045, .070), n=16, rings=8)
        for k in range(8):
            a = -1.20 + k * .38
            x = sign * (.551 + .026 * cos(a))
            z = 1.147 + .065 * sin(a)
            y = .078 + .011 * cos(a)
            line(lower, stitch, [(x - .004, y, z - .0045), (x + .004, y + .002, z + .005)], .0017)
        shoulder_stitch = [
            (sign * .317, .127, 1.494), (sign * .339, .117, 1.516),
            (sign * .360, .097, 1.524), (sign * .379, .076, 1.529),
            (sign * .394, .053, 1.529),
        ]
        line(upper, gold_dark, shoulder_stitch, .003)
        for x, y, z in shoulder_stitch:
            line(upper, stitch, [(x - .006, y + .003, z - .007), (x + .007, y + .003, z + .007)], .0023)
        for k in range(3):
            x = sign * (.496 + k * .017)
            z = 1.075 + k * .012
            line(lower, "8F523B", [(x - .005, .099, z - .006), (x + .005, .102, z + .006)], .0022)
            line(lower, "8F523B", [(x + .006, .099, z - .006), (x - .006, .102, z + .006)], .0022)

        m.loft(hand, skin, [
            (.844, .043, .031, sign * .502, .019), (.863, .049, .036, sign * .501, .017),
            (.901, .047, .039, sign * .500, .011), (.932, .045, .04, sign * .502, .014),
            (.964, .048, .048, sign * .502, .013),
        ], n=16)
        for i, (offset, length) in enumerate(zip((-.031, -.010, .012, .033), (.052, .063, .061, .045))):
            x = sign * (.502 + offset)
            z = .861 + i * .001
            m.tube(hand, skin, [
                (x, .017, z, .0125), (x, .024, z - length * .52, .012),
                (x - sign * .004, .035, z - length, .009),
            ], n=9)
            m.ball(hand, warm, (x - sign * .004, .041, z - length + .005),
                   (.007, .004, .008), n=8, rings=5)
        m.tube(hand, skin, [
            (sign * .470, .029, .910, .021), (sign * .454, .040, .888, .017),
            (sign * .451, .058, .865, .013), (sign * .455, .060, .852, .011),
        ], n=10)

    # Relaxed track pants, front drawcords and layered basketball high-tops.
    m.loft("Hips", pants, [
        (.853, .216, .13, 0, 0), (.91, .240, .150, 0, 0),
        (.972, .242, .151, 0, 0), (1.025, .230, .144, 0, 0),
        (1.055, .220, .133, 0, 0),
    ], n=22)
    m.loft("Hips", rib, [(1.024, .234, .153, 0, 0), (1.056, .226, .146, 0, 0)], n=22)
    for sign, length in [(-1, .102), (1, .156)]:
        m.ball("Hips", "8B7961", (sign * .025, .157, 1.036), (.009, .006, .009), n=10, rings=5)
        line("Hips", cream_light, [
            (sign * .025, .163, 1.036), (sign * .030, .172, 1.012),
            (sign * .022, .173, 1.036 - length * .59),
            (sign * .029, .159, 1.036 - length),
        ], .004)
        line("Hips", gold_dark, [
            (sign * .028, .159, 1.045 - length), (sign * .029, .159, 1.032 - length),
        ], .0041)

    for side, sign in (("Left", 1), ("Right", -1)):
        upper = side + "UpperLeg"
        lower = side + "LowerLeg"
        foot = side + "Foot"
        m.loft(upper, pants, [
            (.477, .094, .101, sign * .145, .005), (.525, .105, .107, sign * .145, 0),
            (.607, .112, .109, sign * .141, .004), (.674, .120, .119, sign * .141, .007),
            (.772, .132, .137, sign * .135, .001), (.859, .133, .138, sign * .127, -.003),
            (.920, .121, .130, sign * .116, -.001), (.962, .112, .115, sign * .106, 0),
        ], n=18)
        m.loft(lower, pants, [
            (.139, .060, .059, sign * .145, -.004), (.182, .079, .073, sign * .147, -.003),
            (.214, .070, .079, sign * .159, -.007), (.248, .088, .082, sign * .149, .001),
            (.276, .094, .089, sign * .147, .008), (.344, .091, .082, sign * .147, -.006),
            (.399, .095, .094, sign * .145, .001), (.476, .096, .104, sign * .145, .002),
            (.534, .100, .104, sign * .145, -.002),
        ], n=18)
        m.loft(lower, rib, [
            (.124, .058, .062, sign * .145, 0), (.144, .067, .065, sign * .145, 0),
            (.176, .068, .070, sign * .147, -.002),
        ], n=16)
        line(upper, "454157", [
            (sign * .227, .069, .936), (sign * .253, .066, .844), (sign * .246, .068, .752),
            (sign * .241, .056, .646), (sign * .239, .064, .555),
        ], .0035)
        line(lower, "454157", [
            (sign * .223, .070, .467), (sign * .231, .047, .375), (sign * .227, .063, .289),
            (sign * .202, .052, .245), (sign * .218, .037, .186),
        ], .0032)
        x = sign * .145
        m.loft(foot, "4D3A2C", [
            (.009, .071, .132, x, .050), (.017, .078, .137, x, .052),
            (.035, .078, .138, x, .052),
        ], n=20)
        m.loft(foot, "D1AF85", [
            (.022, .078, .138, x, .052), (.042, .080, .139, x, .052),
            (.053, .078, .138, x, .052),
        ], n=20)
        m.loft(foot, navy, [
            (.048, .075, .133, x, .050), (.079, .071, .123, x, .049),
            (.108, .065, .097, x, .027), (.146, .063, .077, x, .009),
            (.180, .061, .070, x, -.003), (.196, .054, .056, x, -.006),
        ], n=20)
        m.ball(foot, cream, (x, .130, .068), (.067, .061, .025), n=18, rings=7)
        m.ball(foot, "B09374", (x, .053, .145), (.037, .022, .064), n=12, rings=7)
        line(foot, cream, [
            (x - .046, -.033, .185), (x - .055, .005, .181),
            (x - .049, .045, .170), (x, .064, .166), (x + .049, .041, .170),
            (x + .055, .006, .181), (x + .046, -.032, .185),
        ], .005)
        for flank in (-1, 1):
            panel = [
                (x + .071 * flank, .094, .052), (x + .069 * flank, .073, .074),
                (x + .060 * flank, .025, .131), (x + .063 * flank, .031, .075),
                (x + .074 * flank, .053, .052),
            ]
            m.patch(foot, cream, panel if flank == 1 else panel[::-1])
            line(foot, gold_dark, [(x + flank * .074, .08, .041),
                                   (x + flank * .075, .117, .042)], .0022)
        for i in range(6):
            z = .085 + i * .016
            y = .148 - i * .018 + (i * i) * .00062
            dx = .045 - i * .0025
            line(foot, cream_light, [(x - dx, y - .004, z + .007),
                                     (x, y + .006, z + .004), (x + dx, y - .004, z)], .0036)
            if i % 2 == 0:
                line(foot, cream, [(x + dx, y - .004, z + .009),
                                   (x, y + .006, z + .006), (x - dx, y - .004, z)], .0028)
    # Face planes and the close-cropped beard. All face details follow Head.
    head = "Head"
    m.loft(head, skin, [
        (1.651, .046, .058, 0, .023), (1.670, .070, .072, 0, .024),
        (1.692, .084, .081, 0, .027), (1.729, .100, .089, 0, .026),
        (1.765, .105, .087, 0, .024), (1.801, .104, .088, 0, .021),
        (1.836, .101, .088, 0, .014), (1.877, .089, .079, 0, .005),
        (1.915, .054, .058, 0, .001), (1.930, .014, .023, 0, 0),
    ], n=28)
    for sign in (-1, 1):
        m.ball(head, skin, (sign * .105, .019, 1.764), (.022, .023, .034), n=13, rings=8)
        m.ball(head, dark_skin, (sign * .113, .037, 1.765), (.010, .007, .021), n=12, rings=6)
        m.ball(head, warm, (sign * .110, .043, 1.753), (.008, .005, .010), n=9, rings=5)
    m.ball(head, "D9A84E", (.118, .039, 1.744), (.0056, .0047, .0058), n=10, rings=6)

    beard_profiles = [
        (1.653, .047, .065, .023, 1.60),
        (1.665, .072, .079, .026, 1.65),
        (1.689, .087, .087, .027, 1.70),
        (1.714, .097, .090, .027, 1.70),
        (1.731, .101, .089, .026, 1.67),
    ]

    def beard_point(row, index):
        angle = row[4] * (index / 10 - 1)
        x, y, z = point(row, angle)
        if row == beard_profiles[-1]:
            z += .036 * abs(sin(angle)) ** 3
        return (x, y, z)

    for bottom, top in zip(beard_profiles, beard_profiles[1:]):
        for i in range(20):
            color = "241B1A" if i % 4 == 1 else "2C201E"
            m.patch(head, color, [
                beard_point(bottom, i + 1), beard_point(bottom, i),
                beard_point(top, i), beard_point(top, i + 1),
            ])
    for i in range(1, 20):
        x, y, z = beard_point(beard_profiles[3], i)
        rise = .009 + (i % 4) * .003
        line(head, "49312A", [(x * .97, y + .0015, z - .013),
                             (x, y + .0025, z), (x * 1.01, y + .001, z + rise)], .00165)
    line(head, shade, [(-.049, .109, 1.735), (-.032, .121, 1.741),
                       (-.013, .127, 1.739), (.007, .129, 1.739),
                       (.030, .125, 1.744), (.052, .105, 1.746)], .0046)
    m.patch(head, "EFE0C9", [(-.030, .124, 1.740), (.000, .132, 1.738),
                              (.037, .122, 1.743), (.028, .126, 1.738),
                              (.003, .133, 1.734), (-.021, .126, 1.736)])
    line(head, warm, [(-.029, .125, 1.732), (-.010, .131, 1.729),
                      (.012, .131, 1.730), (.038, .117, 1.737)], .0031)
    line(head, "2D211F", [(-.051, .105, 1.739), (-.037, .115, 1.749),
                          (-.017, .125, 1.752), (-.006, .127, 1.753)], .0052)
    line(head, "2D211F", [(.006, .127, 1.754), (.020, .125, 1.753),
                          (.038, .116, 1.753), (.054, .103, 1.746)], .0054)

    # A compact domino mask, eye whites, irises, brows and the nose.
    mask = "23252B"
    m.ball(head, mask, (0, .112, 1.788), (.035, .011, .011), n=14, rings=6)
    for sign in (-1, 1):
        perimeter = [
            (.014, .114, 1.789), (.025, .119, 1.804), (.047, .113, 1.809),
            (.075, .091, 1.810), (.100, .057, 1.803), (.086, .080, 1.787),
            (.062, .103, 1.778), (.037, .117, 1.778), (.024, .119, 1.781),
        ]
        center = (sign * .046, .122, 1.793)
        for i, (x, y, z) in enumerate(perimeter):
            nx, ny, nz = perimeter[(i + 1) % len(perimeter)]
            points = [(sign * x, y, z), (sign * nx, ny, nz), center]
            m.patch(head, mask, points if sign == 1 else points[::-1])
        m.ball(head, "EEE0C6", (sign * .043, .123, 1.794), (.021, .0036, .0092), n=14, rings=6)
        m.ball(head, "7B4B2F", (sign * .040 + .003, .127, 1.794), (.0072, .0031, .0079), n=12, rings=6)
        m.ball(head, "181514", (sign * .040 + .003, .130, 1.794), (.0040, .0016, .0052), n=10, rings=5)
        m.ball(head, "FFF2D5", (sign * .040 + .005, .132, 1.797), (.0019, .0010, .0020), n=8, rings=5)
        m.tube(head, hair, [
            (sign * .019, .105, 1.820, .0041), (sign * .035, .109, 1.830, .0060),
            (sign * .055, .099, 1.834, .0061), (sign * .074, .084, 1.824, .0035),
        ], n=9)
    m.tube(head, warm, [
        (0, .105, 1.815, .014), (0, .117, 1.785, .014),
        (0, .131, 1.769, .016), (0, .131, 1.760, .012),
    ], n=12)
    for sign in (-1, 1):
        m.ball(head, skin, (sign * .013, .124, 1.763), (.010, .011, .008), n=12, rings=6)
        m.ball(head, dark_skin, (sign * .011, .133, 1.757), (.005, .004, .0025), n=9, rings=5)

    # Individually shaped locs run under the hat and flare over the collar.
    m.loft(head, hair, [(1.849,.102,.103,0,-.001),(1.88,.101,.102,0,-.004),
                        (1.91,.086,.084,0,-.007),(1.932,.049,.051,0,-.01)], n=24)
    for i in range(-4,5):
        x = i*.018
        edge = abs(i)/4
        m.tube(head, [hair, '36292d','281d24'][i%3], [
            (x,.092-.034*edge,1.851-.01*(i%3),.012),
            (x,.089-.031*edge,1.881,.015),
            (x,.065-.027*edge,1.913-.016*edge,.016),
            (x,-.009,1.938-.031*edge**2,.015),
            (x,-.079+.03*edge,1.916-.025*edge,.016),
            (x,-.105+.024*edge,1.837,.012),
        ])
    for i in range(18):
        theta = 0.78 + i * (2 * pi - 1.56) / 17
        x = .104 * sin(theta)
        y = .098 * cos(theta) - .011
        z = 1.620 + (i % 4) * .018 + .016 * abs(sin(theta))
        sway = .012 if i % 2 else -.012
        radius = .013 + (i % 3) * .002
        coords = [
            (x * .66, y * .57, 1.898 - (i % 3) * .005, radius * .71),
            (x * .96 + sway * .23, y * .88, 1.862, radius * .94),
            (x * 1.05 + sway * .35, y * 1.03, 1.811, radius),
            (x * 1.09 - sway * .44, y * 1.13 - .006, z + .096, radius * .95),
            (x * 1.23 + sway, y * 1.18 - .013, z + .049, radius * .8),
            (x * 1.27 + sway * .26, y * 1.15 - .012, z, radius * .36),
        ]
        m.tube(head, hair if i % 3 else "2C2021", coords, n=9)
        line(head, hair_light, [
            (px + .001, py + radius * .78, pz + .004) for px, py, pz, _ in coords[1:5]
        ], .0017)
        if i in (1, 16):
            px, py, pz, _ = coords[4]
            m.ball(head, "BD8838", (px, py, pz - .011), (.009, .010, .008), n=10, rings=6)

    # The rolled mustard knit is a discrete, removable mesh.
    # The back patch is visible to the player in chase view.
    for r, y, color in [(.111,-.173,"332B38"),(.094,-.176,"FFE9B4"),(.064,-.179,gold)]:
        m.patch("Chest",color,[(0,y,1.335+r),(-r*.81,y,1.335),
                              (0,y,1.335-r),(r*.81,y,1.335)])
    m.part("Beanie")
    m.loft(head, gold, [
        (1.832, .103, .097, 0, 0), (1.852, .111, .106, 0, -.001),
        (1.881, .110, .106, 0, -.006), (1.909, .101, .102, 0, -.009),
        (1.932, .084, .088, 0, -.012), (1.951, .057, .065, 0, -.014),
        (1.962, .024, .030, 0, -.017), (1.964, .007, .008, 0, -.018),
    ], n=40)
    cuff = [
        (1.844, .104, .101, 0, -.002), (1.849, .114, .111, 0, -.003),
        (1.868, .116, .114, 0, -.005), (1.880, .111, .109, 0, -.007),
    ]
    m.loft(head, gold_light, cuff, n=40)
    for i in range(48):
        angle = 2 * pi * i / 48
        ribs = [
            (1.846, .110, .107, -.003), (1.854, .1155, .1125, -.004),
            (1.869, .117, .1145, -.005), (1.880, .1115, .109, -.007),
        ]
        line(head, "C68B28" if i % 2 else "E3A746", [
            (rx * sin(angle), ry * cos(angle) + cy, z) for z, rx, ry, cy in ribs
        ], .0020, n=5)
    for i in range(32):
        angle = 2 * pi * i / 32
        ribs = [
            (1.881, .111, .107, -.006), (1.908, .103, .103, -.009),
            (1.932, .086, .089, -.012), (1.951, .059, .066, -.014),
            (1.962, .026, .031, -.017),
        ]
        line(head, "CD9029" if i % 2 else "BA7D1D", [
            (rx * sin(angle), ry * cos(angle) + cy, z) for z, rx, ry, cy in ribs
        ], .00155, n=5)
    m.patch(head, "A96B21", [(.042, .104, 1.869), (.070, .091, 1.869),
                            (.069, .089, 1.854), (.041, .102, 1.853)])
    line(head, "F0C57E", [(.048, .102, 1.856), (.052, .102, 1.866),
                          (.061, .097, 1.867), (.065, .094, 1.858)], .0013, n=5)
    m.part("Body")
