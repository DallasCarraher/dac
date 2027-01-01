"""The ranger's skeleton, shared by the model builder and the animations.

Units are meters. Heights follow the model sheet; widths follow the style illustration
(smooth_low_poly_render_soft_hair.png), whose hero is broader. Blender axes: +Z up, +Y is his
front, +X is HIS right. The glTF export turns that into Godot's convention: feet at the origin,
facing -Z, his right at +X.

The rest pose is an A-pose: legs straight and a little apart, arms held about 34 degrees out
from the body, hands open and relaxed.
"""

import math

import bpy
from mathutils import Quaternion, Vector

# name, parent, head, tail. Bones ending in R are listed; the L side is mirrored below.
CENTER_BONES = [
    ("Root", None, (0, 0, 0), (0, 0.2, 0)),
    ("Hips", "Root", (0, 0, 0.92), (0, 0, 1.07)),
    ("Spine", "Hips", (0, 0, 1.07), (0, 0, 1.22)),
    ("Chest", "Spine", (0, 0, 1.22), (0, 0, 1.40)),
    ("Neck", "Chest", (0, -0.01, 1.40), (0, 0.0, 1.50)),
    ("Head", "Neck", (0, 0.0, 1.50), (0, 0.0, 1.74)),
    # The swept-back top of the hair, so it can lag behind the head.
    ("Hair", "Head", (0, -0.05, 1.76), (0, -0.23, 1.80)),
    # The tunic flaps below the belt, so they can swing clear of the legs.
    ("FlapFront", "Hips", (0, 0.10, 1.07), (0, 0.15, 0.80)),
    ("FlapBack", "Hips", (0, -0.10, 1.07), (0, -0.15, 0.82)),
]


def _add(a, b, scale=1.0):
    return tuple(p + q * scale for p, q in zip(a, b))


