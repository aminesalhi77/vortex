"""Route B test scene: a rigid mannequin that follows every convention of ROUTE_B.md.

    python3 make_test_scene.py --out mannequin.blend            (needs `pip install bpy`)
    blender -b -P make_test_scene.py -- --out mannequin.blend   (or inside Blender)

What it shows (and what vortex_render.py --selftest renders):
  * one armature "Rig", facing +X, feet on the ground at the origin, 1.8 m tall
    (67 px at the default 1.8/67 m per pixel);
  * bones named anchor_hip / anchor_neck / anchor_head / anchor_hand_front /
    anchor_hand_back / anchor_back (their HEADS are the anchors);
  * mesh parts in the collections lower / upper / arm_front / arm_back (the head
    in head_ref is a posing stand-in and is never rendered);
  * materials carrying the custom property vortex_slot ("skin", "cloth_main", ...);
  * actions named after the animations (idle, walk), all on the armature.
Real bodies (Mixamo or hand-rigged) replace the capsules; the names stay.
"""
import argparse
import math
import sys

import bpy

MPP = 1.8 / 67.0          # metres per pixel


def px(v):
    return v * MPP


def argv():
    a = sys.argv
    return a[a.index("--") + 1:] if "--" in a else a[1:]


def material(name, slot, dark=0):
    m = bpy.data.materials.new(name)
    m["vortex_slot"] = slot
    if dark:
        m["vortex_dark"] = dark
    return m


def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    arm = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", arm)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones

    def bone(name, head, tail, parent=None):
        b = eb.new(name)
        b.head = (px(head[0]), 0.0, px(head[1]))
        b.tail = (px(tail[0]), 0.0, px(tail[1]))
        if parent:
            b.parent = eb[parent]
        return b

    # pixel coords: x right (facing), z up from the feet; hip at 29 px (row 43 of 72)
    bone("root", (0, 0), (0, 4))
    bone("hip", (0, 29), (0, 35), "root")
    bone("spine", (0, 35), (0, 47), "hip")
    bone("neck", (0, 48), (0, 51), "spine")
    bone("head", (0, 51), (0, 60), "neck")
    for side, dx in (("front", 1.0), ("back", -1.0)):
        bone("thigh_" + side, (dx, 29), (dx, 16.8), "hip")
        bone("shin_" + side, (dx, 16.8), (dx, 5.2), "thigh_" + side)
        bone("foot_" + side, (dx, 5.2), (dx + 4, 1.5), "shin_" + side)
        bone("upperarm_" + side, (0, 46), (0, 37), "spine")
        bone("forearm_" + side, (0, 37), (0, 28.5), "upperarm_" + side)
        bone("anchor_hand_" + side, (0, 28.5), (0, 27), "forearm_" + side)
    bone("anchor_hip", (0, 29), (0, 30), "hip")
    bone("anchor_neck", (0, 50), (0, 51), "neck")
    bone("anchor_head", (1, 52), (1, 53), "head")
    bone("anchor_back", (-5, 45), (-5, 46), "spine")
    bpy.ops.object.mode_set(mode="OBJECT")

    mats = {"skin": material("skin", "skin"), "skin_back": material("skin_back", "skin", dark=-1),
            "cloth": material("tunic", "cloth_main"), "pants": material("trousers", "cloth_bottom"),
            "boots": material("boots", "leather"), "hair": material("hair", "hair")}
    # head_ref: a stand-in head for posing; never rendered (heads, hair and faces are the
    # hand-drawn head-space images, §7.4 "hand work")
    cols = {k: collection(k) for k in ("lower", "upper", "arm_front", "arm_back", "head_ref")}

    def part(name, col, bone_name, size, offset, mat, kind="cyl"):
        if kind == "sphere":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0)
        else:
            bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=1.0, depth=1.0)
        ob = bpy.context.active_object
        ob.name = name
        for c in ob.users_collection:
            c.objects.unlink(ob)
        cols[col].objects.link(ob)
        ob.scale = (px(size[0]), px(size[1]), px(size[2]))
        ob.data.materials.append(mats[mat])
        ob.parent = rig
        ob.parent_type = "BONE"
        ob.parent_bone = bone_name
        # parent-bone space: the child sits at the bone's TAIL; offset along the bone (y) in px
        ob.location = (0.0, px(offset), 0.0)
        ob.rotation_euler = (math.pi / 2, 0.0, 0.0)
        bpy.ops.object.shade_smooth()
        return ob

    # lower: pelvis, legs, boots (back leg darker)
    part("pelvis", "lower", "hip", (5.0, 4.0, 5.5), -4.0, "pants", "sphere")
    for side in ("front", "back"):
        part("thigh_" + side, "lower", "thigh_" + side, (2.6, 2.6, 12.2), -6.1, "pants")
        part("shin_" + side, "lower", "shin_" + side, (2.1, 2.1, 11.6), -5.8, "boots")
        part("foot_" + side, "lower", "foot_" + side, (2.0, 1.4, 4.6), -2.3, "boots")
    # upper: torso, neck, head
    part("torso", "upper", "spine", (5.2, 3.6, 13.0), -6.5, "cloth")
    part("neckm", "upper", "neck", (1.6, 1.6, 3.0), -1.5, "skin")
    part("headm", "head_ref", "head", (4.6, 4.6, 5.0), -4.5, "skin", "sphere")
    part("hairm", "head_ref", "head", (4.9, 4.4, 3.2), -1.5, "hair", "sphere")
    for side, mat in (("front", "skin"), ("back", "skin_back")):
        part("upperarm_" + side, "arm_" + side, "upperarm_" + side, (1.5, 1.5, 9.0), -4.5, "cloth")
        part("forearm_" + side, "arm_" + side, "forearm_" + side, (1.3, 1.3, 8.5), -4.25, mat)

    # animations on the armature: idle (breathing) and walk (leg + arm swing)
    rig.animation_data_create()
    pb = rig.pose.bones
    for pbone in pb:
        pbone.rotation_mode = "XYZ"

    def key(action_name, frames):
        act = bpy.data.actions.new(action_name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for f, pose in frames:
            for pbone in pb:
                pbone.rotation_euler = (0, 0, 0)
                pbone.location = (0, 0, 0)
            for bname, (rot, loc) in pose.items():
                pb[bname].rotation_euler = (0.0, 0.0, rot)
                pb[bname].location = loc
            for pbone in pb:
                pbone.keyframe_insert("rotation_euler", frame=f)
                pbone.keyframe_insert("location", frame=f)
        act.frame_range = (frames[0][0], frames[-1][0])
        return act

    z = (0.0, 0.0, 0.0)
    key("idle", [(1, {"spine": (0.0, z)}), (13, {"spine": (0.03, (0.0, px(0.5), 0.0))}), (25, {"spine": (0.0, z)})])
    walk = []
    for i in range(9):
        a = math.sin(i / 8 * 2 * math.pi)
        walk.append((1 + i * 4, {"thigh_front": (0.45 * a, z), "thigh_back": (-0.45 * a, z),
                                 "shin_front": (-max(0.0, -0.6 * a), z), "shin_back": (-max(0.0, 0.6 * a), z),
                                 "upperarm_front": (-0.35 * a, z), "upperarm_back": (0.35 * a, z),
                                 "hip": (0.0, (0.0, 0.0, px(abs(a) * 0.6)))}))
    key("walk", walk)
    rig.animation_data.action = bpy.data.actions["idle"]
    return rig


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="mannequin.blend")
    a = ap.parse_args(argv())
    build()
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    print("route_b: test mannequin ->", a.out)


if __name__ == "__main__":
    main()
