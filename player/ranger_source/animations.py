"""The ranger's animations, written as code so they can be tuned and rebuilt.

    import animations
    actions = animations.add_animations(armature)   # armature from rig.build_armature()

How it works, in the order of the code:

1. Timing. The constants below are the first thing to tune.
2. Poses. A pose is a dict of named "channels" in degrees and meters, measured in character
   space (+Y is his front, +X his right, +Z up) relative to the A-pose, for example
   {"hips_pitch": 12, "armR_fwd": 50, "elbowR": 95}. Channels that are left out are zero.
   `solve_pose` turns a pose into one rotation per bone. The bone axes are read from the
   armature when this runs, so moving a joint in rig.py does not break anything here.
3. Legs. Clips on the ground place the feet ("inverse kinematics": say where the boot is, and
   the thigh and shin angles are solved from that), so a planted boot stays planted. Clips in
   the air give thigh and knee angles directly.
4. Gait. Walk and Run share one foot cycle: the planted boot travels straight back at the
   clip's speed, then swings through the air along a few key leg angles.
5. Clips. One function per clip that returns the pose at time t.
6. Secondary motion. Hair, tunic flaps and wrap ends are not posed by hand. Each is a small
   pendulum on a spring that is dragged along by the body and pushed by the air, which is what
   makes them lag, overshoot and settle.
7. Baking. Every clip is sampled at every frame (60 a second), written to a Blender Action,
   and put on its own NLA track so the glTF exporter (export_animation_mode="ACTIONS") writes
   all of them. Loops end on a copy of their first frame; Land and Throw end on Idle's first.

Cartoon timing notes: squash and stretch is done with the pose (crouch low, reach long), never
by scaling bones. Fast moves get 2 to 4 frames; holds and settles get the rest.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from math import atan2, cos, degrees, pi, radians, sin, sqrt
from typing import Callable

import bpy
import rig as rig_module
from mathutils import Matrix, Quaternion, Vector

# ----------------------------------------------------------------------------------------------
# 1. Timing
# ----------------------------------------------------------------------------------------------

FPS = 60  # Every frame gets a key, so the game can resample linearly at any rate.

IDLE_SECONDS = 2.5  # One breath.

RUN_SPEED = 6.0  # m/s the game moves him while Run plays at speed 1.
RUN_CYCLE_SECONDS = 0.5  # Two steps. Stride (two steps) = speed * cycle = 3.0 m.
RUN_STANCE = 0.23  # Part of the cycle each boot is on the ground. Under 0.5 means a flight phase.

WALK_SPEED = 1.5
WALK_CYCLE_SECONDS = 0.8  # Stride = 1.2 m.
WALK_STANCE = 0.6  # Over 0.5: both boots are down for a moment, which is what makes it a walk.

JUMP_START_SECONDS = 8 / 60
JUMP_START_CROUCH_AT = 4 / 60  # The anticipation: lowest point of the crouch.
JUMP_START_HEEL_LIFT = 42.0  # Degrees the heels are off the ground at the end of the launch.
JUMP_RISE_SECONDS = 0.5
TUCK_SECONDS = 0.45  # One full somersault.
TUCK_CENTER_HEIGHT = 0.95  # Height above the feet origin that the ball spins around.
TUCK_KNEE = 140.0  # Knee fold in the ball, degrees. The trousers bunch behind the knee past about 140.
TUCK_GRIP_ALONG_SHIN = 0.30  # Where the hands hold the shins: 0 = knee, 1 = ankle.
TUCK_GRIP_RADIUS = 0.178  # From the middle of the shin bone to the middle of the palm bones, meters.
TUCK_GRIP_AROUND = 60.0  # Where on the shin the palm lies: 0 = the outer side, 90 = the front. Degrees.
FALL_SECONDS = 0.6
FALL_WIND = 8.0  # m/s of air rushing up past him; lifts the hair, flaps and wrap ends.
LAND_SECONDS = 0.3
LAND_TOUCH_HEEL_LIFT = 24.0  # Degrees the heels are still up when the toes touch down.
LAND_SQUASH_AT = 4 / 60  # Deepest point of the landing crouch.
LAND_OVERSHOOT_AT = 0.2  # He springs a little past the idle height, then settles.
THROW_SECONDS = 0.35
THROW_WINDUP_AT = 0.1  # Fist cocked back.
THROW_HIT_AT = 10 / 60  # Arm fully out, 4 frames after the wind-up. The game releases the fist here.
THROW_HOLD_UNTIL = 15 / 60
# Godot samples imported animations 30 times a second unless told otherwise, so the key
# moments above sit on even frames (multiples of 1/30 s) and are never skipped.

# The boot, measured from the ankle joint. The toe joint (ball of the foot) comes from the rig.
BOOT_HEEL_BACK = 0.125  # How far the heel's ground contact is behind the ankle.
# The boot shaft follows the shin and the boot creases at the ankle, so the ankle only bends
# this far from its rest angle. Every clip is held to it (see clamp_ankle).
ANKLE_UP_MAX = 45.0  # Toes pulled up toward the shin, degrees.
ANKLE_DOWN_MAX = 50.0  # Toes pointed away from the shin, degrees.

# Hands. The hand rests open; the four fingers curl together on three bones and the thumb folds
# on two. rig.HAND_CLOSING says how far each turns for a full fist. Poses ask for a share of it
# with the channels fistR / fistL (0 = as modelled, softly curled; below 0 = straighter; 1 = full fist) and gripR / gripL (1 = holding a shin).
HAND_BONES = tuple(rig_module.HAND_CLOSING)
GRIP_FIST = 0.36  # The fist share of a hand holding a shin.
HAND_OPEN = -0.06  # The fist share of a relaxed open hand: fingers nearly straight.
HAND_IDLE = -0.11  # Hanging at rest the fingers are nearly straight, so the hand does not read as a fist.

Pose = dict  # channel name -> degrees or meters

X_AXIS = Vector((1.0, 0.0, 0.0))
Y_AXIS = Vector((0.0, 1.0, 0.0))
Z_AXIS = Vector((0.0, 0.0, 1.0))
IDENTITY = Quaternion()
STRETCH = [0.0]  # Furthest any boot target was out of the leg's reach in the clip being baked.
ANKLE_CLAMPED = [0.0]  # Most degrees an ankle had to be pulled back inside its limits.

SIDES = (("R", 1.0), ("L", -1.0))
TORSO_BONES = ("Hips", "Spine", "Chest", "Neck", "Head")
# Loose parts moved by simulate_secondary. Wrap tails are found by this prefix, so the rig may
# name them WrapTailR, WrapTail1R, WrapTailBackL...: whatever starts with it gets tail motion.
SECONDARY_BONES = ("Hair", "FlapFront", "FlapBack")
WRAP_TAIL_PREFIX = "WrapTail"


# ----------------------------------------------------------------------------------------------
# Small math helpers
# ----------------------------------------------------------------------------------------------


def rot(axis: Vector, angle_degrees: float) -> Quaternion:
    return Quaternion(axis, radians(angle_degrees))


def mirror(q: Quaternion) -> Quaternion:
    """The same rotation seen in a mirror across the character's middle (for the left side)."""
    return Quaternion((q.w, q.x, -q.y, -q.z))


def hinge_axis(direction: Vector) -> Vector:
    """The sideways axis a knee or elbow folds around: +X made square to the bone."""
    return (X_AXIS - direction * X_AXIS.dot(direction)).normalized()


def frame(direction: Vector, hinge: Vector) -> Quaternion:
    """Orientation of a limb bone given where it points and its hinge axis."""
    third = direction.cross(hinge)
    return Matrix((direction, hinge, third)).transposed().to_quaternion()


def ankle_bend(foot_from_shin: Quaternion) -> float:
    """How far the ankle is bent from rest, in degrees. Positive = toes pointed down."""
    forward = foot_from_shin @ Y_AXIS
    return degrees(atan2(-forward.z, forward.y))


def clamp_ankle(foot_from_shin: Quaternion) -> Quaternion:
    """Keeps the ankle inside ANKLE_UP_MAX..ANKLE_DOWN_MAX so the boot does not fold in half."""
    bend = ankle_bend(foot_from_shin)
    over = bend - max(-ANKLE_UP_MAX, min(ANKLE_DOWN_MAX, bend))
    if over == 0.0:
        return foot_from_shin
    ANKLE_CLAMPED[0] = max(ANKLE_CLAMPED[0], abs(over))
    return rot(X_AXIS, over) @ foot_from_shin


def lerp(a: float, b: float, w: float) -> float:
    return a + (b - a) * w


def clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def smooth(x: float) -> float:
    """Ease in and out: slow, fast, slow."""
    x = clamp01(x)
    return x * x * (3.0 - 2.0 * x)


def ease_out(x: float, power: float = 3.0) -> float:
    """Fast start, soft stop. Use for hits and for snapping into a pose."""
    return 1.0 - (1.0 - clamp01(x)) ** power


def ease_in(x: float, power: float = 2.0) -> float:
    """Slow start, fast end. Use for moves that accelerate, such as a push-off."""
    return clamp01(x) ** power


def wave(phase: float, peak_at: float = 0.0, cycles: float = 1.0) -> float:
    """A cosine that is +1 when phase == peak_at. `phase` runs 0..1 over a loop."""
    return cos(2.0 * pi * cycles * (phase - peak_at))