def _unit(v):
    size = sum(x * x for x in v) ** 0.5
    return tuple(x / size for x in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# His right hand's own axes: down the hand from the wrist, out of the back of the hand, and
# toward the thumb. The hand rests open; HAND_CLOSING below folds it into a fist.
WRIST = (0.442, 0.012, 0.905)
HAND_SCALE = 1.42  # The scale the hand's shapes are written at (body.build_hand).
# The size it is built at, per axis (down the hand, out of its back, toward the thumb). Like Jak's:
# wrist to fingertip about 0.76 of the forearm, and the fist no wider than the wrist wrap. Down and
# back stay equal, so the fingers still fold about the thumb axis exactly as the bones turn.
HAND_SIZE = (1.0, 1.0, 0.76)
HAND_DOWN = _unit((0.40, 0.06, -0.90))
HAND_BACK = _unit(_cross(HAND_DOWN, (-0.22, 1.0, 0.0)))
HAND_THUMB = _cross(HAND_BACK, HAND_DOWN)


def in_hand(down, back, thumb):
    """A point given in the right hand's own axes, meters from the wrist."""
    d, b, t = HAND_SIZE
    return _add(_add(_add(WRIST, HAND_DOWN, down * d), HAND_BACK, back * b), HAND_THUMB, thumb * t)


# The hinges run through the middle of the fingers, whose bones end in balls. The
# length of each finger segment, and which way each points in the open hand and in the fist:
# degrees turned from straight down the hand toward the palm.
KNUCKLE = (0.084, 0.024)
FINGER_LENGTHS = (0.047, 0.032, 0.021)
FINGER_OPEN = (8.0, 24.0, 40.0)
FINGER_FIST = (58.0, 152.0, 236.0)


def _finger(turns):
    points = [KNUCKLE]
    for length, turn in zip(FINGER_LENGTHS, turns):
        a = math.radians(turn)
        points.append((points[-1][0] + length * math.cos(a), points[-1][1] - length * math.sin(a)))
    return tuple(points)


FINGER_CORNERS = _finger(FINGER_OPEN)
# The thumb: its root, its joint and its tip in the open hand, and where the last two go in the
# fist, across the first two fingers.
THUMB_CORNERS = ((0.024, -0.018, 0.050), (0.052, -0.030, 0.086), (0.085, -0.043, 0.114))
THUMB_FIST = ((0.052, -0.058, 0.060), (0.082, -0.074, 0.015))

SIDE_BONES = [
    ("Shoulder", "Chest", (0.04, 0, 1.37), (0.162, -0.005, 1.332)),
    ("UpperArm", "Shoulder", (0.162, -0.005, 1.332), (0.308, -0.015, 1.115)),
    ("Forearm", "UpperArm", (0.308, -0.015, 1.115), WRIST),
    ("Hand", "Forearm", WRIST, in_hand(0.088, 0.0, 0.0)),
    # The loose ends of the wrist wrap.
    ("WrapTail", "Forearm", (0.462, -0.03, 0.955), (0.56, -0.07, 0.945)),
    # The four fingers curl together on three shared bones; the thumb folds on two.
    ("Fingers1", "Hand", in_hand(*FINGER_CORNERS[0], 0.0), in_hand(*FINGER_CORNERS[1], 0.0)),
    ("Fingers2", "Fingers1", in_hand(*FINGER_CORNERS[1], 0.0), in_hand(*FINGER_CORNERS[2], 0.0)),
    ("Fingers3", "Fingers2", in_hand(*FINGER_CORNERS[2], 0.0), in_hand(*FINGER_CORNERS[3], 0.0)),
    ("Thumb1", "Hand", in_hand(*THUMB_CORNERS[0]), in_hand(*THUMB_CORNERS[1])),
    ("Thumb2", "Thumb1", in_hand(*THUMB_CORNERS[1]), in_hand(*THUMB_CORNERS[2])),
    # The knee sits low, inside the baggy trousers, so thigh and shin are nearly the same length
    # and he can fold up into a ball.
    ("Thigh", "Hips", (0.088, 0, 0.87), (0.130, 0.008, 0.53)),
    ("Shin", "Thigh", (0.130, 0.008, 0.53), (0.172, 0.0, 0.165)),
    ("Foot", "Shin", (0.172, 0.0, 0.165), (0.184, 0.135, 0.055)),
    ("Toe", "Foot", (0.184, 0.135, 0.055), (0.188, 0.25, 0.055)),
]
CENTER_PARENTS = {bone[0] for bone in CENTER_BONES}


def _fold_side(a, b):
    """The way a finger segment folds: square to it, turned from its direction toward closing."""
    along, back = b[0] - a[0], b[1] - a[1]
    size = (along * along + back * back) ** 0.5
    along, back = along / size, back / size
    return tuple(back * d - along * k for d, k in zip(HAND_DOWN, HAND_BACK))


# The finger and thumb bones are rolled so that each one hinges about its own X axis: a positive
# turn about X closes the hand, on both sides. Each entry is where the bone's Z axis faces, the
# side it folds toward. Given for his right hand; x is mirrored for the left.
HINGE_SIDE = {
    "Fingers1": _fold_side(FINGER_CORNERS[0], FINGER_CORNERS[1]),
    "Fingers2": _fold_side(FINGER_CORNERS[1], FINGER_CORNERS[2]),
    "Fingers3": _fold_side(FINGER_CORNERS[2], FINGER_CORNERS[3]),
    "Thumb1": tuple(-t - 0.4 * k for t, k in zip(HAND_THUMB, HAND_BACK)),
    "Thumb2": tuple(-t - 0.4 * k for t, k in zip(HAND_THUMB, HAND_BACK)),
}



def _closing():
    """How far and about which axis (character space, his right hand) each finger bone turns,
    relative to its parent, to go from the open hand to the full fist."""
    turns = {}
    before = 0.0
    for k, (opened, closed) in enumerate(zip(FINGER_OPEN, FINGER_FIST)):
        turns["Fingers%d" % (k + 1)] = (HAND_THUMB, closed - opened - before)
        before = closed - opened
    rest = [Vector(in_hand(*p)) for p in THUMB_CORNERS]
    fist = [rest[0]] + [Vector(in_hand(*p)) for p in THUMB_FIST]
    first = (rest[1] - rest[0]).rotation_difference(fist[1] - fist[0])
    second = (rest[2] - rest[1]).rotation_difference(first.inverted() @ (fist[2] - fist[1]))
    for name, q in (("Thumb1", first), ("Thumb2", second)):
        axis, angle = Quaternion(q).to_axis_angle()
        turns[name] = (tuple(axis), math.degrees(angle))
    return turns


HAND_CLOSING = _closing()

BONES = list(CENTER_BONES)
for side, suffix in ((1, "R"), (-1, "L")):
    for name, parent, head, tail in SIDE_BONES:
        BONES.append((
            name + suffix,
            parent if parent in CENTER_PARENTS else parent + suffix,
            (head[0] * side, head[1], head[2]),
            (tail[0] * side, tail[1], tail[2]),
        ))
BONE_NAMES = [bone[0] for bone in BONES]


def build_armature(name: str = "Ranger"):
    """Creates the armature object in the current scene and returns it."""
    data = bpy.data.armatures.new(name)
    armature = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, parent, head, tail in BONES:
        bone = data.edit_bones.new(bone_name)
        bone.head = Vector(head)
        bone.tail = Vector(tail)
        # The same roll everywhere keeps left and right bones mirror images of each other.
        bone.roll = 0.0
        toward = HINGE_SIDE.get(bone_name[:-1])
        if toward:
            bone.align_roll(Vector((toward[0] * (-1 if bone_name.endswith("L") else 1), toward[1], toward[2])))
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature
