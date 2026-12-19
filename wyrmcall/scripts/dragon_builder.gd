class_name DragonBuilder
extends RefCounted
## Sculpts a dragon out of smooth generated meshes, driven by a "look" dictionary
## (see CardDB). Results are cached per card id.
##
## Space: the dragon faces -Z, stands on y = 0, tail toward +Z, before scaling.

static var _cache := {}

var st := SurfaceTool.new()
var vc := 0


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit() -> ArrayMesh:
	st.generate_tangents()
	return st.commit()


# ------------------------------------------------------------ primitives

## Smooth Catmull-Rom path through control points, with interpolated radii.
static func sample_path(ctrl: Array, radii: Array, per_seg := 6) -> Array:
	var pts: Array = []
	var rs: Array = []
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		var r1: Vector2 = radii[i]
		var r2: Vector2 = radii[i + 1]
		for s in per_seg:
			var t := float(s) / per_seg
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
			rs.append(r1.lerp(r2, smoothstep(0.0, 1.0, t)))
	pts.append(ctrl[n - 1])
	rs.append(radii[n - 1])
	return [pts, rs]


## A tube with elliptical cross-section (x = width, y = height) along a path.
func tube(pts: Array, radii: Array, segs := 16, offset := Vector3.ZERO) -> void:
	var n := pts.size()
	var length := 0.0
	for i in n:
		var p: Vector3 = pts[i]
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == n - 1:
			t = pts[n - 1] - pts[n - 2]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var up := Vector3.UP
		if absf(t.dot(up)) > 0.97:
			up = Vector3.BACK
		var side := t.cross(up).normalized()
		var nup := side.cross(t).normalized()
		if i > 0:
			length += p.distance_to(pts[i - 1])
		var r: Vector2 = radii[i]
		for s in segs + 1:
			var a := TAU * s / segs
			var ca := cos(a)
			var sa := sin(a)
			var off := side * ca * r.x + nup * sa * r.y
			var nrm := (side * ca / maxf(r.x, 0.001) + nup * sa / maxf(r.y, 0.001)).normalized()
			st.set_normal(nrm)
			st.set_uv(Vector2(float(s) / segs, length))
			st.add_vertex(p + off - offset)
	for i in n - 1:
		for s in segs:
			var a := vc + i * (segs + 1) + s
			var b := a + segs + 1
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	vc += n * (segs + 1)


func smooth_tube(ctrl: Array, radii: Array, segs := 16, per_seg := 6, offset := Vector3.ZERO) -> void:
	var s := sample_path(ctrl, radii, per_seg)
	tube(s[0], s[1], segs, offset)


## A tapered, curved spike (horn, claw, fin).
func spike(from: Vector3, to: Vector3, radius: float, bend := Vector3.ZERO, offset := Vector3.ZERO) -> void:
	var mid := from.lerp(to, 0.5) + bend
	smooth_tube([from, mid, to], [Vector2(radius, radius), Vector2(radius * 0.55, radius * 0.55), Vector2(0.002, 0.002)], 8, 4, offset)


## A flat triangle fan around a center point (wing membrane).
func fan(center: Vector3, ring: Array) -> void:
	var start := vc
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(center)
	for p in ring:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)
	for i in ring.size() - 1:
		st.add_index(start)
		st.add_index(start + 1 + i)
		st.add_index(start + 2 + i)
	vc += ring.size() + 1


# ------------------------------------------------------------ the dragon

