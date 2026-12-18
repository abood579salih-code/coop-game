import bpy, math
from mathutils import Vector
from math import sin, cos, pi

def build_body(white, black, gold):
    def ell(name, pos, scale, mat, rot=None):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=9, location=pos)
        o=bpy.context.object
        o.name=name
        o.scale=scale
        if rot is not None: o.rotation_euler=rot
        o.data.materials.append(mat)
        for p in o.data.polygons: p.use_smooth=True
        return o
    def limb(name,a,b,r,s,mat):
        a,b=Vector(a),Vector(b)
        o=ell(name,(a+b)*.5,(r,s,(b-a).length*.5+r*.48),mat)
        o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
        return o
    def rings(name, rows, mat, n=48, fold=0):
        vs=[]; fs=[]
        for j,(z,rx,ry) in enumerate(rows):
            for i in range(n):
                t=2*pi*i/n
                f=1+fold*(.65*cos(12*t+j*.26)+.35*cos(19*t-j*.18))
                vs.append((rx*cos(t)*f,ry*sin(t)*f,z))
        for j in range(len(rows)-1):
            for i in range(n):
                a=j*n+i; b=j*n+(i+1)%n
                fs.append((a,b,b+n,a+n))
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.update()
        ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob)
        ob.data.materials.append(mat)
        for p in me.polygons: p.use_smooth=True
        return ob
    ell('Pelvis',(0,0,4.65),(.78,.48,.64),white)
    rings('Torso',[(4.8,.63,.40),(5.12,.66,.42),(5.55,.70,.43),(5.95,.85,.47),(6.35,1.03,.51),(6.72,1.08,.49),(6.94,.83,.40),(7.15,.42,.32)],white)
    ell('Neck',(0,0,7.47),(.34,.32,.52),white)
    for k in (-1,1):
        ell('Pectoral',(.49*k,-.365,6.55),(.56,.235,.35),white,(0,k*.12,k*.10))
        limb('Trapezius',(.27*k,.05,7.15),(.98*k,.02,6.82),.31,.33,white)
        for z,rx in [(6.12,.29),(5.80,.26),(5.49,.23)]:
            ell('Abdominal plane',(.24*k,-.395,z),(rx,.135,.23),white)
        limb('Oblique',(.70*k,-.25,6.15),(.51*k,-.28,5.35),.20,.19,white)
        shoulder=(1.00*k,0,6.83)
        elbow=(1.86*k,.01,7.87)
        wrist=(2.19*k,-.02,9.02)
        ell('Deltoid',shoulder,(.44,.44,.48),white)
        limb('Upper arm',shoulder,elbow,.35,.34,white)
        limb('Biceps',(1.18*k,-.20,7.03),(1.69*k,-.19,7.62),.27,.24,white)
        ell('Elbow',elbow,(.27,.27,.28),white)
        limb('Forearm',elbow,wrist,.29,.28,white)
        ell('Wrist',wrist,(.22,.23,.26),white)
        ell('Fist',(2.21*k,-.03,9.43),(.39,.34,.49),white)
        for j in range(4):
            ell('Curled finger',((1.96+j*.17)*k,-.285,9.54-j*.025),(.115,.16,.27),white)
        ell('Thumb',(1.94*k,-.30,9.35),(.16,.17,.25),white,(0,k*.45,0))
        # legs and greaves
        hip=(.48*k,0,4.57); knee=(.70*k,-.03,3.35); ankle=(.83*k,.03,1.94)
        limb('Thigh',hip,knee,.39,.40,white)
        ell('Knee',knee,(.30,.32,.32),white)
        limb('Calf',knee,ankle,.29,.30,white)
        limb('Dark greave',(.73*k,.01,3.08),(.84*k,.03,2.03),.30,.31,black)
        ell('Knee guard',(.72*k,-.26,3.22),(.27,.13,.30),gold)
        limb('Greave ridge',(.74*k,-.27,3.02),(.83*k,-.24,2.12),.055,.065,gold)
        ell('Boot',(.84*k,-.24,1.75),(.33,.62,.25),black)
        ell('Sole',(.84*k,-.24,1.55),(.35,.64,.07),gold)
    rings('Pleated chiton',[(3.85,.99,.59),(4.02,.99,.59),(4.35,.90,.55),(4.7,.79,.50),(5.02,.68,.44)],white,72,.085)
    rings('Hem piping',[(3.84,1.00,.60),(3.91,1.00,.60)],gold,72,.085)
    rings('Royal girdle',[(4.91,.72,.46),(5.03,.73,.47),(5.19,.69,.45)],gold)
    ell('Belt clasp',(0,-.47,5.05),(.23,.10,.20),black)
    ell('Clasp gem',(0,-.56,5.05),(.10,.065,.13),gold)