def blend(a: Pose, b: Pose, w: float) -> Pose:
    """Channel by channel mix of two poses."""
    return {key: lerp(channel(a, key), channel(b, key), w) for key in set(a) | set(b)}


def add(base: Pose, **offsets: float) -> Pose:
    """A copy of `base` with values added to some channels (for layering breathing, bounce...)."""
    out = dict(base)
    for key, value in offsets.items():
        out[key] = channel(base, key) + value
    return out


# Channels that are not zero in the A-pose. Filled in from the rig by add_animations.
DEFAULTS: Pose = {}


def channel(pose: Pose, key: str) -> float:
    value = pose.get(key)
    return DEFAULTS.get(key, 0.0) if value is None else value


def both(**channels: float) -> Pose:
    """Writes the same arm or leg channels for both sides: both(arm_out=15) sets armR_out and
    armL_out. The part before the first underscore gets the side letter."""
    out: Pose = {}
    for key, value in channels.items():
        part, _, rest = key.partition("_")
        for side, _sign in SIDES:
            out[part + side + ("_" + rest if rest else "")] = value
    return out


def sequence(t: float, keys: list, lag: dict | None = None, duration: float = 0.0) -> Pose:
    """Plays key poses: keys is a list of (time, pose, ease) where `ease` shapes the move INTO
    that key. `lag` delays channels by name prefix, for example {"arm": 0.02}, so the arms
    arrive after the body (overlap). The delay fades to zero at both ends of the clip."""
    def at(time: float) -> Pose:
        if time <= keys[0][0]:
            return dict(keys[0][1])
        for (t0, pose0, _), (t1, pose1, ease) in zip(keys, keys[1:]):
            if time <= t1:
                return blend(pose0, pose1, ease((time - t0) / (t1 - t0)))
        return dict(keys[-1][1])

    out = at(t)
    if lag:
        fade = sin(pi * clamp01(t / duration))
        for prefix, seconds in lag.items():
            late = at(t - seconds * fade)
            for key in late:
                if key.startswith(prefix):
                    out[key] = late[key]
    return out


def hermite(nodes: list, u: float, start_slope: tuple, end_slope: tuple) -> tuple:
    """A smooth curve through nodes [(u, value, value, ...)], with given slopes at both ends."""
    count = len(nodes)
    slopes = []
    for i, node in enumerate(nodes):
        if i == 0:
            slopes.append(start_slope)
        elif i == count - 1:
            slopes.append(end_slope)
        else:
            before, after = nodes[i - 1], nodes[i + 1]
            slopes.append(tuple((a - b) / (after[0] - before[0]) for a, b in zip(after[1:], before[1:])))
    for i in range(count - 1):
        if u <= nodes[i + 1][0] or i == count - 2:
            u0, u1 = nodes[i][0], nodes[i + 1][0]
            span = u1 - u0
            s = clamp01((u - u0) / span)
            h00 = 2 * s**3 - 3 * s**2 + 1
            h10 = s**3 - 2 * s**2 + s
            h01 = -2 * s**3 + 3 * s**2
            h11 = s**3 - s**2
            return tuple(
                h00 * p0 + h10 * span * m0 + h01 * p1 + h11 * span * m1
                for p0, p1, m0, m1 in zip(nodes[i][1:], nodes[i + 1][1:], slopes[i], slopes[i + 1])
            )
    raise ValueError("empty curve")


# ----------------------------------------------------------------------------------------------
# 2. The rig, measured from the armature, and poses -> bone rotations
# ----------------------------------------------------------------------------------------------


class Rig:
    """Rest-pose measurements read from the armature, so nothing here hard-codes rig.py."""

    def __init__(self, armature) -> None:
        bones = armature.data.bones
        self.parent = {bone.name: bone.parent.name if bone.parent else None for bone in bones}
        self.head = {bone.name: bone.head_local.copy() for bone in bones}
        self.tail = {bone.name: bone.tail_local.copy() for bone in bones}
        self.rest = {bone.name: bone.matrix_local.to_quaternion() for bone in bones}
        self.dir = {name: (self.tail[name] - self.head[name]).normalized() for name in self.head}
        self.length = {name: (self.tail[name] - self.head[name]).length for name in self.head}
        # Parents before children.
        self.order: list = []
        remaining = [bone.name for bone in bones]
        while remaining:
            for name in list(remaining):
                if self.parent[name] is None or self.parent[name] in self.order:
                    self.order.append(name)
                    remaining.remove(name)
        self.hinge = {name: hinge_axis(self.dir[name]) for name in self.head}
        arm = self.dir["UpperArmR"]
        self.arm_rest_out = degrees(atan2(arm.x, -arm.z))  # How far the A-pose holds the arms out.
        self.thigh_length = (self.head["ShinR"] - self.head["ThighR"]).length
        self.shin_length = (self.head["FootR"] - self.head["ShinR"]).length
        self.ankle_height = self.head["FootR"].z
        self.ball_ahead = self.head["ToeR"].y - self.head["FootR"].y  # Ankle to ball of the foot.
        self.toe_joint_height = self.head["ToeR"].z
        self.hip_joint_height = self.head["ThighR"].z

    def offset(self, name: str) -> Vector:
        """Where a bone starts, measured from where its parent starts."""
        return self.head[name] - self.head[self.parent[name]]


def torso_rotation(pose: Pose, name: str) -> Quaternion:
    """pitch: bow forward. yaw: turn to his left. roll: lean to his right."""
    key = name.lower()
    return (
        rot(Z_AXIS, channel(pose, key + "_yaw"))
        @ rot(Y_AXIS, channel(pose, key + "_roll"))
        @ rot(X_AXIS, -channel(pose, key + "_pitch"))
    )


def solve_pose(rig: Rig, pose: Pose, legs: str) -> tuple:
    """Turns a pose into (rotations, hips position).

    Each rotation is in character axes and relative to the parent bone, so "elbowR": 90 folds
    the right elbow by 90 degrees wherever the upper arm happens to point.

    Body channels (degrees unless noted):
      hips_x / hips_y / hips_z      hips offset in meters (right, forward, up)
      <bone>_pitch/_yaw/_roll       for hips, spine, chest, neck, head
      flip, flip_y, flip_z          somersault the whole body forward around the point
                                    (flip_y, flip_z) of the character
    Arm channels, per side (R or L):
      shR_up, shR_fwd               shrug the shoulder bone
      armR_fwd                      swing the upper arm forward (90 = pointing ahead)
      armR_out                      upper arm out from hanging straight down (90 = T-pose)
      armR_twist                    turn the upper arm inward, so a bent forearm crosses the body
      elbowR                        fold the elbow
      handR_flex / _bend / _twist   curl the hand toward the palm / thumb side / spin it
      fistR                         close the fingers and thumb: 0 = open, 1 = full fist
      gripR                         close them around something: 1 = holding a shin
    Leg channels with legs="fk" (angles):
      thighR_fwd, thighR_out, thighR_twist, kneeR, footR_pitch (toe down), footR_yaw, toeR
    Leg channels with legs="ik" (boot placement, measured from where the ankle is at rest):
      footR_y, footR_x (outward), footR_z   meters
      footR_pitch (toe down, heel up), footR_yaw (toe out), footR_roll, toeR (toe bent up)
      kneeR_out                             point the knee outward
    """
    rots = {name: IDENTITY.copy() for name in rig.order}
    for name in TORSO_BONES:
        rots[name] = torso_rotation(pose, name)
    hips_pos = rig.head["Hips"] + Vector(
        (channel(pose, "hips_x"), channel(pose, "hips_y"), channel(pose, "hips_z")))
    flip = channel(pose, "flip")
    if flip:
        turn = rot(X_AXIS, -flip)
        pivot = Vector((0.0, channel(pose, "flip_y"), channel(pose, "flip_z")))
        rots["Hips"] = turn @ rots["Hips"]
        hips_pos = pivot + turn @ (hips_pos - pivot)

    for side, sign in SIDES:
        def sided(q: Quaternion) -> Quaternion:
            return q if sign > 0 else mirror(q)

        def get(key: str) -> float:
            part, _, rest = key.partition("_")
            return channel(pose, part + side + ("_" + rest if rest else ""))

        # Axes are taken from the right side's bones; the left side mirrors the result.
        upper, fore, hand = rig.dir["UpperArmR"], rig.dir["ForearmR"], rig.dir["HandR"]
        rots["Shoulder" + side] = sided(rot(Z_AXIS, get("sh_fwd")) @ rot(Y_AXIS, -get("sh_up")))
        rots["UpperArm" + side] = sided(
            rot(X_AXIS, get("arm_fwd"))
            @ rot(Y_AXIS, -(get("arm_out") - rig.arm_rest_out))
            @ rot(upper, -get("arm_twist")))
        rots["Forearm" + side] = sided(rot(rig.hinge["ForearmR"], get("elbow")))
        palm_axis = (Y_AXIS - hand * Y_AXIS.dot(hand)).normalized()
        rots["Hand" + side] = sided(
            rot(rig.hinge["HandR"], get("hand_bend"))
            @ rot(palm_axis, get("hand_flex"))
            @ rot(hand, -get("hand_twist")))
        if "Fingers1R" in rig.rest:
            fist, grip = get("fist"), get("grip")
            closed = lerp(fist, max(fist, GRIP_FIST), grip)
            for bone in HAND_BONES:
                axis, angle = rig_module.HAND_CLOSING[bone]
                rots[bone + side] = sided(rot(Vector(axis), closed * angle))

        foot_world = sided(
            rot(Z_AXIS, -get("foot_yaw")) @ rot(Y_AXIS, get("foot_roll")) @ rot(X_AXIS, -get("foot_pitch")))
        rots["Toe" + side] = rot(X_AXIS, get("toe"))
        if legs == "fk":
            rots["Thigh" + side] = sided(
                rot(X_AXIS, get("thigh_fwd"))
                @ rot(Y_AXIS, -get("thigh_out"))
                @ rot(rig.dir["ThighR"], get("thigh_twist")))
            rots["Shin" + side] = sided(rot(rig.hinge["ShinR"], -get("knee")))
            rots["Foot" + side] = clamp_ankle(foot_world)
        else:
            hip_joint = hips_pos + rots["Hips"] @ rig.offset("Thigh" + side)
            ankle = rig.head["Foot" + side] + Vector((sign * get("foot_x"), get("foot_y"), get("foot_z")))
            thigh_world, shin_world, _stretch = solve_leg(rig, side, sign, hip_joint, ankle, get("knee_out"))
            rots["Thigh" + side] = rots["Hips"].inverted() @ thigh_world
            rots["Shin" + side] = thigh_world.inverted() @ shin_world
            rots["Foot" + side] = clamp_ankle(shin_world.inverted() @ foot_world)
    return rots, hips_pos


