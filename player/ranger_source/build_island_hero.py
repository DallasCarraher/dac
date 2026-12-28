"""Rebuild the playable island hero from the four textured Meshy parts.

    uv run --python 3.11 --with bpy==4.5.3 python player/ranger_source/build_island_hero.py

The six pieces share the ranger's animation rig. Blender axes: Z up, Y forward.
"""

import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import animations
import rig

SOURCE = HERE.parents[1] / 'concept_art/player/island_hero/curiosity'


def ramp(value, start, end):
    return min(1.0, max(0.0, (value - start) / (end - start)))


def fit(part, point, side):
    # Meshy faces -Y. Work in meters and bind by position, not by vertex index,
    # so the UV seams get identical weights on both sides.
    x, y, z = point
    if part == 'head':
        hair = ramp(z, .29, .76) * ramp(y, -.67, .12)
        return (-x * .405, -y * .38, 1.48 + z * .405), {'Head': 1 - hair, 'Hair': hair}
    if part == 'torso':
        # One rigid shell keeps the spiral round, even during a somersault.
        return (.026 - x * .28, -y * .275, .827 + z * .317), {'Spine': 1}
    if part == 'right_foot':
        toe = ramp(-y, .16, .61)
        return (.19 - x * .212, .075 - y * .223, .152 + z * .23), {'Foot' + side: 1 - toe, 'Toe' + side: toe}

    # Match the spread hand to the shared knuckle hinges. The thumb is the
    # short digit on the positive X side of the source image.
    down = .067 - z * .19
    across = (x - .15 + z * .26) * .17
    position = rig.in_hand(down / rig.HAND_SCALE, -y * .11, across / rig.HAND_SCALE)
    thumb = ramp(across, .04, .085) * ramp(z, -.62, -.35)
    tip = ramp(across, .09, .14)
    first = ramp(down, .095, .15)
    second = ramp(down, .16, .21)
    third = ramp(down, .212, .245)
    return position, {
        'Hand' + side: (1 - thumb) * (1 - first),
        'Thumb1' + side: thumb * (1 - tip), 'Thumb2' + side: thumb * tip,
        'Fingers1' + side: (1 - thumb) * (first - second),
        'Fingers2' + side: (1 - thumb) * (second - third),
        'Fingers3' + side: (1 - thumb) * third,
    }


GLIDE_SECONDS = 1.4


def glide_pose(time):
    # A slow pendulum under the sail, with one heel leading and one toe trailing.
    sway = animations.wave(time / GLIDE_SECONDS)
    return dict(hips_z=.055, hips_roll=4 * sway, spine_roll=-3 * sway, head_pitch=6,
                thighR_fwd=48 + 6 * sway, thighR_out=10, kneeR=27, footR_pitch=-9,
                thighL_fwd=8 - 5 * sway, thighL_out=9, kneeL=35, footL_pitch=25,
                **animations.both(arm_out=125, elbow=15, fist=.55))


