"""Rebuild the playable island hero from the four textured Meshy parts.

    uv run --python 3.11 --with bpy==4.5.3 python player/ranger_source/build_island_hero.py

The pieces share the ranger's animation rig. Blender axes: Z up, Y forward.
"""

import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import animations
import rig

SOURCE = HERE.parents[1] / 'concept_art/player/island_hero/curiosity'

# Root and tip of each lock, in Blender meters. The shared Hair bone covers the back.
LOCKS = [
    ('Fringe', 'Head', (.08, .17, 1.72), (-.015, .30, 1.52)),
    ('SweepL', 'Head', (-.06, .14, 1.72), (-.29, .14, 1.51)),
    ('SweepR', 'Head', (.20, .16, 1.68), (.30, .01, 1.52)),
    ('Crest', 'Head', (-.04, -.10, 1.70), (.03, .05, 1.82)),
]


def ramp(value, start, end):
    return min(1.0, max(0.0, (value - start) / (end - start)))


def fit(part, point, side):
    # Meshy faces -Y. Work in meters and bind by position, not by vertex index,
    # so the UV seams get identical weights on both sides.
    x, y, z = point
    if part == 'head':
        position = Vector((-x * .405, -y * .38, 1.48 + z * .405))
        # Keep the face and ears rigid even where they sit just behind a lock.
        if position.z < 1.42:
            return position, {'Head': 1}
        weights = {'Hair': ramp(z, .18, .53) * ramp(y, .39, .73)}
        for name, _, root, tip in LOCKS:
            distance = (position - Vector(tip)).length / (Vector(root) - Vector(tip)).length
            weight = ramp(distance, .88, .22)
            if name == 'Fringe':
                weight *= ramp(position.y, .26, .30)
            elif name.startswith('Sweep'):
                weight *= ramp(abs(position.x), .20, .27) * ramp(position.y, -.12, -.03)
            weights[name] = weight
        total = sum(weights.values())
        weights['Head'] = max(0, 1 - total)
        return position, {name: w / max(1, total) for name, w in weights.items()}
    if part == 'torso':
        # Center the tunic on the spine, ignoring the scarf knot on one side.
        return (-.021 - x * .28, -y * .275, .827 + z * .317), {'Spine': 1}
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


def running_fists(armature):
    # The open fingers share a hinge and can't draw together. Give the run its
    # own silhouette on the same wrists, sampling the existing hand texture.
    mesh = bpy.data.meshes.new('Fists')
    obj = bpy.data.objects.new('Fists', mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = armature
    obj.modifiers.new('Rig', 'ARMATURE').object = armature
    mesh.materials.append(bpy.data.materials['right_hand'])
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    weights = bm.verts.layers.deform.new()
    for side, sign in [('R', 1), ('L', -1)]:
        group = obj.vertex_groups.new(name='Hand' + side)

        def pad(center, radii, color, tilt=0):
            # Rounded blocks in wrist coordinates: along the hand, back, thumb.
            for v in bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)['verts']:
                x, y, z = v.co
                for loop in v.link_loops:
                    loop[uv].uv = (color[0] + .04 * z, color[1] + .035 * x)
                point = Vector(center) + Vector(radii) * Vector((x, y, z))
                point.x += tilt * (point.z - center[2])
                v.co = rig.in_hand(*(point / rig.HAND_SCALE))
                v.co.x *= sign
                v[weights][group.index] = 1.0

        skin = (.24, .19)
        pad((.068, 0, 0), (.112, .097, .119), skin)
        pad((.005, 0, 0), (.069, .101, .116), (.41, .68), .16)
        pad((.059, .01, 0), (.057, .104, .124), (.69, .64), -.23)
        for i in range(4):
            pad((.136 - .006 * abs(i - 2), -.024, .053 * (i - 1.5)), (.064, .086, .039), skin)
        pad((.077, -.085, .05), (.045, .048, .081), skin, -.42)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for face in bm.faces:
        face.smooth = True
    bm.to_mesh(mesh)
    bm.free()


GLIDE_SECONDS = 1.1