# ----------------------------------------------------------------------------------------------
# 3. Legs: boot placement -> thigh and shin rotations
# ----------------------------------------------------------------------------------------------


def solve_leg(rig: Rig, side: str, sign: float, hip: Vector, ankle: Vector, knee_out: float) -> tuple:
    """Two-bone inverse kinematics: the thigh and shin rotations (in character space) that put
    the ankle on its target with the knee pointing forward. Also returns how far the target
    was out of reach, which should be zero."""
    upper, lower = rig.thigh_length, rig.shin_length
    to_ankle = ankle - hip
    distance = to_ankle.length
    reach = upper + lower - 1e-4
    stretch = max(0.0, distance - reach)
    STRETCH[0] = max(STRETCH[0], stretch)
    distance = max(abs(upper - lower) + 1e-3, min(reach, distance))
    line = to_ankle.normalized()
    # The knee folds around a sideways axis, so it always ends up on the "front" of the line
    # from hip to ankle: forward when the boot is below, down when the boot is kicked up behind.
    across_axis = Vector((cos(radians(knee_out)), -sign * sin(radians(knee_out)), 0.0))
    bend = across_axis.cross(line).normalized()
    along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
    across = sqrt(max(upper * upper - along * along, 0.0))
    knee = hip + line * along + bend * across
    hinge = line.cross(bend).normalized()
    thigh_dir = (knee - hip).normalized()
    shin_dir = (hip + line * distance - knee).normalized()
    thigh_name, shin_name = "Thigh" + side, "Shin" + side
    thigh_world = frame(thigh_dir, hinge) @ frame(rig.dir[thigh_name], rig.hinge[thigh_name]).inverted()
    shin_world = frame(shin_dir, hinge) @ frame(rig.dir[shin_name], rig.hinge[shin_name]).inverted()
    return thigh_world, shin_world, stretch


def forward_kinematics(rig: Rig, rots: dict, hips_pos: Vector) -> tuple:
    """Character-space rotation and start position of every bone for the given rotations."""
    world: dict = {}
    position: dict = {}
    for name in rig.order:
        parent = rig.parent[name]
        if parent is None:
            world[name] = rots[name].copy()
            position[name] = rig.head[name].copy()
        else:
            world[name] = world[parent] @ rots[name]
            position[name] = position[parent] + world[parent] @ rig.offset(name)
        if name == "Hips":
            position[name] = hips_pos.copy()
    return world, position


# ----------------------------------------------------------------------------------------------
# 4. Gait: one foot cycle shared by Walk and Run
# ----------------------------------------------------------------------------------------------


@dataclass
class Gait:
    """A foot cycle. Phase 0 is the moment the boot touches down; it stays planted for
    `stance` of the cycle, sliding straight back at `speed` (in the game, the ground stands
    still and he moves forward at that speed), then swings forward through the air."""

    speed: float  # m/s
    cycle: float  # seconds for two steps
    stance: float  # part of the cycle the boot is planted
    strike_y: float  # how far ahead of its rest spot the ankle is at touchdown, meters
    strike_pitch: float  # boot angle at touchdown; negative = toe up, heel first
    flat_at: float  # part of the stance at which the sole is flat
    heel_off_at: float  # part of the stance at which the heel starts to peel up
    toe_off_pitch: float  # boot angle when it leaves the ground (heel up)
    # The boot's path through the air: (part of the swing 0..1, ankle forward, ankle lift,
    # boot pitch), measured like the foot channels (meters from the ankle's rest spot; pitch
    # 90 = sole facing straight back).
    swing: list = field(default_factory=list)
    lift_off_rise: float = 0.7  # How briskly the boot is picked up at the start of the swing.
    landing_drop: float = 0.5  # How steeply the boot comes down at the end of the swing.
    foot_x: float = 0.0  # boots closer together (negative) than in the A-pose, meters
    toe_bend_max: float = 60.0  # The boots are soft: the toe can stay flat while the heel is high.


def stance_boot(rig: Rig, gait: Gait, phase: float) -> tuple:
    """Ankle position (forward, lift above its rest height) and boot pitch while planted.
    The sole's contact point moves back at exactly gait.speed; the boot rolls heel, flat, toe."""
    flat_y = gait.strike_y - gait.speed * gait.cycle * phase
    part = phase / gait.stance
    if part < gait.flat_at:
        pitch = gait.strike_pitch * (1.0 - smooth(part / gait.flat_at))
    elif part > gait.heel_off_at:
        pitch = gait.toe_off_pitch * ease_in((part - gait.heel_off_at) / (1.0 - gait.heel_off_at), 1.6)
    else:
        pitch = 0.0
    height = rig.ankle_height
    c, s = cos(radians(pitch)), sin(radians(pitch))
    if pitch >= 0.0:  # Heel up: the boot hinges at the toe joint, which stays where it is.
        ahead, up = rig.ball_ahead, height - rig.toe_joint_height
        return flat_y + ahead - ahead * c + up * s, ahead * s + up * c - up, pitch
    back = BOOT_HEEL_BACK  # Toe up: the boot pivots on the heel.
    return flat_y - back + back * c + height * s, -back * s + height * c - height, pitch


def gait_boot(rig: Rig, gait: Gait, phase: float) -> tuple:
    """(forward, lift, pitch) of one boot at any phase of the cycle."""
    phase %= 1.0
    if phase < gait.stance:
        return stance_boot(rig, gait, phase)
    # The swing is a smooth curve from where the boot leaves the ground, through the swing
    # keys, to where it lands. It leaves at the speed it had on the ground and comes down
    # already moving backward, so the boot does not skid when it touches.
    swing_part = 1.0 - gait.stance
    step = 1e-3
    lift_off, before = stance_boot(rig, gait, gait.stance), stance_boot(rig, gait, gait.stance - step)
    touch_down, after = stance_boot(rig, gait, 0.0), stance_boot(rig, gait, step)
    start_slope = tuple((a - b) / step * swing_part for a, b in zip(lift_off, before))
    end_slope = tuple((a - b) / step * swing_part for a, b in zip(after, touch_down))
    start_slope = (start_slope[0], max(start_slope[1], gait.lift_off_rise), start_slope[2])
    end_slope = (end_slope[0], -gait.landing_drop, end_slope[2])
    nodes = [(0.0, *lift_off), *gait.swing, (1.0, *touch_down)]
    return hermite(nodes, (phase - gait.stance) / swing_part, start_slope, end_slope)


def gait_pose(rig: Rig, gait: Gait, phase: float) -> Pose:
    """Both boots: the right one touches down at phase 0, the left one half a cycle later."""
    pose: Pose = {}
    for side, offset in (("R", 0.0), ("L", 0.5)):
        y, z, pitch = gait_boot(rig, gait, phase + offset)
        pose["foot" + side + "_y"] = y
        pose["foot" + side + "_z"] = z
        pose["foot" + side + "_x"] = gait.foot_x
        pose["foot" + side + "_pitch"] = pitch
        # While the heel peels up the toe stays flat on the ground; it straightens again
        # during the first part of the swing.
        own_phase = (phase + offset) % 1.0
        if own_phase < gait.stance:
            pose["toe" + side] = max(0.0, min(gait.toe_bend_max, pitch))
        else:
            swing = (own_phase - gait.stance) / (1.0 - gait.stance)
            pose["toe" + side] = max(0.0, min(gait.toe_bend_max, pitch)) * (1.0 - smooth((swing - 0.08) / 0.25))
    return pose


# ----------------------------------------------------------------------------------------------
# 5. Clips
# ----------------------------------------------------------------------------------------------


@dataclass
class Clip:
    name: str
    seconds: float
    loop: bool
    legs: str  # "ik": boots are placed. "fk": leg angles are given.
    pose_at: Callable  # time in seconds -> Pose
    wind: Vector = field(default_factory=Vector)  # Air moving past him, m/s, in character space.
    gust: float = 0.0  # Flutter: how much the wind varies, 0..1.
    wind_before: Vector | None = None  # Air before a one-shot starts (Land starts from a fall).
    ends_on_idle: bool = False
    flap_lift: float = 62.0  # Wind and momentum alone never lift a tunic flap past this, degrees.