def hero_pose(clip, pose, time):
    pose = pose.copy()
    if clip == 'Idle':
        phase = time / animations.IDLE_SECONDS
        # The hands follow the breath a little late. The planted feet stay still.
        pose['hips_z'] += .032 * animations.wave(phase, .25)
        pose['head_roll'] += 3 * animations.wave(phase, .46)
        pose['head_pitch'] += 3 * animations.wave(phase, .34)
        for side in 'RL':
            pose['arm' + side + '_out'] += 4 * animations.wave(phase, .35)
            pose['elbow' + side] += 6 * animations.wave(phase, .42)
    if clip in ('Idle', 'Walk', 'Land', 'JumpStart', 'Throw'):
        # Rest palms inward, with a soft curl and space beside the hem.
        for side in 'RL':
            relaxed = 1 - ramp(pose.get('fist' + side, 0), 0, 1)
            pose['hand' + side + '_twist'] = 22 * relaxed
            pose['hand' + side + '_flex'] = pose.get('hand' + side + '_flex', 0) + 26 * relaxed
            pose['arm' + side + '_out'] += 13 * relaxed
            pose['fist' + side] = pose.get('fist' + side, 0) + .23 * relaxed
    if clip == 'Throw':
        # Fan the fingers on release and let the other hand trail the turn.
        release = ramp(time, animations.THROW_WINDUP_AT, animations.THROW_HIT_AT)
        release *= 1 - ramp(time, animations.THROW_HOLD_UNTIL, animations.THROW_SECONDS)
        pose['fistR'] -= 1.05 * release
        pose['handR_twist'] += 62 * release
        pose['armL_fwd'] -= 20 * release
        pose['fistL'] -= .8 * release
    if clip == 'JumpRise':
        # Open both hands to balance the launch before curling into the flip.
        reach = animations.wave(time / animations.JUMP_RISE_SECONDS, .4)
        pose.update(armR_out=47, armR_fwd=-24, armL_out=57, armL_fwd=32 + 12 * reach,
                    **animations.both(elbow=20, hand_twist=34, hand_flex=8, fist=0, sh_up=3))
        pose['thighL_fwd'] -= 14
        pose['head_pitch'] += 8
    if clip in ('Run', 'Walk'):
        # A wider step needs a little more knee room at full extension.
        if clip == 'Walk':
            pose['hips_z'] -= .005
        else:
            phase = time / animations.RUN_CYCLE_SECONDS
            pose['hips_z'] += .021 * animations.wave(phase, .375, 2)
            pose['spine_pitch'] += 7
            pose['neck_pitch'] -= 7
        for side in 'RL':
            pose['foot' + side + '_x'] += .065
            if clip == 'Run':
                pump = animations.wave(phase, .38 if side == 'R' else .88)
                pose['arm' + side + '_out'] += 13
                pose['arm' + side + '_fwd'] = -9 + 42 * pump
                pose['elbow' + side] = 37 + 17 * pump
                pose['fist' + side] = .35 + .17 * pump
                pose['hand' + side + '_twist'] = 24 - 18 * pump
    if clip in ('Land', 'JumpStart'):
        # The tunic hangs lower than the ranger's belt. Compress the crouch
        # before solving the legs so the soles still reach the floor.
        pose['hips_z'] += max(0, -.1 - pose['hips_z']) * .6
    if clip == 'Tuck':
        # Character rotates the entire model around TUCK_PIVOT in Godot.
        pose.update(flip=0, spine_pitch=25, chest_pitch=26, neck_pitch=15, head_pitch=16,
                    **animations.both(arm_out=35, arm_fwd=12, elbow=55, hand_twist=0,
                                      hand_flex=0, hand_bend=0, arm_twist=0, thigh_out=22))
    return pose


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    armature = rig.build_armature('IslandHero')
    for part, size in [('head', 1024), ('torso', 1024), ('right_hand', 512), ('right_foot', 512)]:
        bpy.ops.import_scene.gltf(filepath=str(SOURCE / f'{part}_textured.glb'), merge_vertices=True)
        source, = bpy.context.selected_objects
        material = source.active_material
        material.name = part
        image = material.node_tree.nodes['Image Texture'].image
        image.name = part + '_albedo'
        image.scale(size, size)
        image.pack()
        material.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .9
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        bpy.ops.object.shade_smooth()
        for side in (['L', 'R'] if part.startswith('right_') else ['']):
            obj = source
            if side == 'L':
                obj = source.copy()
                obj.data = source.data.copy()
                bpy.context.scene.collection.objects.link(obj)
                obj.data.flip_normals()
            obj.name = part.removeprefix('right_').capitalize() + 'Mesh' + side
            obj.parent = armature
            obj.modifiers.new('Rig', 'ARMATURE').object = armature
            for vertex in obj.data.vertices:
                position, weights = fit(part, vertex.co, side)
                vertex.co = Vector(position)
                if side == 'L':
                    vertex.co.x *= -1
                for name, weight in weights.items():
                    if weight > 0:
                        group = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
                        group.add([vertex.index], weight, 'REPLACE')
            obj.data.update()

    glide = animations.Clip('Glide', GLIDE_SECONDS, True, 'fk', glide_pose, wind=Vector((0, -4, 2)))
    animations.add_animations(armature, hero_pose, [glide])
    bpy.ops.export_scene.gltf(filepath=str(HERE.parent / 'island_hero.glb'), export_animation_mode='ACTIONS')


if __name__ == '__main__':
    main()