def glide_pose(time):
    # A slow pendulum under the sail, with one heel leading and one toe trailing.
    sway = animations.wave(time / GLIDE_SECONDS)
    return dict(hips_z=.055, hips_roll=9 * sway, spine_roll=-7 * sway, head_pitch=6,
                thighR_fwd=58 + 12 * sway, thighR_out=13, kneeR=28, footR_pitch=-16,
                thighL_fwd=1 - 12 * sway, thighL_out=12, kneeL=42, footL_pitch=33,
                **animations.both(arm_out=125, elbow=15, fist=.55))


def hero_pose(clip, pose, time):
    pose = pose.copy()
    if clip == 'Idle':
        phase = time / animations.IDLE_SECONDS
        # The hands follow the breath a little late. The planted feet stay still.
        pose['hips_z'] += .054 * animations.wave(phase, .25) - .023
        pose['head_roll'] += 7 * animations.wave(phase, .46)
        pose['head_pitch'] += 6 * animations.wave(phase, .34)
        pose['head_yaw'] += 10 * animations.wave(phase, .17)
        for side in 'RL':
            pose['arm' + side + '_out'] += 9 * animations.wave(phase, .35)
            pose['elbow' + side] += 11 * animations.wave(phase, .42)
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
        pose['handR_twist'] += 84 * release
        pose['armL_fwd'] -= 32 * release
        pose['spine_yaw'] += 15 * release
        pose['head_yaw'] -= 15 * release
        pose['fistL'] -= .8 * release
    if clip == 'JumpRise':
        # Open both hands to balance the launch before curling into the flip.
        reach = animations.wave(time / animations.JUMP_RISE_SECONDS, .4)
        pose.update(armR_out=60, armR_fwd=-45, armL_out=78, armL_fwd=46 + 26 * reach,
                    **animations.both(elbow=20, hand_twist=34, hand_flex=8, fist=0, sh_up=3))
        pose['thighL_fwd'] -= 25
        pose['thighR_fwd'] += 15
        pose['kneeR'] -= 22
        pose['head_pitch'] += 8
    if clip in ('Run', 'Walk'):
        # A wider step needs a little more knee room at full extension.
        if clip == 'Walk':
            pose['hips_z'] -= .005
        else:
            phase = time / animations.RUN_CYCLE_SECONDS
            pose['hips_z'] += .063 * animations.wave(phase, .375, 2) - .016
            pose['spine_pitch'] += 16
            pose['neck_pitch'] -= 14
            pose['head_roll'] = 8 * animations.wave(phase, .5)
        for side in 'RL':
            pose['foot' + side + '_x'] += .065
            if clip == 'Run':
                pump = animations.wave(phase, .38 if side == 'R' else .88)
                # Sweep past the hip, folding the elbow on the forward stroke.
                pose['arm' + side + '_out'] = 34 + 9 * pump
                pose['arm' + side + '_fwd'] = -14 + 46 * pump
                pose['arm' + side + '_twist'] = -15
                pose['elbow' + side] -= 35 - 15 * pump
                pose['foot' + side + '_z'] += .15 * max(0, -pump) ** 2 * ramp(pose['foot' + side + '_z'], 0, .14)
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
    armature = rig.build_armature('IslandHero', LOCKS)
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

    running_fists(armature)
    glide = animations.Clip('Glide', GLIDE_SECONDS, True, 'fk', glide_pose)
    # Godot moves the hair in response to actual acceleration and wind.
    actions = animations.add_animations(armature, hero_pose, [glide], bake_secondary=False)
    # Lower the swing pivot in the leaning chest's frame, only for the run.
    run = next(action for action in actions if action.name == 'Run')
    for side in 'RL':
        shoulder = armature.data.bones['Shoulder' + side]
        offset = shoulder.matrix_local.to_quaternion().inverted() @ Vector((0, .07, -.19))
        for axis, value in enumerate(offset):
            curve = run.fcurves.new(armature.pose.bones[shoulder.name].path_from_id('location'), index=axis)
            curve.keyframe_points.insert(0, value)
    bpy.ops.export_scene.gltf(filepath=str(HERE.parent / 'island_hero.glb'), export_animation_mode='ACTIONS')


if __name__ == '__main__':
    main()