def idle_pose(t: float) -> Pose:
    """The hero's stance of the illustration: boots wide apart, chest up, shoulders square, the
    arms hanging a hand's width off the hips with soft elbows and relaxed open hands.
    Everything moves on whole numbers of cycles per loop so the end meets the start."""
    phase = t / IDLE_SECONDS
    breath = sin(2 * pi * phase)  # +1 = lungs full
    sway = wave(phase, 0.35)  # +1 = weight furthest over the left leg.
    pose: Pose = dict(
        # The weight rests between the boots, a little more on the left one, and drifts.
        hips_x=-0.018 - 0.010 * sway, hips_y=0.0, hips_z=-0.062 + 0.007 * breath,
        hips_roll=1.5 + 1.0 * sway, hips_yaw=-5.0 - 1.0 * sway, hips_pitch=3.0,
        spine_roll=-1.0 - 0.7 * sway, spine_yaw=2.0, spine_pitch=0.0 - 1.4 * breath,
        # Chest up and out; it swells and rolls back as he breathes in.
        chest_roll=-1.0 - 0.6 * sway, chest_yaw=3.0 + 1.2 * sway, chest_pitch=-6.0 - 3.0 * breath,
        neck_pitch=2.0 + 2.0 * breath, neck_roll=0.5,
        head_pitch=0.0 + 1.5 * wave(phase, 0.6), head_yaw=4.0 * wave(phase, 0.2), head_roll=0.5 + 1.5 * wave(phase, 0.45),
        # Boots planted wide and turned out, the right one ahead, knees soft.
        footR_y=0.07, footR_x=0.055, footR_yaw=18.0, kneeR_out=8.0,
        footL_y=-0.05, footL_x=0.05, footL_yaw=14.0, kneeL_out=6.0,
        # The shoulders rise a little as he breathes in; the arms open against the sway, so the hands
        # keep clear of the trousers.
        shR_up=-4.0 + 1.0 * breath, shL_up=-4.0 + 1.0 * breath, shR_fwd=-3.0, shL_fwd=-3.0,
        armR_out=20.0 + 2.0 * wave(phase, 0.78), armR_fwd=-3.0 + 1.5 * wave(phase, 0.30), armR_twist=-6.0,
        elbowR=11.0 + 1.5 * wave(phase, 0.40), handR_flex=-7.0 + 1.5 * wave(phase, 0.50), handR_bend=6.0,
        armL_out=21.5 + 1.0 * wave(phase, 0.78), armL_fwd=-4.0 + 1.5 * wave(phase, 0.45), armL_twist=-6.0,
        elbowL=12.0 + 1.5 * wave(phase, 0.55), handL_flex=-7.0 + 1.5 * wave(phase, 0.65), handL_bend=6.0,
        # Open hands with a soft curl that tightens and eases a little, each hand in its own time.
        fistR=HAND_IDLE + 0.04 * wave(phase, 0.55), fistL=HAND_IDLE + 0.02 + 0.04 * wave(phase, 0.8),
    )
    return pose


RUN_TRACK = -0.092  # How much closer to the center line each boot lands than it stands in the A-pose, meters.


def run_gait() -> Gait:
    return Gait(
        speed=RUN_SPEED, cycle=RUN_CYCLE_SECONDS, stance=RUN_STANCE,
        strike_y=0.18, strike_pitch=-6.0, flat_at=0.2, heel_off_at=0.45, toe_off_pitch=55.0,
        foot_x=RUN_TRACK,
        swing=[
            (0.20, -0.54, 0.46, 118.0),  # Boot kicks up behind: the sole flashes at the camera.
            (0.44, -0.40, 0.45, 100.0),  # Folded leg whips forward under the hips.
            (0.66, 0.05, 0.30, 14.0),  # Knee high in front, shin hanging.
            (0.86, 0.23, 0.13, -14.0),  # Reach for the ground, toe up.
        ],
    )


def run_pose(rig: Rig, t: float) -> Pose:
    """A tight sprint: everything moves in the plane of travel. The boots land under the hips near
    the center line, the elbows stay by the ribs and the fists pump straight ahead and back.
    Phase 0: right boot touches down. 0.23: it leaves; he is in the air until the left boot lands
    at 0.5."""
    phase = t / RUN_CYCLE_SECONDS
    pose = gait_pose(rig, run_gait(), phase)
    lead = wave(phase, 0.92)  # +1 when the right leg is furthest forward, -1 for the left.
    pump = wave(phase, 0.38)  # +1 when the right arm is furthest forward (opposite the leg).
    pose.update(
        # Up in the middle of each flight, down as each boot takes the weight.
        hips_z=-0.055 + 0.028 * wave(phase, 0.375, 2), hips_y=-0.03,
        hips_x=0.010 * wave(phase, 0.12),
        hips_pitch=8.0 + 1.5 * wave(phase, 0.08, 2),
        hips_yaw=6.0 * lead,  # The hip follows its leg forward...
        hips_roll=-3.0 * wave(phase, 0.70),
        spine_pitch=5.0, spine_yaw=-6.0 * lead,  # ...and the chest twists a little the other way.
        chest_pitch=4.0 - 1.5 * wave(phase, 0.12, 2), chest_yaw=-8.0 * lead,
        chest_roll=2.0 * wave(phase, 0.70),
        # The head cancels the twist and the lean so his eyes stay on the path.
        neck_pitch=-6.0, neck_yaw=4.0 * lead, head_pitch=-8.0 + 1.0 * wave(phase, 0.15, 2),
        head_yaw=4.0 * lead,
    )
    for side, arm in (("R", pump), ("L", -pump)):
        own = phase + (0.0 if side == "R" else 0.5)
        late = wave(own, 0.42)  # Forearm arrives after the upper arm.
        swing = max(0.0, (own % 1.0 - RUN_STANCE) / (1.0 - RUN_STANCE))
        pose.update({
            # The folded leg passes a little outside the planted one.
            "foot" + side + "_x": RUN_TRACK + 0.050 * sin(pi * swing) ** 2,
            "sh" + side + "_fwd": 7.0 * arm, "sh" + side + "_up": 1.0 + 2.0 * arm,
            "arm" + side + "_fwd": -3.0 + 47.0 * arm,  # Fist to the chest in front, to the hip behind.
            "arm" + side + "_out": 15.0 - 4.0 * arm,  # Elbows by the ribs, just clear of the belt.
            "arm" + side + "_twist": -4.0 + 14.0 * arm,  # The big fist passes just outside the hip behind.
            "elbow" + side: 92.0 + 8.0 * late,
            "hand" + side + "_flex": 4.0, "hand" + side + "_bend": 6.0 * late,
            "fist" + side: 0.96 + 0.04 * arm,  # Fists, clenched hardest at the top of the pump.
        })
    return pose


def walk_gait() -> Gait:
    return Gait(
        speed=WALK_SPEED, cycle=WALK_CYCLE_SECONDS, stance=WALK_STANCE,
        strike_y=0.31, strike_pitch=-22.0, flat_at=0.22, heel_off_at=0.6, toe_off_pitch=50.0,
        foot_x=-0.055,
        swing=[
            (0.30, -0.20, 0.14, 38.0),  # Heel lifts, knee leads.
            (0.60, 0.04, 0.09, 8.0),  # A slightly high cartoon step.
            (0.85, 0.29, 0.06, -22.0),  # Leg straightens, toe up for the heel strike.
        ],
    )


def walk_pose(rig: Rig, t: float) -> Pose:
    """A loose, bouncy stroll. Phase 0: right heel touches down."""
    phase = t / WALK_CYCLE_SECONDS
    pose = gait_pose(rig, walk_gait(), phase)
    lead = wave(phase, 0.95)  # +1 with the right leg forward.
    swing = wave(phase, 0.50)  # +1 with the right arm forward (as the left leg leads).
    pose.update(
        # Lowest with both boots down, highest passing over the planted leg.
        hips_z=-0.022 + 0.018 * wave(phase, 0.30, 2), hips_y=-0.01,
        hips_x=0.022 * wave(phase, 0.28),  # Weight shifts over the planted boot.
        hips_pitch=4.0 + 1.5 * wave(phase, 0.05, 2), hips_yaw=5.0 * lead,
        hips_roll=-4.0 * wave(phase, 0.30),  # Hip drops on the side of the swinging leg.
        spine_pitch=3.0, spine_yaw=-5.0 * lead, spine_roll=2.5 * wave(phase, 0.30),
        chest_pitch=2.0 - 1.5 * wave(phase, 0.10, 2), chest_yaw=-6.0 * lead, chest_roll=2.5 * wave(phase, 0.30),
        neck_pitch=-3.0, neck_yaw=4.0 * lead, head_yaw=4.0 * lead,
        head_pitch=-2.0 + 2.0 * wave(phase, 0.12, 2), head_roll=-2.0 * wave(phase, 0.36),
    )
    for side, arm in (("R", swing), ("L", -swing)):
        late = wave(phase + (0.0 if side == "R" else 0.5), 0.56)
        pose.update({
            "sh" + side + "_fwd": 5.0 * arm, "sh" + side + "_up": 2.0,
            "arm" + side + "_fwd": 2.0 + 26.0 * arm, "arm" + side + "_out": 19.0,
            "arm" + side + "_twist": 4.0 + 4.0 * arm,
            "elbow" + side: 26.0 + 14.0 * late,
            "hand" + side + "_flex": 14.0, "hand" + side + "_bend": 6.0 + 8.0 * late,
            # Open and loose: the fingers trail open on the swing forward and curl on the way back.
            "fist" + side: HAND_OPEN + 0.02 - 0.05 * late,
        })
    return pose


