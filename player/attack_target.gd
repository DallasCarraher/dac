@abstract class_name AttackTarget
extends Area3D
## Both attacks aim at the same point, which can differ from the node's origin.

@abstract func center() -> Vector3
@abstract func hit(direction: Vector3, damage: int = 1) -> void


func melee_point() -> Vector3:
	return center()


func marker_point() -> Vector3:
	return center() + Vector3.UP * 1.32


func hit_by_sphere(direction: Vector3, damage: int) -> bool:
	hit(direction, damage)
	return true


func can_be_hit() -> bool:
	return is_in_group("attack_targets")
