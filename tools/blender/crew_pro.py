"""The Professional's fitted teal uniform, ivory knit and silver bob."""

from math import cos, pi, sin, sqrt


def build(m):
    teal = '20505a'
    dark = '193944'
    lapel = '2d6169'
    stitch = '41737a'
    black = '18242e'
    gold = 'dca34e'
    glint = 'ffe0a0'
    knit = 'e4cbb0'
    rib = 'f0d9bd'
    skin = 'b77150'
    warm = 'ca8560'
    shade = '945338'

    m.loft('Hips', dark, [
        (.883, .131, .075, 0, .001), (.937, .169, .090, 0, -.002),
        (1.003, .171, .094, 0, -.006), (1.070, .136, .079, 0, 0),
        (1.111, .121, .073, 0, .004),
    ], n=24)
    m.loft('Spine', teal, [
        (1.036, .139, .078, 0, .004), (1.080, .130, .079, 0, .003),
        (1.134, .123, .078, 0, .003), (1.223, .137, .093, 0, .006),
        (1.307, .157, .099, 0, .015), (1.340, .165, .109, 0, .012),
    ], n=24)
    m.loft('Chest', teal, [
        (1.276, .147, .096, 0, .010), (1.330, .162, .114, 0, .013),
        (1.380, .179, .118, 0, .008), (1.440, .199, .101, 0, -.002),
        (1.480, .219, .078, 0, -.006), (1.508, .199, .069, 0, -.011),
        (1.530, .107, .057, 0, -.006), (1.546, .058, .054, 0, -.003),
    ], n=28)
    # The two curved jacket fronts frame the narrow turtleneck placket.
    for side in [-1, 1]:
        point = lambda x, y, z: (side*x, y, z)
        chest_insert = [
            (0, .134, 1.302), (.048, .132, 1.365), (.065, .101, 1.446),
            (.058, .071, 1.514), (.054, .059, 1.543),
        ]
        for (x0, y0, z0), (x1, y1, z1) in zip(chest_insert, chest_insert[1:]):
            m.patch('Chest', knit, [
                point(0, y0+.006, z0), point(x0, y0, z0),
                point(x1, y1, z1), point(0, y1+.006, z1),
            ])
        for fraction in [.18, .36, .56, .76, .93]:
            m.tube('Chest', rib, [
                point(x*fraction, y+.005+(1-fraction)*.004, z)
                + (.0013,) for x, y, z in chest_insert
            ], n=5)
        fold = [
            point(.059, .078, 1.525), point(.108, .077, 1.508),
            point(.142, .078, 1.457), point(.108, .101, 1.450),
            point(.133, .105, 1.422), point(.040, .131, 1.333),
            point(.011, .128, 1.295), point(.048, .133, 1.370),
            point(.080, .118, 1.446),
        ]
        m.patch('Chest', lapel, fold[:5]+[fold[8]])
        m.patch('Chest', lapel, [fold[i] for i in (4, 5, 6, 7, 8, 3)])
        m.tube('Chest', dark, [p+(.0023,) for p in [fold[i] for i in (0, 8, 7, 6)]], n=6)
        m.tube('Chest', stitch, [p+(.0012,) for p in [fold[i] for i in (1, 2, 3, 4, 5)]], n=5)
        m.tube('Spine', dark, [
            point(.011, .090, 1.160)+(.0028,),
            point(.010, .099, 1.225)+(.0028,),
            point(.012, .118, 1.302)+(.0028,),
        ], n=6)
        m.tube('Spine', stitch, [
            point(.104, .065, 1.098)+(.0015,),
            point(.094, .062, 1.162)+(.0015,),
            point(.104, .074, 1.232)+(.0015,),
            point(.120, .078, 1.285)+(.0015,),
        ], n=5)
        # Angled flap pockets and split peplum, each anchored on the pelvis.
        peplum = [
            point(.032, .083, 1.081), point(.128, .053, 1.100),
            point(.158, .020, 1.053), point(.164, .041, 1.009),
            point(.116, .076, 1.010), point(.060, .091, 1.020),
        ]
        m.patch('Hips', teal, peplum)
        pocket = [
            point(.073, .090, 1.060), point(.144, .053, 1.084),
            point(.153, .053, 1.064), point(.081, .086, 1.039),
        ]
        m.patch('Hips', dark, pocket)
        m.tube('Hips', lapel, [p+(.0021,) for p in pocket[:2]], n=6)

    m.loft('Hips', black, [
        (1.072, .135, .083, 0, .003), (1.078, .139, .085, 0, .003),
        (1.098, .133, .084, 0, .003), (1.101, .129, .082, 0, .003),
    ], n=28)
    m.tube('Hips', gold, [
        (-.027, .090, 1.074, .003), (.027, .090, 1.074, .003),
        (.027, .090, 1.100, .003), (-.027, .090, 1.100, .003),
        (-.027, .090, 1.074, .003),
    ], n=8)
    m.tube('Hips', glint, [(-.004, .094, 1.087, .002), (.027, .094, 1.087, .002)], n=6)
    for z, y in [(1.185, .088), (1.240, .104)]:
        m.ball('Spine', gold, (.030, y, z), (.007, .003, .007), n=10, rings=5)
    m.loft('Neck', knit, [
        (1.519, .061, .057, 0, .001), (1.540, .058, .054, 0, .001),
        (1.580, .053, .052, 0, .002), (1.594, .054, .052, 0, .001),
        (1.599, .050, .049, 0, .001),
    ], n=28)
    for i in range(30):
        angle = i*2*pi/30
        m.tube('Neck', rib, [
            (.059*cos(angle), .001+.056*sin(angle), 1.522, .0013),
            (.054*cos(angle), .002+.053*sin(angle), 1.561, .0013),
            (.054*cos(angle), .001+.052*sin(angle), 1.592, .0013),
        ], n=5)
    m.loft('Neck', skin, [(1.581, .046, .045, 0, .001), (1.649, .047, .042, 0, .003)], n=18)

    for side, name in [(1, 'Left'), (-1, 'Right')]:
        arm = name+'UpperArm'
        elbow = name+'LowerArm'
        hand = name+'Hand'
        upper = name+'UpperLeg'
        lower = name+'LowerLeg'
        foot = name+'Foot'
        xa = lambda x: x*side
        m.loft(arm, teal, [
            (1.176, .043, .046, xa(.286), -.004), (1.220, .049, .050, xa(.282), -.006),
            (1.321, .053, .054, xa(.262), -.002), (1.425, .061, .062, xa(.231), -.003),
            (1.485, .066, .067, xa(.209), -.004), (1.514, .060, .054, xa(.206), -.006),
            (1.527, .032, .036, xa(.202), -.007),
        ], n=20)
        m.loft(elbow, teal, [
            (.965, .035, .033, xa(.312), .001), (1.000, .036, .036, xa(.309), -.001),
            (1.087, .041, .041, xa(.300), -.003), (1.170, .045, .046, xa(.289), -.005),
            (1.213, .046, .046, xa(.286), -.005),
        ], n=20)
        m.tube(arm, lapel, [
            (xa(.216), .052, 1.509, .002), (xa(.238), .057, 1.462, .002),
            (xa(.259), .052, 1.395, .002), (xa(.274), .047, 1.320, .002),
        ], n=6)
        m.tube(elbow, dark, [
            (xa(.307), .030, 1.063, .0018), (xa(.322), .032, 1.016, .0018),
            (xa(.333), .026, .968, .0018),
        ], n=5)
        for z in [.978, .992, 1.006]:
            m.ball(elbow, gold, (xa(.327), .029, z), (.0034, .0035, .0034), n=8, rings=5)
        m.loft(elbow, knit, [
            (.930, .030, .029, xa(.313), .002), (.951, .032, .031, xa(.313), .001),
            (.976, .035, .034, xa(.312), .001),
        ], n=18)
        for i in range(14):
            angle = i*2*pi/14
            m.tube(elbow, rib, [
                (xa(.313)+.030*cos(angle), .002+.028*sin(angle), .932, .0013),
                (xa(.313)+.033*cos(angle), .001+.031*sin(angle), .967, .0013),
            ], n=5)
        m.loft(hand, knit, [
            (.853, .023, .023, xa(.315), .006), (.870, .026, .025, xa(.317), .005),
            (.903, .027, .023, xa(.316), .002), (.939, .025, .023, xa(.313), .002),
        ], n=18)
        for i, length in enumerate([.035, .042, .038, .029]):
            x = .297+i*.013
            m.tube(hand, rib, [
                (xa(x), .009, .870, .0087), (xa(x), .011, .855, .0076),
                (xa(x-.002), .016, .870-length, .0055),
                (xa(x-.003), .017, .867-length, .0030),
            ], n=9)
        m.tube(hand, rib, [
            (xa(.298), .010, .915, .011), (xa(.286), .023, .895, .010),
            (xa(.281), .032, .873, .0072), (xa(.286), .035, .868, .004),
        ], n=10)
        m.loft(upper, teal, [
            (.492, .064, .069, xa(.112), .002), (.560, .064, .071, xa(.113), .001),
            (.679, .072, .076, xa(.108), .002), (.786, .080, .083, xa(.100), .002),
            (.879, .082, .090, xa(.091), .001), (.962, .079, .088, xa(.087), -.002),
            (1.026, .069, .073, xa(.085), -.002),
        ], n=22)
        m.loft(lower, teal, [
            (.105, .090, .077, xa(.118), -.009), (.130, .087, .078, xa(.118), -.008),
            (.225, .079, .071, xa(.116), -.009), (.370, .070, .065, xa(.114), -.005),
            (.487, .064, .070, xa(.112), .002), (.549, .064, .071, xa(.113), .001),
        ], n=22)
        m.tube(upper, stitch, [
            (xa(.091), .081, .922, .002), (xa(.103), .084, .792, .002),
            (xa(.113), .075, .658, .002), (xa(.114), .072, .535, .002),
        ], n=6)
        m.tube(lower, lapel, [
            (xa(.114), .072, .537, .002), (xa(.115), .065, .355, .002),
            (xa(.120), .071, .170, .002), (xa(.121), .071, .109, .002),
        ], n=6)
        m.tube(lower, dark, [
            (xa(.177), .013, .544, .0019), (xa(.185), .009, .356, .0019),
            (xa(.210), .008, .112, .0019),
        ], n=6)
        m.loft(foot, black, [
            (.021, .012, .014, xa(.113), -.051), (.055, .014, .017, xa(.113), -.050),
            (.087, .024, .024, xa(.113), -.047),
        ], n=12)
        m.loft(foot, black, [
            (.021, .042, .070, xa(.120), .063), (.031, .045, .079, xa(.119), .055),
            (.049, .043, .080, xa(.117), .039), (.061, .031, .043, xa(.114), .007),
        ], n=20)
        m.loft(foot, 'd7b086', [
            (.031, .043, .077, xa(.120), .058), (.043, .044, .077, xa(.118), .053),
            (.066, .042, .070, xa(.115), .031), (.088, .038, .043, xa(.113), -.009),
            (.118, .032, .035, xa(.113), -.020), (.141, .028, .029, xa(.113), -.015),
        ], n=24)
        m.tube(foot, glint, [
            (xa(.093), .086, .053, .0017), (xa(.114), .087, .056, .0017),
            (xa(.137), .082, .053, .0017),
        ], n=6)

    # The data doubles as the face surface used for makeup and the domino mask.
    face = [
        (1.596, .022, .033, .015), (1.609, .038, .044, .016),
        (1.629, .050, .052, .013), (1.652, .061, .060, .009),
        (1.676, .071, .067, .005), (1.700, .075, .066, .003),
        (1.725, .074, .066, .000), (1.747, .071, .063, -.004),
        (1.773, .061, .058, -.006), (1.797, .038, .041, -.007),
        (1.808, .009, .016, -.009),
    ]
    m.loft('Head', skin, [(z, rx, ry, 0, y) for z, rx, ry, y in face], n=36)

    def surface(x, z):
        for lower, upper in zip(face, face[1:]):
            if z <= upper[0]:
                t = (z-lower[0])/(upper[0]-lower[0])
                rx, ry, y = [a+(b-a)*t for a, b in zip(lower[1:], upper[1:])]
                return y+ry*sqrt(max(.01, 1-(x/rx)**2))
        return -.009

    def flush(x, z, lift=.003):
        return (x, surface(x, z)+lift, z)

    def decal(color, outline, lift=.003):
        m.patch('Head', color, [flush(x, z, lift) for x, z in outline])

    for side in [-1, 1]:
        m.ball('Head', skin, (side*.071, -.001, 1.662), (.013, .016, .028), n=14, rings=7)
        m.ball('Head', shade, (side*.078, .011, 1.663), (.005, .005, .017), n=12, rings=6)
        m.ball('Head', gold, (side*.076, .010, 1.639), (.005, .004, .005), n=10, rings=6)
        x = side*.076
        m.patch('Head', gold, [(x, .015, 1.642), (x-.010, .015, 1.624), (x, .015, 1.606), (x+.010, .015, 1.624)])
        m.patch('Head', glint, [(x, .017, 1.641), (x-.006, .017, 1.625), (x, .017, 1.610)])
        m.patch('Head', shade, [(x, .018, 1.635), (x+.004, .018, 1.624), (x, .018, 1.616)])
        # Build the mask from small panels so it follows the brow and cheek.
        contour = [
            (.005, 1.701), (.019, 1.722), (.043, 1.731),
            (.067, 1.721), (.073, 1.708), (.057, 1.693),
            (.039, 1.680), (.018, 1.685),
        ]
        center = flush(side*.036, 1.704, .005)
        points = [flush(side*x, z, .004) for x, z in contour]
        for index, (a, b) in enumerate(zip(points, points[1:]+points[:1])):
            m.patch('Head', '23313a' if index < 3 else black, [center, a, b])
        eye = [(.014, 1.699), (.024, 1.706), (.037, 1.709), (.052, 1.708),
               (.046, 1.701), (.033, 1.697), (.024, 1.697)]
        eye_center = flush(side*.033, 1.703, .010)
        eye_points = [flush(side*x, z, .009) for x, z in eye]
        for a, b in zip(eye_points, eye_points[1:]+eye_points[:1]):
            m.patch('Head', 'ead3b9', [eye_center, a, b])
        m.ball('Head', '604634', flush(side*.033, 1.704, .013), (.006, .003, .006), n=12, rings=7)
        m.ball('Head', '18181c', flush(side*.033, 1.705, .016), (.0036, .0017, .0045), n=10, rings=6)
        m.ball('Head', 'fff2d9', flush(side*.035, 1.707, .018), (.0016, .0013, .0016), n=8, rings=5)
        m.tube('Head', '554245', [
            flush(side*.019, 1.724, .007)+(.0023,),
            flush(side*.037, 1.733, .007)+(.0030,),
            flush(side*.061, 1.728, .006)+(.0008,),
        ], n=7)

    m.ball('Head', black, (0, .070, 1.702), (.015, .007, .008), n=12, rings=6)
    tip = (0, .091, 1.670)
    m.patch('Head', warm, [(0, .076, 1.704), (-.009, .070, 1.685), (-.013, .074, 1.669), tip])
    m.patch('Head', 'a66045', [(0, .076, 1.704), tip, (.013, .074, 1.669), (.009, .070, 1.685)])
    m.ball('Head', warm, (0, .079, 1.670), (.013, .012, .0074), n=14, rings=7)
    for side in [-1, 1]:
        m.ball('Head', '67372b', (side*.008, .081, 1.665), (.0036, .0035, .0018), n=8, rings=5)
    decal('592d2d', [(-.024, 1.642), (-.014, 1.649), (-.005, 1.652),
                    (0, 1.650), (.005, 1.652), (.014, 1.649), (.023, 1.642),
                    (.010, 1.642), (0, 1.643), (-.010, 1.642)], .006)
    decal('a35749', [(-.021, 1.643), (-.010, 1.639), (0, 1.638),
                    (.010, 1.639), (.021, 1.643), (.013, 1.636),
                    (0, 1.634), (-.012, 1.637)], .006)
    m.tube('Head', 'd0886a', [flush(-.007, 1.638, .007)+(.0011,),
                             flush(.006, 1.638, .008)+(.0008,)], n=5)

    m.ball('Head', 'c9bdba', (.005,-.009,1.808), (.046,.048,.017))
    # Back and side hair share one bob surface with deliberately uneven ends.
    hair_colors = ['6b615e', '918584', 'aaa19f', 'c9bdba', 'e5dad4', 'b9aeaa']
    hair_angles = [i*2*pi/54+.64 for i in range(46)]
    for j, (a, b) in enumerate(zip(hair_angles, hair_angles[1:])):
        def strand(angle):
            x = sin(angle)
            y = cos(angle)
            cut = 1.586+.036*max(0, y)+.004*cos(angle*13)+.004*sin(angle*21)
            return [
                (.010+x*.013, -.008+y*.016, 1.825),
                (.009+x*.048, -.012+y*.048, 1.809),
                (.004+x*.076, -.013+y*.066, 1.781),
                (x*.088, -.012+y*.074, 1.739),
                (x*.093, -.012+y*.073, 1.683),
                (x*.096, -.014+y*.072, 1.624),
                (x*.087, -.013+y*.061, cut),
            ]
        left = strand(a)
        right = strand(b)
        base_color = 1+(j*13+3)%3
        for r in range(len(left)-1):
            color = hair_colors[base_color if r < 4 else max(0, base_color-1)]
            m.patch('Head', color, [left[r], right[r], right[r+1], left[r+1]])
        m.patch('Head', hair_colors[0], [left[-1], right[-1], (right[-1][0]*.79, right[-1][1]*.8, right[-1][2]+.011), (left[-1][0]*.79, left[-1][1]*.8, left[-1][2]+.011)])

    # Swept lock strips arc across the forehead, with different lengths on each side.
    for side in [-1, 1]:
        rows = [
            [(.010, .014, 1.825), (.025, .058, 1.796), (.046, .077, 1.771), (.075, .066, 1.735), (.087, .039, 1.668), (.096, .028, 1.609)],
            [(.019, -.008, 1.824), (.045, .035, 1.810), (.067, .057, 1.781), (.087, .053, 1.738), (.099, .031, 1.670), (.104, .019, 1.602)],
            [(.025, -.027, 1.817), (.057, .007, 1.806), (.078, .028, 1.775), (.095, .025, 1.729), (.103, .013, 1.662), (.105, .003, 1.606)],
        ]
        for j in range(10):
            def ribbon(column):
                t = column/10*2
                index = min(1, int(t))
                t -= index
                return [
                    (side*(a[0]+(b[0]-a[0])*t)+(0 if side == 1 else .012*(1-i/5)),
                     a[1]+(b[1]-a[1])*t+.006*sin(pi*t),
                     a[2]+(b[2]-a[2])*t+(side*.007 if i == 5 else 0)
                     +(.006*cos(column*3) if i == 5 else 0))
                    for i, (a, b) in enumerate(zip(rows[index], rows[index+1]))
                ]
            left, right = ribbon(j), ribbon(j+1)
            color = hair_colors[[3, 4, 3, 5, 4, 3, 4, 5, 2, 3][j]]
            for i in range(5):
                m.patch('Head', color, [left[i], right[i], right[i+1], left[i+1]])

    # Four bevels form the gold pin that closes the one-shouldered cape.
    cx, cy, cz = .145, .088, 1.465
    outline = [(cx-.022, cy, cz), (cx, cy, cz+.026), (cx+.022, cy, cz), (cx, cy, cz-.027)]
    for i, color in enumerate([glint, gold, 'a56931', 'c6863b']):
        m.patch('Chest', color, [(cx+.005, cy+.013, cz+.004), outline[i], outline[(i+1)%4]])
    m.tube('Chest', black, [(cx+.005, cy+.014, cz+.021, .0016), (cx+.001, cy+.015, cz+.003, .0016), (cx+.005, cy+.013, cz-.022, .0014)], n=6)

    m.part('Cape')
    # One panel wraps the shoulder, then flares away into a shallow S-curve.
    cape_rows = [
        (1.476, .083, .243, .066, -.039, .010, .022),
        (1.429, .024, .262, -.127, -.107, .014, .027),
        (1.297, -.102, .291, -.155, -.119, .026, .042),
        (1.125, -.121, .330, -.168, -.112, .041, .064),
        (.940, -.111, .372, -.203, -.130, .054, .089),
        (.738, -.080, .411, -.237, -.142, .058, .131),
        (.514, -.028, .428, -.265, -.170, .052, .214),
        (.354, .015, .397, -.275, -.174, .045, .305),
    ]
    back_colors = ['253039', '2c3944', '34424c', '222e38', '303d48']
    lining = ['158182', '219d9c', '39b0ad', '107274', '289a9a']

    def drape(row, i):
        z, x0, x1, y0, y1, fold, rise = row
        t = i/14
        return (x0+(x1-x0)*t, y0+(y1-y0)*t+fold*sin(t*5*pi),
                z+rise*t*t+.008*sin(t*4*pi))

    for row, next_row in zip(cape_rows, cape_rows[1:]):
        for i in range(14):
            points = [drape(r, column) for r, column in [(row, i), (row, i+1), (next_row, i+1), (next_row, i)]]
            index = (i+2)%5
            for tri in [(0,1,2),(0,2,3)]:
                corners = [points[k] for k in tri]
                m.patch('Mantle', back_colors[index], corners)
                m.patch('Mantle', lining[index], [(x, y+.004, z) for x, y, z in reversed(corners)])
    for col in [0, 14]:
        m.tube('Mantle', '162c36', [drape(row, col)+(.0035,) for row in cape_rows], n=7)
    m.tube('Mantle', '0e565d', [drape(cape_rows[-1], i)+(.0035,) for i in range(15)], n=7)
    m.part('Body')