def on_toes(rig: Rig, pose: Pose) -> Pose:
    """Rolls each boot up onto its toes by its foot_pitch: the heel lifts while the toe piece
    stays flat on the ground exactly where it was. Poses with flat feet pass through unchanged,
    so this can be applied to every frame of a clip that blends between flat and tiptoe."""
    out = dict(pose)
    up = rig.ankle_height - rig.toe_joint_height
    for side, _sign in SIDES:
        pitch = max(0.0, channel(pose, "foot" + side + "_pitch"))
        if pitch == 0.0:
            continue
        c, s = cos(radians(pitch)), sin(radians(pitch))
        yaw = radians(channel(pose, "foot" + side + "_yaw"))
        ahead = rig.ball_ahead * (1 - c) + up * s  # The ankle moves forward over the toes...
        out["foot" + side + "_y"] = channel(pose, "foot" + side + "_y") + ahead * cos(yaw)
        out["foot" + side + "_x"] = channel(pose, "foot" + side + "_x") + ahead * sin(yaw)
        out["foot" + side + "_z"] = channel(pose, "foot" + side + "_z") + rig.ball_ahead * s + up * (c - 1)  # ...and up.
        out["toe" + side] = pitch
    return out


def jump_start_poses(rig: Rig, idle: Pose) -> list:
    """Anticipation then launch: a 4-frame crouch with the arms thrown back, then a 4-frame
    stretch up onto the toes with the arms swinging up. The game is already moving him up."""
    crouch = blend(idle, dict(
        hips_z=-0.26, hips_y=-0.05, hips_x=0.0, hips_pitch=26.0, hips_yaw=0.0, hips_roll=0.0,
        spine_pitch=12.0, spine_roll=0.0, spine_yaw=0.0, chest_pitch=10.0, chest_roll=0.0, chest_yaw=0.0,
        neck_pitch=-14.0, head_pitch=-16.0,
        footR_y=0.03, footL_y=0.0, footR_yaw=14.0, footL_yaw=10.0, kneeR_out=16.0, kneeL_out=16.0,
        # Hands stay open; the fingers curl a little as the arms are thrown back.
        **both(arm_fwd=-58.0, arm_out=24.0, arm_twist=10.0, elbow=28.0, sh_up=6.0, hand_flex=10.0, fist=-0.03),
    ), 1.0)
    launch = dict(
        hips_z=0.035, hips_y=0.04, hips_pitch=-4.0,
        spine_pitch=-5.0, chest_pitch=-8.0, neck_pitch=-4.0, head_pitch=-8.0,
        footR_y=0.0, footL_y=-0.02, footR_yaw=8.0, footL_yaw=8.0,
        # The arms swing up toward where JumpRise holds them: left high, right lower and bent.
        armL_fwd=122.0, armL_out=40.0, armL_twist=0.0, elbowL=28.0, shL_up=16.0,
        armR_fwd=34.0, armR_out=50.0, armR_twist=-12.0, elbowR=62.0, shR_up=8.0,
        **both(hand_flex=10.0, foot_pitch=JUMP_START_HEEL_LIFT, fist=-0.12),  # Fingers fling straight.
    )
    return [
        (0.0, idle, smooth),
        (JUMP_START_CROUCH_AT, crouch, lambda x: ease_out(x, 2.0)),
        (JUMP_START_SECONDS, launch, lambda x: ease_in(x, 1.7)),
    ]


def jump_rise_pose(t: float) -> Pose:
    """Going up: a running leap held in the air. The right knee drives up, the left leg trails
    with a pointed toe, the left arm (opposite the knee) reaches up and out and the right arm
    is pulled back with a bent elbow. Nothing holds still: the legs scissor, the arms pump and
    the chest twists against the hips once per loop, like one slow stride in mid-air."""
    phase = t / JUMP_RISE_SECONDS
    kick = wave(phase)  # +1 = right knee at its highest.
    twist = wave(phase, 0.08)  # The torso follows the knee a beat later.
    return dict(
        hips_z=0.05 + 0.02 * wave(phase, 0.1), hips_y=-0.02,
        hips_pitch=2.0 + 4.0 * kick, hips_yaw=-9.0 - 6.0 * twist, hips_roll=-4.0 - 3.0 * twist,
        spine_pitch=-5.0 - 2.0 * twist, spine_yaw=5.0 + 4.0 * twist, spine_roll=3.0 + 2.0 * twist,
        chest_pitch=-8.0 - 3.0 * wave(phase, 0.15), chest_yaw=8.0 + 6.0 * twist, chest_roll=4.0 + 2.0 * twist,
        neck_pitch=-2.0, neck_yaw=-4.0 * twist, head_pitch=-8.0 + 4.0 * wave(phase, 0.3), head_yaw=-4.0 * twist,
        head_roll=-3.0 * wave(phase, 0.2),
        thighR_fwd=76.0 + 12.0 * kick, thighR_out=8.0, kneeR=98.0 + 16.0 * wave(phase, 0.12),
        footR_pitch=18.0 + 10.0 * wave(phase, 0.3),
        thighL_fwd=-20.0 - 10.0 * kick, thighL_out=7.0, kneeL=22.0 + 14.0 * wave(phase, 0.6),
        footL_pitch=38.0 + 6.0 * wave(phase, 0.75),
        # Left arm: up, forward and out on a diagonal, so it never hides the head.
        shL_up=20.0 + 4.0 * kick, shL_fwd=8.0,
        armL_fwd=118.0 + 14.0 * wave(phase, 0.05), armL_out=52.0 + 8.0 * wave(phase, 0.3), armL_twist=0.0,
        elbowL=26.0 + 14.0 * wave(phase, 0.55), handL_flex=6.0 + 10.0 * wave(phase, 0.7),
        fistL=-0.10 + 0.03 * wave(phase, 0.8),  # The reaching hand is spread wide open.
        # Right arm: elbow back and out, fist up by the chest, clear of the raised thigh.
        shR_up=8.0, shR_fwd=-10.0,
        armR_fwd=-42.0 - 10.0 * wave(phase, 0.05), armR_out=68.0 + 6.0 * wave(phase, 0.55), armR_twist=-20.0,
        elbowR=116.0 + 14.0 * wave(phase, 0.15), handR_flex=14.0,
        fistR=-0.04 + 0.04 * wave(phase, 0.3),  # The pulled-back hand is open but looser.
    )


def tuck_shape(rig: Rig) -> Pose:
    """The ball from the design sheet: spine curled, knees to the chest, hands on the shins."""
    shape = dict(
        # The pelvis rolls back and the spine curls forward over the knees.
        hips_pitch=-20.0, spine_pitch=42.0, chest_pitch=44.0, neck_pitch=28.0, head_pitch=26.0,
        **both(
            # thigh_twist swings the shins apart so the big boots sit side by side.
            thigh_fwd=130.0, thigh_out=13.0, thigh_twist=-16.0, knee=TUCK_KNEE, foot_pitch=-25.0,
            sh_fwd=24.0, sh_up=6.0,
            grip=1.0,  # Fingers and thumb half closed around the shin.
        ),
    )
    # The arms and wrists are solved so each palm lies on its shin wherever the legs above
    # put it, and stays there: the whole shape then spins as one piece.
    return grip_shins(rig, shape, "fk")


GRIP_CHANNELS = ("arm_fwd", "arm_out", "arm_twist", "elbow", "hand_twist", "hand_flex", "hand_bend")
GRIP_START = (20.0, 10.0, -60.0, 105.0, -40.0, 0.0, 10.0)
GRIP_LOW = (-60.0, -20.0, -90.0, 5.0, -80.0, -50.0, -30.0)
GRIP_HIGH = (150.0, 120.0, 90.0, 150.0, 80.0, 60.0, 30.0)