## Returns a dictionary of meshes and anchor points for this card's dragon.
static func build(card: Dictionary) -> Dictionary:
	var id: String = card["id"]
	if _cache.has(id):
		return _cache[id]
	var look: Dictionary = card.get("look", {})
	var arch: String = look.get("arch", "dragon")
	var bulk: float = look.get("bulk", 1.0)
	var neck_len: float = look.get("neck", 1.0)
	var legs: int = look.get("legs", 4)
	var wings: float = look.get("wings", 1.0)
	var horns: String = look.get("horns", "long")
	var spikes: int = look.get("spikes", 7)

	var body := DragonBuilder.new()
	var spk := DragonBuilder.new()

	# --- body path (tail tip -> chest)
	var bctrl: Array
	var brad: Array
	var neck_base: Vector3
	var head0: Vector3
	var neck_mid: Array
	var wing_root: Vector3
	if arch == "serpent":
		bctrl = [Vector3(0.5, 0.12, 3.4), Vector3(0.95, 0.18, 2.8), Vector3(0.6, 0.24, 2.0), Vector3(-0.35, 0.3, 1.3),
			Vector3(-0.7, 0.33, 0.55), Vector3(-0.3, 0.36, -0.1), Vector3(0.15, 0.45, -0.5), Vector3(0.2, 0.7, -0.75), Vector3(0.18, 0.85, -0.8)]
		brad = [Vector2(0.01, 0.01), Vector2(0.07, 0.06), Vector2(0.15, 0.13), Vector2(0.24, 0.21),
			Vector2(0.3, 0.26), Vector2(0.32, 0.28), Vector2(0.3, 0.28), Vector2(0.2, 0.2), Vector2(0.04, 0.04)]
		neck_base = Vector3(0.18, 0.55, -0.65)
		neck_mid = [Vector3(0.14, 1.1, -0.95), Vector3(0.05, 1.65, -1.22), Vector3(0.0, 2.0, -1.38)]
		head0 = Vector3(0.0, 2.2, -1.55)
		wing_root = Vector3(0.0, 1.25, -1.0)
	else:
		bctrl = [Vector3(0.0, 0.35, 3.5), Vector3(0.3, 0.42, 2.9), Vector3(0.2, 0.55, 2.2), Vector3(0.0, 0.78, 1.5),
			Vector3(0.0, 1.0, 0.8), Vector3(0.0, 1.08, 0.1), Vector3(0.0, 1.18, -0.5), Vector3(0.0, 1.35, -0.9), Vector3(0.0, 1.5, -1.05)]
		brad = [Vector2(0.01, 0.01), Vector2(0.06, 0.06), Vector2(0.12, 0.12), Vector2(0.22, 0.24),
			Vector2(0.4, 0.42), Vector2(0.48, 0.52), Vector2(0.44, 0.48), Vector2(0.32, 0.34), Vector2(0.05, 0.05)]
		neck_base = Vector3(0.0, 1.3, -0.75)
		neck_mid = [Vector3(0.0, 1.65, -1.1), Vector3(0.0, 2.05, -1.35), Vector3(0.0, 2.35, -1.5)]
		head0 = Vector3(0.0, 2.5, -1.65)
		wing_root = Vector3(0.0, 1.5, -0.45)
	for i in brad.size():
		brad[i] = brad[i] * bulk
	var bs := sample_path(bctrl, brad, 7)
	body.tube(bs[0], bs[1], 22)

	# --- back spikes along the body path
	var bp: Array = bs[0]
	var br: Array = bs[1]
	var count := spikes
	for k in count:
		var f := 0.15 + 0.7 * float(k) / maxf(count - 1, 1)
		var idx := int(f * (bp.size() - 2))
		var p: Vector3 = bp[idx]
		var t: Vector3 = (bp[idx + 1] - bp[idx]).normalized()
		var r: Vector2 = br[idx]
		var size := clampf(r.y * 0.9, 0.08, 0.32)
		var base := p + Vector3.UP * r.y * 0.85
		spk.spike(base, base + (Vector3.UP * 0.9 - t * 0.5).normalized() * size * 1.6, size * 0.35, -t * size * 0.2)

	# --- legs
	var leg_r := sqrt(bulk)
	if arch != "serpent":
		for sx in [-1.0, 1.0]:
			var hip := Vector3(0.3 * sx, 1.0, 0.6)
			var hind := [hip, Vector3(0.5 * sx, 0.65, 0.92), Vector3(0.46 * sx, 0.28, 0.66), Vector3(0.46 * sx, 0.08, 0.45)]
			body.smooth_tube(hind, [Vector2(0.2, 0.25) * leg_r, Vector2(0.14, 0.16) * leg_r, Vector2(0.09, 0.09) * leg_r, Vector2(0.08, 0.06) * leg_r], 12, 5)
			body.smooth_tube([Vector3(0.46 * sx, 0.07, 0.55), Vector3(0.46 * sx, 0.05, 0.3)], [Vector2(0.1, 0.06) * leg_r, Vector2(0.08, 0.04) * leg_r], 10, 2)
			for c in 3:
				var cx: float = 0.46 * sx + (c - 1) * 0.07
				spk.spike(Vector3(cx, 0.06, 0.32), Vector3(cx, 0.0, 0.14), 0.03, Vector3(0, 0.03, 0))
			if legs >= 4:
				var sh := Vector3(0.32 * sx, 1.1, -0.55)
				var front := [sh, Vector3(0.52 * sx, 0.7, -0.38), Vector3(0.47 * sx, 0.3, -0.62), Vector3(0.47 * sx, 0.08, -0.8)]
				body.smooth_tube(front, [Vector2(0.17, 0.2) * leg_r, Vector2(0.12, 0.12) * leg_r, Vector2(0.08, 0.08) * leg_r, Vector2(0.07, 0.05) * leg_r], 12, 5)
				body.smooth_tube([Vector3(0.47 * sx, 0.07, -0.72), Vector3(0.47 * sx, 0.05, -0.95)], [Vector2(0.09, 0.05) * leg_r, Vector2(0.07, 0.04) * leg_r], 10, 2)
				for c in 3:
					var cx: float = 0.47 * sx + (c - 1) * 0.06
					spk.spike(Vector3(cx, 0.05, -0.93), Vector3(cx, 0.0, -1.1), 0.025, Vector3(0, 0.03, 0))

	# --- neck + head (relative to the neck pivot so it can move)
	var neck := DragonBuilder.new()
	var hspk := DragonBuilder.new()
	var head := neck_base + (head0 - neck_base) * neck_len
	var nctrl: Array = [neck_base]
	for p in neck_mid:
		nctrl.append(neck_base + (p - neck_base) * neck_len)
	nctrl.append(head)
	nctrl.append(head + Vector3(0, -0.02, -0.28))
	nctrl.append(head + Vector3(0, -0.1, -0.55))
	nctrl.append(head + Vector3(0, -0.15, -0.74))
	nctrl.append(head + Vector3(0, -0.17, -0.84))
	var nb := 0.3 * bulk
	var nrad: Array = [Vector2(nb, nb * 1.05), Vector2(0.22, 0.24) * (0.5 + bulk * 0.5), Vector2(0.18, 0.19) * (0.5 + bulk * 0.5), Vector2(0.17, 0.17) * (0.5 + bulk * 0.5),
		Vector2(0.28, 0.25), Vector2(0.25, 0.2), Vector2(0.17, 0.13), Vector2(0.11, 0.08), Vector2(0.015, 0.015)]
	neck.smooth_tube(nctrl, nrad, 18, 6, neck_base)
	# brow ridges and cheek frills
	for sx in [-1.0, 1.0]:
		hspk.spike(head + Vector3(0.12 * sx, 0.1, -0.18), head + Vector3(0.18 * sx, 0.16, 0.08), 0.045, Vector3.ZERO, neck_base)
		hspk.spike(head + Vector3(0.17 * sx, -0.05, 0.0), head + Vector3(0.38 * sx, -0.02, 0.2), 0.05, Vector3(0, 0.04, 0), neck_base)
		match horns:
			"nub":
				hspk.spike(head + Vector3(0.1 * sx, 0.12, 0.0), head + Vector3(0.13 * sx, 0.3, 0.16), 0.06, Vector3.ZERO, neck_base)
			"long":
				hspk.spike(head + Vector3(0.1 * sx, 0.12, 0.0), head + Vector3(0.2 * sx, 0.36, 0.72), 0.07, Vector3(0.0, 0.18, 0.0), neck_base)
			"swept":
				hspk.spike(head + Vector3(0.1 * sx, 0.1, 0.0), head + Vector3(0.5 * sx, 0.22, 0.62), 0.065, Vector3(0.05 * sx, 0.12, 0.0), neck_base)
			"ram":
				hspk.smooth_tube([head + Vector3(0.12 * sx, 0.12, 0.0), head + Vector3(0.3 * sx, 0.28, 0.2), head + Vector3(0.42 * sx, 0.12, 0.38),
					head + Vector3(0.38 * sx, -0.1, 0.2), head + Vector3(0.3 * sx, -0.08, -0.04)],
					[Vector2(0.09, 0.09), Vector2(0.08, 0.08), Vector2(0.065, 0.065), Vector2(0.045, 0.045), Vector2(0.005, 0.005)], 10, 5, neck_base)
			"crown":
				hspk.spike(head + Vector3(0.1 * sx, 0.12, 0.0), head + Vector3(0.22 * sx, 0.4, 0.7), 0.07, Vector3(0.0, 0.2, 0.0), neck_base)
				hspk.spike(head + Vector3(0.16 * sx, 0.08, 0.06), head + Vector3(0.42 * sx, 0.3, 0.48), 0.05, Vector3(0.0, 0.1, 0.0), neck_base)
				hspk.spike(head + Vector3(0.18 * sx, 0.0, 0.08), head + Vector3(0.5 * sx, 0.1, 0.3), 0.04, Vector3.ZERO, neck_base)
	if horns == "crown":
		hspk.spike(head + Vector3(0, 0.16, 0.02), head + Vector3(0, 0.48, 0.55), 0.06, Vector3(0, 0.15, 0), neck_base)
	# neck spikes
	for k in 4:
		var f := 0.2 + 0.2 * k
		var p := neck_base.lerp(head, f)
		hspk.spike(p + Vector3(0, 0.18, 0.05), p + Vector3(0, 0.38, 0.22), 0.05, Vector3.ZERO, neck_base)

	# --- jaw (on its own pivot so it can open)
	var jaw := DragonBuilder.new()
	var jaw_pivot := head + Vector3(0, -0.12, -0.08)
	jaw.smooth_tube([jaw_pivot, head + Vector3(0, -0.2, -0.4), head + Vector3(0, -0.24, -0.68), head + Vector3(0, -0.24, -0.74)],
		[Vector2(0.15, 0.06), Vector2(0.11, 0.05), Vector2(0.06, 0.03), Vector2(0.01, 0.01)], 12, 4, jaw_pivot)
	var teeth := DragonBuilder.new()
	for k in 5:
		var z := -0.3 - k * 0.09
		for sx in [-1.0, 1.0]:
			var w := 0.09 - k * 0.012
			teeth.spike(head + Vector3(w * sx, -0.14, z), head + Vector3(w * sx, -0.22, z), 0.018, Vector3.ZERO, neck_base)

	# --- wings (built pointing +X; the left wing is mirrored)
	var wing_bones := DragonBuilder.new()
	var membrane := DragonBuilder.new()
	var ws := wings
	var shoulder := Vector3.ZERO
	var elbow := Vector3(0.9, 0.3, 0.2) * ws
	var wrist := Vector3(1.75, 0.5, -0.15) * ws
	var tips := [Vector3(3.0, 0.35, -0.25) * ws, Vector3(2.9, 0.1, 0.55) * ws, Vector3(2.35, -0.05, 1.15) * ws, Vector3(1.5, -0.08, 1.45) * ws]
	var attach := Vector3(0.15, -0.15, 1.2) * ws
	if ws > 0.0:
		wing_bones.smooth_tube([shoulder, elbow, wrist], [Vector2(0.1, 0.1) * ws, Vector2(0.075, 0.075) * ws, Vector2(0.055, 0.055) * ws], 10, 4)
		for tip in tips:
			wing_bones.smooth_tube([wrist, wrist.lerp(tip, 0.5) + Vector3(0, 0.08, 0) * ws, tip],
				[Vector2(0.045, 0.045) * ws, Vector2(0.03, 0.03) * ws, Vector2(0.005, 0.005)], 8, 4)
		var ring: Array = []
		for i in tips.size():
			ring.append(tips[i])
			var nxt: Vector3 = tips[i + 1] if i + 1 < tips.size() else attach
			var scallop: Vector3 = ((tips[i] + nxt) * 0.5).lerp(wrist, 0.25) + Vector3(0, -0.05, 0) * ws
			ring.append(scallop)
		ring.append(attach)
		ring.append(shoulder)
		ring.append(elbow)
		membrane.fan(wrist, ring)

	var out := {
		"body": body.commit(),
		"spikes": spk.commit(),
		"neck": neck.commit(),
		"head_spikes": hspk.commit(),
		"jaw": jaw.commit(),
		"teeth": teeth.commit(),
		"wing_bones": wing_bones.commit() if ws > 0.0 else null,
		"membrane": membrane.commit() if ws > 0.0 else null,
		"neck_base": neck_base,
		"head": head,
		"jaw_pivot": jaw_pivot,
		"mouth": head + Vector3(0, -0.17, -0.86),
		"eyes": [head + Vector3(-0.19, 0.06, -0.2), head + Vector3(0.19, 0.06, -0.2)],
		"wing_root": wing_root,
		"wrist": Vector2(wrist.x, wrist.z),
	}
	_cache[id] = out
	return out
