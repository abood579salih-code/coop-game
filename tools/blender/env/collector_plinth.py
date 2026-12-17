"""Collector monument base. Call build_plinth(stone, brass) inside Blender 4.5.
Coordinates in the scene are Z-up. Collision uses Godot Y-up, relative to (40,0,24).
"""
import math
import bpy

# FIT_SHEET A1. Gameplay boxes remain identical at all three detail levels.
def collision():
    return [dict(type="box", center=center, size=size, rotY=0) for center, size in [
        ([0, .75, 0], [6, 1.5, 6]),
        ([0, 4.5, 0], [3, 6, 3]),
        ([0, 8.5, 0], [2.4, 2, 2.4]),
        ([0, 10, 0], [3, 1, 3]),
        ([-2.2, 8, 0], [.8, 4, .8]),
        ([2.2, 8, 0], [.8, 4, .8]),
    ]]


def build_plinth(stone, brass):
    """Single continuous moulding with clipped corners and four inset dedication plates."""
    result = []
    profile = [ # height, half-width, corner cut, brass above
        (0,2.97,.36,False), (.03,3,.36,False), (.16,3,.36,False),
        (.20,2.96,.36,True), (.23,2.90,.34,False), (.23,2.82,.32,False),
        (.34,2.82,.32,False), (.41,2.75,.32,True), (.44,2.75,.32,False),
        (.51,2.61,.28,False), (.56,2.58,.28,False), (1.12,2.58,.28,False),
        (1.17,2.61,.28,True), (1.21,2.69,.30,False), (1.25,2.69,.30,False),
        (1.32,2.79,.32,False), (1.35,2.82,.32,True), (1.39,2.82,.32,False),
        (1.39,2.88,.34,False), (1.48,2.88,.34,False), (1.5,2.86,.34,False)]
    vertices, faces, gilded = [], [], []
    for row,(z,r,c,gold) in enumerate(profile):
        a = r-c
        for x,y in [(-a,-r),(a,-r),(r,-a),(r,a),(a,r),(-a,r),(-r,a),(-r,-a)]:
            vertices.append((x,y,z))
        if row:
            start = (row-1)*8
            for i in range(8):
                u,v = start+i,start+(i+1)%8
                faces.append((u,v,v+8,u+8))
                gilded.append(profile[row-1][3])
    for start,reverse in [(0,True),(len(vertices)-8,False)]:
        for i in range(1,7):
            face = (start,start+i,start+i+1)
            faces.append(face[::-1] if reverse else face)
    mesh = bpy.data.meshes.new("Nero marble podium")
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    mesh.materials.append(stone)
    mesh.materials.append(brass)
    for poly,gold in zip(mesh.polygons,gilded):
        poly.material_index = int(gold)
    base = bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(base)
    result.append(base)
    for side in range(4):
        angle = side*math.pi/2
        for width,depth,height,radius,mat in [
            (1.96,.045,.47,2.60,brass),(1.89,.013,.40,2.626,stone),
            (1.82,.012,.34,2.636,brass)]:
            bpy.ops.mesh.primitive_cube_add(size=1, location=(
                radius*math.sin(angle),-radius*math.cos(angle),.84))
            obj = bpy.context.object
            obj.name = "Dedication plate"
            obj.scale = (width,depth,height)
            bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
            obj.rotation_euler.z = angle
            obj.data.materials.append(mat)
            bevel = obj.modifiers.new("Rolled edge","BEVEL")
            bevel.width = .005
            bevel.segments = 2
            bpy.ops.object.modifier_apply(modifier=bevel.name)
            result.append(obj)
    return result