def grip_shins(rig: Rig, pose: Pose, legs: str) -> Pose:
    """Returns `pose` with the arm and wrist channels changed so each palm lies flat on its
    shin, fingers wrapping across the front of it.

    The target is the middle of the palm (not the wrist): TUCK_GRIP_ALONG_SHIN of the way from
    knee to ankle, TUCK_GRIP_RADIUS out from the shin bone, TUCK_GRIP_AROUND degrees round from
    the shin's outer side toward its front. The palm faces the bone and the fingers point round
    the shin. Solved on the right side; the left arm mirrors it.
    """
    import numpy as np

    pose = dict(pose)
    # The palm in the rest pose, measured from the wrist: its middle, the way the fingers
    # point, and the way the palm faces (rig.py rolls the finger bones so their Z faces the palm).
    wrist, knuckles = rig.head["HandR"], rig.head["Fingers1R"]
    fingers_rest = (knuckles - wrist).normalized()
    facing_rest = rig.rest["Fingers1R"] @ Z_AXIS
    facing_rest = (facing_rest - fingers_rest * facing_rest.dot(fingers_rest)).normalized()
    middle_rest = (knuckles - wrist) * 0.5
    names = ["%sR_%s" % tuple(key.split("_")) if "_" in key else key + "R" for key in GRIP_CHANNELS]

    def miss(values: list) -> list:
        trial = dict(pose, **dict(zip(names, values)))
        rots, hips_pos = solve_pose(rig, trial, legs)
        world, position = forward_kinematics(rig, rots, hips_pos)
        knee, ankle, hip = position["ShinR"], position["FootR"], position["ThighR"]
        along = (ankle - knee).normalized()
        front = knee.lerp(ankle, 0.5) - hip  # The thigh is folded behind the shin.
        front = (front - along * front.dot(along)).normalized()
        outer = front.cross(along)
        if outer.x < 0.0:
            outer.negate()
        around = radians(TUCK_GRIP_AROUND)
        out = outer * cos(around) + front * sin(around)
        wrap = front * cos(around) - outer * sin(around)
        hand = world["HandR"]
        place = position["HandR"] + hand @ middle_rest - (knee.lerp(ankle, TUCK_GRIP_ALONG_SHIN) + out * TUCK_GRIP_RADIUS)
        facing = hand @ facing_rest + out
        pointing = hand @ fingers_rest - wrap
        # Meters count 20 times a unit of direction; the last terms prefer a relaxed wrist.
        return ([20.0 * x for x in place] + list(facing) + list(pointing)
            + [0.002 * values[4], 0.004 * values[5], 0.006 * values[6]])

    values = list(GRIP_START)
    damping = 1e-3
    error = np.array(miss(values))
    for _ in range(80):  # Damped least squares: nudge each angle, see what moves, correct.
        columns = []
        for i in range(len(values)):
            nudged = list(values)
            nudged[i] += 0.5
            columns.append((np.array(miss(nudged)) - error) / 0.5)
        jacobian = np.array(columns).T
        change = np.linalg.solve(jacobian.T @ jacobian + damping * np.eye(len(values)), jacobian.T @ error)
        scale = min(1.0, 20.0 / max(1e-9, float(np.abs(change).max())))
        trial = [min(high, max(low, v - x * scale)) for v, x, low, high in zip(values, change, GRIP_LOW, GRIP_HIGH)]
        trial_error = np.array(miss(trial))
        if trial_error @ trial_error < error @ error:
            moved = max(abs(a - b) for a, b in zip(trial, values))
            values, error, damping = trial, trial_error, max(damping * 0.5, 1e-6)
            if moved < 1e-3:
                break
        else:
            damping *= 4.0
    for key, value in zip(GRIP_CHANNELS, values):
        pose.update(both(**{key: value}))
    return pose


def fall_pose(t: float) -> Pose:
    """Dropping: legs dangle and pedal a little, arms up and out, wobbling for balance."""
    phase = t / FALL_SECONDS
    pedal = wave(phase)
    return dict(
        hips_z=0.09, hips_pitch=-2.0 + 1.5 * wave(phase, 0.2), hips_roll=2.0 * wave(phase, 0.25),
        spine_pitch=5.0, chest_pitch=3.0, chest_roll=-2.5 * wave(phase, 0.3),
        neck_pitch=6.0, head_pitch=12.0,  # Looking down at where he will land.
        thighR_fwd=40.0 + 7.0 * pedal, thighR_out=13.0, kneeR=42.0 - 9.0 * wave(phase, 0.15), footR_pitch=32.0,
        thighL_fwd=14.0 - 7.0 * pedal, thighL_out=15.0, kneeL=30.0 + 9.0 * wave(phase, 0.15), footL_pitch=38.0,
        shR_up=16.0, shL_up=16.0,
        armR_out=106.0 + 9.0 * wave(phase, 0.1), armR_fwd=22.0 + 6.0 * wave(phase, 0.35), armR_twist=-20.0,
        elbowR=36.0 + 10.0 * wave(phase, 0.3),
        armL_out=100.0 - 9.0 * wave(phase, 0.1), armL_fwd=16.0 - 6.0 * wave(phase, 0.35), armL_twist=-20.0,
        elbowL=30.0 - 10.0 * wave(phase, 0.3),
        handR_flex=-12.0 + 8.0 * wave(phase, 0.5, 2), handL_flex=-12.0 + 8.0 * wave(phase, 0.0, 2),
        # Open hands, fingers spreading and easing as he paddles the air for balance.
        fistR=-0.08 + 0.04 * wave(phase, 0.6, 2), fistL=-0.08 + 0.04 * wave(phase, 0.1, 2),
    )


def land_poses(idle: Pose) -> list:
    """Boots hit, he squashes deep with the hands sweeping low, then springs up past the idle
    height and settles. The boots are already where Idle wants them, so they never slide."""
    feet = {key: value for key, value in idle.items() if key.startswith(("foot", "toe"))}
    touch = dict(
        feet, hips_z=-0.11, hips_y=0.0, hips_pitch=8.0, spine_pitch=4.0, chest_pitch=2.0, head_pitch=12.0,
        kneeR_out=10.0, kneeL_out=10.0,
        **both(foot_pitch=LAND_TOUCH_HEEL_LIFT),  # The toes touch first; the heels slap down.
        **both(arm_out=103.0, arm_fwd=19.0, arm_twist=-20.0, elbow=34.0, sh_up=14.0, fist=-0.08),
    )
    squash = dict(
        feet, hips_z=-0.42, hips_y=-0.10, hips_pitch=32.0, spine_pitch=14.0, chest_pitch=12.0,
        neck_pitch=-16.0, head_pitch=-20.0,
        kneeR_out=44.0, kneeL_out=44.0,  # Knees wide, so the chest can drop between them.
        **both(arm_out=62.0, arm_fwd=30.0, arm_twist=0.0, elbow=12.0, sh_up=-4.0, sh_fwd=10.0, hand_flex=-10.0,
            fist=-0.12),  # Fingers splayed flat as the hands sweep low.
    )
    # Follow-through: the body has stopped, the arms carry on back past the hips.
    absorb = dict(
        squash, hips_z=-0.38, hips_pitch=29.0, head_pitch=-14.0,
        **both(arm_out=42.0, arm_fwd=-38.0, arm_twist=10.0, elbow=22.0, sh_up=0.0, sh_fwd=-6.0, hand_flex=10.0,
            fist=-0.03),  # They curl as the arms carry on back.
    )
    spring = add(idle, hips_z=0.02, hips_pitch=-3.0, chest_pitch=-4.0, head_pitch=-3.0,
        armR_out=7.0, armL_out=7.0, elbowR=10.0, elbowL=10.0, shR_up=5.0, shL_up=5.0)
    return [
        (0.0, touch, smooth),
        (LAND_SQUASH_AT, squash, lambda x: ease_out(x, 2.2)),  # The hit: fast in, soft stop.
        (0.115, absorb, smooth),
        (LAND_OVERSHOOT_AT, spring, smooth),
        (LAND_SECONDS, idle, smooth),
    ]


def throw_poses(idle: Pose) -> list:
    """Rayman's punch: twist away and cock the right fist back, snap the whole right side
    forward in 3 frames, hold the line so it reads, then relax into Idle."""
    windup = add(idle,
        hips_yaw=-10.0, hips_z=-0.06, hips_y=-0.05, hips_pitch=-3.0,
        spine_yaw=-14.0, spine_pitch=-4.0, chest_yaw=-22.0, chest_pitch=-4.0, chest_roll=6.0,
        neck_yaw=16.0, head_yaw=22.0)
    windup.update(
        # Elbow high and out, fist by the ear: it shows above the shoulder from behind.
        shR_fwd=-16.0, shR_up=14.0, armR_fwd=-30.0, armR_out=78.0, armR_twist=-40.0, elbowR=128.0,
        handR_flex=0.0, handR_bend=0.0,
        shL_fwd=12.0, armL_fwd=58.0, armL_out=24.0, armL_twist=30.0, elbowL=58.0,
        fistR=1.0, fistL=1.0)  # Both fists are closed by the time the punch is cocked.
    hit = add(idle,
        hips_yaw=16.0, hips_z=-0.07, hips_y=0.09, hips_pitch=12.0,
        spine_yaw=12.0, spine_pitch=7.0, chest_yaw=18.0, chest_pitch=8.0, chest_roll=-5.0,
        neck_yaw=-12.0, head_yaw=-18.0, neck_pitch=-10.0, head_pitch=-10.0)
    hit.update(
        # arm_out cancels the body twist so the fist flies straight ahead.
        shR_fwd=24.0, shR_up=6.0, armR_fwd=90.0, armR_out=42.0, armR_twist=0.0, elbowR=0.0,
        handR_flex=0.0, handR_bend=0.0,
        # The left arm whips back and out as a counterweight, which reads from behind.
        shL_fwd=-14.0, armL_fwd=-52.0, armL_out=48.0, armL_twist=-10.0, elbowL=58.0,
        fistR=1.0, fistL=1.0)
    hold = blend(hit, idle, 0.1)
    hold.update(armR_fwd=88.0, elbowR=3.0, fistR=1.0, fistL=1.0)  # Still fists; they open on the way to Idle.
    return [
        (0.0, idle, smooth),
        (THROW_WINDUP_AT, windup, lambda x: ease_out(x, 2.5)),
        (THROW_HIT_AT, hit, lambda x: ease_in(x, 1.5)),
        (THROW_HOLD_UNTIL, hold, smooth),
        (THROW_SECONDS, idle, smooth),
    ]


def build_clips(rig: Rig) -> list:
    idle = idle_pose(0.0)  # Land and Throw end on exactly this pose.

    # The tuck spins around the middle of the ball, found from where the curled-up joints are.
    shape = tuck_shape(rig)
    rots, hips_pos = solve_pose(rig, shape, "fk")
    world, position = forward_kinematics(rig, rots, hips_pos)
    points = [position[name] for name in rig.order if name != "Root"]
    points += [position[name] + world[name] @ (rig.tail[name] - rig.head[name]) for name in ("Head", "ToeR", "HandR")]
    center_y = (min(p.y for p in points) + max(p.y for p in points)) / 2
    center_z = (min(p.z for p in points) + max(p.z for p in points)) / 2
    shape.update(hips_y=-center_y, hips_z=TUCK_CENTER_HEIGHT - center_z, flip_y=0.0, flip_z=TUCK_CENTER_HEIGHT)

    def tuck_pose(t: float) -> Pose:
        return dict(shape, flip=360.0 * t / TUCK_SECONDS)

    jump_start = jump_start_poses(rig, idle)
    land = land_poses(idle)
    throw = throw_poses(idle)
    return [
        # A light breeze from his front right keeps the hair and wrap ends alive while he stands.
        Clip("Idle", IDLE_SECONDS, True, "ik", idle_pose, wind=Vector((-0.5, -0.9, 0.0)), gust=0.6),
        Clip("Run", RUN_CYCLE_SECONDS, True, "ik", lambda t: run_pose(rig, t),
            wind=Vector((0.0, -RUN_SPEED, 0.0)), gust=0.25),
        Clip("Walk", WALK_CYCLE_SECONDS, True, "ik", lambda t: walk_pose(rig, t),
            wind=Vector((0.0, -WALK_SPEED, 0.0)), gust=0.15),
        Clip("JumpStart", JUMP_START_SECONDS, False, "ik",
            # The arm swing leads the jump: the arms run slightly ahead of the body.
            lambda t: on_toes(rig, sequence(t, jump_start, {"arm": -0.012, "elbow": -0.012}, JUMP_START_SECONDS)),
            wind=Vector((0.0, 0.0, -3.0))),
        # He is moving up and forward, so the air comes down and back at him.
        Clip("JumpRise", JUMP_RISE_SECONDS, True, "fk", jump_rise_pose,
            wind=Vector((0.0, -3.0, -5.0)), gust=0.6),
        # The spin would fling the back flap straight out; keep it near the ball.
        Clip("Tuck", TUCK_SECONDS, True, "fk", tuck_pose, flap_lift=28.0),
        Clip("Fall", FALL_SECONDS, True, "fk", fall_pose, wind=Vector((0.0, 0.0, FALL_WIND)), gust=1.4),
        Clip("Land", LAND_SECONDS, False, "ik",
            lambda t: on_toes(rig, sequence(t, land, {"arm": 0.025, "elbow": 0.035, "head": 0.02, "neck": 0.015}, LAND_SECONDS)),
            wind_before=Vector((0.0, 0.0, FALL_WIND)), ends_on_idle=True, flap_lift=36.0),
        Clip("Throw", THROW_SECONDS, False, "ik",
            lambda t: sequence(t, throw, {"armL": 0.02, "elbowL": 0.03, "head": 0.015}, THROW_SECONDS),
            ends_on_idle=True),
    ]


# ----------------------------------------------------------------------------------------------
# 6. Secondary motion: hair, tunic flaps and wrap ends
# ----------------------------------------------------------------------------------------------


@dataclass
class Spring:
    """How one loose part behaves. Its tip is a small weight on a stick hinged to the body."""

    stiffness: float  # Pull back toward its modelled shape. Higher = stiffer, faster wobble.
    drag: float  # How strongly moving air (or moving through air) carries it along.
    gravity: float  # 1 = hangs like cloth, 0 = holds itself up like gelled hair.
    damping: float  # How fast the wobble dies out.
    limit: float  # Most it may bend away from its modelled shape, degrees.
    # Cloth pulls taut at its seam: bent this many degrees, the pull back is twice the plain
    # spring's, and it keeps growing. Leave it large for parts that swing freely.
    taut: float = 1000.0
    # A soft end stop: the bend that is keyed eases toward this many degrees and never passes
    # it, however hard the part is thrown about. 0 = no soft stop, only `limit`.
    swing: float = 0.0


SPRINGS = {
    "Hair": Spring(stiffness=260.0, drag=2.2, gravity=0.15, damping=7.0, limit=32.0),
    "FlapFront": Spring(stiffness=14.0, drag=2.2, gravity=1.0, damping=4.0, limit=160.0, taut=34.0),
    "FlapBack": Spring(stiffness=14.0, drag=2.2, gravity=1.0, damping=4.0, limit=160.0, taut=34.0),
}
# The wrap ends are short stiff wedges of cloth: they lag behind the wrist and wobble, but
# swing no more than WRAP_TAIL_SWING degrees from where they are modelled.
WRAP_TAIL_SWING = 25.0
WRAP_TAIL_SPRING = Spring(stiffness=800.0, drag=2.0, gravity=0.15, damping=6.0, limit=60.0, taut=25.0, swing=WRAP_TAIL_SWING)


def secondary_springs(rig: Rig) -> dict:
    """The loose bones this rig really has, each with its spring. A tail whose parent is
    another tail is simulated as if that parent stood still, which is fine for small swings."""
    springs = {name: SPRINGS[name] for name in SECONDARY_BONES if name in rig.rest}
    springs.update({name: WRAP_TAIL_SPRING for name in rig.order if name.startswith(WRAP_TAIL_PREFIX)})
    return springs


SUBSTEPS = 6
FLUTTERS_PER_SECOND = 3.5  # How fast gusty air makes cloth flap.
WARM_UP_SECONDS = 5.0  # Loops are simulated this long before recording, so they have settled.
GRAVITY = 9.81
# The tunic flaps are cloth lying on the trousers. Wind and momentum alone never lift one
# past Clip.flap_lift degrees from hanging, so the skirt never stands out flat. A raised thigh
# can carry a flap higher, but then the flap lies on the thigh (see flap_drape).
FLAP_THIGH_RADIUS = 0.10  # Meters from the middle of the thigh to the cloth lying on it.


def flap_drape(rig: Rig, world: dict, front: bool) -> float:
    """The lowest angle (degrees up from hanging straight down, in the hips' own frame) at
    which a flap's tip still lies on top of the thighs instead of inside them."""
    name = "FlapFront" if front else "FlapBack"
    sign = 1.0 if front else -1.0
    to_hips = world["Hips"].inverted()
    lowest = -90.0
    for side, _sign in SIDES:
        thigh = to_hips @ (world["Thigh" + side] @ rig.dir["Thigh" + side])
        angle = atan2(sign * thigh.y, -thigh.z)
        # Where the flap is sewn on, measured from the hip joint, across the thigh's surface.
        seam = rig.head[name] - rig.head["Thigh" + side]
        across = sign * seam.y * cos(angle) + seam.z * sin(angle)
        gap = (FLAP_THIGH_RADIUS - across) / rig.length[name]
        if gap > -1.0:
            lowest = max(lowest, degrees(angle + math.asin(min(gap, 1.0))))
    return lowest


def simulate_secondary(rig: Rig, clip: Clip, frames: list, idle_start: dict | None) -> None:
    """Fills in the rotations of the secondary bones for every frame of a baked clip.

    `frames` is a list of (rotations, hips position), one per frame; a loop's last frame equals
    its first. Loops are run a few times first so the motion is already going round when it is
    recorded; one-shots start hanging at rest in their first pose.
    """
    count = len(frames) - 1
    dt = 1.0 / (FPS * SUBSTEPS)
    solved = [forward_kinematics(rig, rots, hips_pos) for rots, hips_pos in frames]
    # Whole flutters per loop, so the loop closes.
    flutter_cycles = max(1, round(clip.seconds * FLUTTERS_PER_SECOND))

    drape_cache: dict = {}

    def drape(solved_pose: tuple, front: bool) -> float:
        key = (id(solved_pose), front)
        if key not in drape_cache:
            drape_cache[key] = flap_drape(rig, solved_pose[0], front)
        return drape_cache[key]

    for index, (name, spring) in enumerate(secondary_springs(rig).items()):
        parent = rig.parent[name]
        length = rig.length[name]
        rest_dir = rig.dir[name]
        is_flap = name.startswith("Flap")
        front = name == "FlapFront"

        def wind_at(time: float, base: Vector) -> Vector:
            if clip.gust == 0.0 or base.length == 0.0:
                return base
            angle = 2.0 * pi * flutter_cycles * time / clip.seconds + index * 2.4
            side = base.cross(X_AXIS if abs(base.x) < 0.5 * base.length else Y_AXIS).normalized()
            return base * (1.0 + clip.gust * sin(angle)) + side * (0.6 * clip.gust * base.length * sin(2.0 * angle + index))

        def step(tip: Vector, previous: Vector, poses: list, f0: int, f1: int, part: float,
                time: float, wind: Vector) -> Vector:
            """One small time step: where the tip goes next."""
            (world0, position0), (world1, position1) = poses[f0], poses[f1]
            joint = position0[name].lerp(position1[name], part)
            carrier = world0[parent].slerp(world1[parent], part)
            home = carrier @ rest_dir
            # The tip keeps its own speed while the joint moves away under it: that is the lag.
            velocity = (tip - previous) / dt * math.exp(-spring.damping * dt)
            # The spring pulls the tip back toward its modelled shape, harder the further it is bent.
            now = (tip - joint).normalized()
            toward_home = home - now * home.dot(now)
            if toward_home.length > 1e-6:
                bent = now.angle(home)
                pull = spring.stiffness * length * bent * (1.0 + (degrees(bent) / spring.taut) ** 2)
                toward_home = toward_home.normalized() * pull
            push = (
                Vector((0.0, 0.0, -GRAVITY * spring.gravity))
                + (wind_at(time, wind) - velocity) * spring.drag
                + toward_home
            )
            direction = (tip + velocity * dt + push * dt * dt - joint).normalized()
            # Keep it within its cone around the modelled shape.
            angle = direction.angle(home)
            if degrees(angle) > spring.limit:
                direction = home.slerp(direction, radians(spring.limit) / angle)
            if is_flap:  # A raised thigh carries the flap that lies on it.
                hips = world0["Hips"].slerp(world1["Hips"], part)
                local = hips.inverted() @ direction
                needed = radians(lerp(drape(poses[f0], front), drape(poses[f1], front), part))
                sign = 1.0 if front else -1.0
                lift = atan2(sign * local.y, -local.z)
                wanted = min(max(lift, needed), max(needed, radians(clip.flap_lift)))
                if wanted != lift:
                    reach = sqrt(max(1.0 - local.x * local.x, 0.0))
                    local = Vector((local.x, sign * reach * sin(wanted), -reach * cos(wanted)))
                    direction = hips @ local
            return joint + direction * length

        def run(poses: list, frame_count: int, tip: Vector, previous: Vector, wind: Vector,
                record: list | None) -> tuple:
            """Simulates `frame_count` frames over `poses` (wrapping round), optionally
            recording the tip's direction at each frame."""
            span = len(poses) - 1
            for f in range(frame_count):
                f0 = f % span
                if record is not None:
                    record.append((tip - poses[f0][1][name]).normalized())
                for sub in range(SUBSTEPS):
                    moved = step(tip, previous, poses, f0, f0 + 1, (sub + 1) / SUBSTEPS,
                        (f + sub / SUBSTEPS) / FPS, wind)
                    previous, tip = tip, moved
            if record is not None:
                record.append((tip - poses[(frame_count - 1) % span + 1][1][name]).normalized())
            return tip, previous

        world, position = solved[0]
        tip = position[name] + world[parent] @ rest_dir * length
        directions: list = []
        if clip.loop:
            warm_up = max(3, math.ceil(WARM_UP_SECONDS / clip.seconds))
            tip, previous = run(solved, warm_up * count, tip, tip.copy(), clip.wind, None)
            run(solved, count, tip, previous, clip.wind, directions)
            # Close the last small gap so the final frame is exactly the first.
            gap = directions[0] - directions[count]
            directions = [(d + gap * (f / count)).normalized() for f, d in enumerate(directions)]
        else:
            # Let it come to rest in the first pose (in the air from before the clip, if any).
            before = clip.wind_before if clip.wind_before is not None else Vector()
            tip, previous = run([solved[0], solved[0]], int(0.8 * FPS), tip, tip.copy(), before, None)
            run(solved, count, tip, previous, clip.wind, directions)

        for f, direction in enumerate(directions):
            carrier = solved[f][0][parent]
            home = carrier @ rest_dir
            bent = home.angle(direction)
            if spring.swing and bent > 1e-6:
                stop = radians(spring.swing)
                direction = home.slerp(direction, stop * math.tanh(bent / stop) / bent)
            swing = home.rotation_difference(direction)
            local = carrier.inverted() @ swing @ carrier
            if clip.ends_on_idle and idle_start is not None:
                local = local.slerp(idle_start[name], smooth((f / count - 0.5) / 0.5))
            frames[f][0][name] = local


# ----------------------------------------------------------------------------------------------
# 7. Baking into Blender Actions
# ----------------------------------------------------------------------------------------------

LAST_REPORT: dict = {}  # clip name -> notes from the last add_animations call, for checking.


def sample_clip(rig: Rig, clip: Clip, idle_start: dict | None, adjust_pose: Callable | None, bake_secondary: bool) -> list:
    """The clip as a list of (rotations, hips position), one per frame."""
    count = round(clip.seconds * FPS)
    frames = []
    for f in range(count + 1):
        time = 0.0 if (clip.loop and f == count) else f / FPS
        pose = clip.pose_at(time)
        if adjust_pose:
            pose = adjust_pose(clip.name, pose, time)
        frames.append(solve_pose(rig, pose, clip.legs))
    if bake_secondary:
        simulate_secondary(rig, clip, frames, idle_start)
    if clip.loop:
        frames[count] = ({name: q.copy() for name, q in frames[0][0].items()}, frames[0][1].copy())
    if clip.ends_on_idle and idle_start is not None:
        frames[count] = ({name: q.copy() for name, q in idle_start.items()}, frames[count][1])
    return frames


def write_action(armature, rig: Rig, clip: Clip, frames: list):
    """Writes one clip as an Action with a key on every frame for every bone."""
    action = bpy.data.actions.new(clip.name)
    action.use_fake_user = True
    armature.animation_data.action = action

    def write(path: str, group: str, columns: list) -> None:
        for axis, values in enumerate(columns):
            curve = action.fcurves.new(path, index=axis, action_group=group)
            curve.keyframe_points.add(len(values))
            flat = [x for f, value in enumerate(values) for x in (float(f), value)]
            curve.keyframe_points.foreach_set("co", flat)
            for point in curve.keyframe_points:
                point.interpolation = "LINEAR"
            curve.update()

    for name in rig.order:
        rest = rig.rest[name]
        previous = None
        keys = []
        for rots, _hips_pos in frames:
            # From character axes to the bone's own axes.
            q = rest.inverted() @ rots[name] @ rest
            # q and -q are the same rotation; keep neighbours on the same side so nothing that
            # interpolates the raw numbers takes the long way round.
            if previous is not None and q.dot(previous) < 0.0:
                q.negate()
            previous = q
            keys.append(q)
        if clip.loop:
            keys[-1] = keys[0].copy()  # Identical numbers, even after a full somersault.
        base = 'pose.bones["%s"].' % name
        write(base + "rotation_quaternion", name, [[q[i] for q in keys] for i in range(4)])
        if name in ("Root", "Hips"):
            if name == "Hips":
                moves = [rest.inverted() @ (hips_pos - rig.head["Hips"]) for _rots, hips_pos in frames]
            else:
                moves = [Vector() for _ in frames]  # In place: the game moves the character.
            write(base + "location", name, [[v[i] for v in moves] for i in range(3)])
    action.frame_range  # noqa: B018 (forces Blender to refresh the range)
    return action


def add_animations(armature, adjust_pose: Callable | None = None, extra_clips=(), *, bake_secondary=True) -> list:
    """Creates one Action per clip on `armature` and returns them.

    Each action also gets its own NLA track, which is how the glTF exporter finds every clip
    when export_animation_mode="ACTIONS". The scene frame rate is set to FPS, because the
    exporter turns frame numbers into seconds with it.
    """
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.render.fps_base = 1.0
    rig = Rig(armature)
    DEFAULTS.clear()
    DEFAULTS.update(armR_out=rig.arm_rest_out, armL_out=rig.arm_rest_out)
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
    if armature.animation_data is None:
        armature.animation_data_create()

    actions = []
    idle_start = None
    longest = 1
    LAST_REPORT.clear()
    for clip in [*build_clips(rig), *extra_clips]:
        STRETCH[0] = 0.0
        ANKLE_CLAMPED[0] = 0.0
        frames = sample_clip(rig, clip, idle_start, adjust_pose, bake_secondary)
        if clip.name == "Idle":
            idle_start = {name: q.copy() for name, q in frames[0][0].items()}
        old = bpy.data.actions.get(clip.name)
        if old is not None:
            bpy.data.actions.remove(old)
        action = write_action(armature, rig, clip, frames)
        actions.append(action)
        longest = max(longest, len(frames) - 1)
        LAST_REPORT[clip.name] = {"frames": len(frames) - 1, "seconds": clip.seconds, "loop": clip.loop,
            "leg_out_of_reach_m": STRETCH[0], "ankle_clamped_deg": ANKLE_CLAMPED[0]}
        if STRETCH[0] > 1e-4:
            print("animations: %s asks a leg to reach %.3f m too far" % (clip.name, STRETCH[0]))

    # One NLA track per action; nothing left as the active action, so the armature rests in
    # its A-pose and the exporter writes each clip exactly once.
    data = armature.animation_data
    data.action = None
    for track in list(data.nla_tracks):
        if track.name in {action.name for action in actions}:
            data.nla_tracks.remove(track)
    for action in actions:
        track = data.nla_tracks.new()
        track.name = action.name
        strip = track.strips.new(action.name, 0, action)
        strip.name = action.name
        if hasattr(strip, "action_slot") and strip.action_slot is None and len(action.slots):
            strip.action_slot = action.slots[0]
        track.mute = True  # Keeps the A-pose in the viewport; the exporter still reads the strip.
    for bone in armature.pose.bones:
        bone.location = (0.0, 0.0, 0.0)
        bone.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
    scene.frame_start = 0
    scene.frame_end = longest
    return actions
