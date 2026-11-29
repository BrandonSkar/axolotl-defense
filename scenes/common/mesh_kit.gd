class_name MeshKit
## Tiny procedural-mesh toolkit: smooth ellipsoids, lathed shapes and tapered
## tubes with rounded caps, merged into multi-material ArrayMeshes.
## Used by res://tools/build_axolotl.gd and by a few runtime props.


## A chunk of geometry (positions, normals, vertex colours, triangles).
class Part:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func append(other: Part) -> Part:
		var base := verts.size()
		verts.append_array(other.verts)
		normals.append_array(other.normals)
		colors.append_array(other.colors)
		for i in other.indices:
			indices.append(i + base)
		return self

	func transformed(xf: Transform3D) -> Part:
		var p := Part.new()
		var nb := xf.basis.inverse().transposed()
		for v in verts:
			p.verts.append(xf * v)
		for n in normals:
			p.normals.append((nb * n).normalized())
		p.colors = colors.duplicate()
		p.indices = indices.duplicate()
		if xf.basis.determinant() < 0.0:
			for i in range(0, p.indices.size(), 3):
				var t := p.indices[i + 1]
				p.indices[i + 1] = p.indices[i + 2]
				p.indices[i + 2] = t
		return p

	func tinted(color: Color) -> Part:
		for i in colors.size():
			colors[i] = color
		return self


## Godot treats clockwise triangles as front-facing.
const CLOCKWISE_FRONT := true


## Builds a surface from rows of points (each row is a ring around the shape).
## Normals come from neighbouring points; their direction is decided once (on the
## widest ring) so flat areas like the face of a disc can't flip at random.
static func grid(rows: Array[PackedVector3Array], row_colors: PackedColorArray, closed := true) -> Part:
	var part := Part.new()
	var n_rows := rows.size()
	var n_cols := rows[0].size()
	var centroids: Array[Vector3] = []
	var widest := 0
	var widest_r := -1.0
	for i in n_rows:
		var c := Vector3.ZERO
		for p in rows[i]:
			c += p
		c /= rows[i].size()
		centroids.append(c)
		var r := rows[i][0].distance_to(c)
		if r > widest_r:
			widest_r = r
			widest = i

	var raw: Array[Vector3] = []
	for i in n_rows:
		for j in n_cols:
			var jp := (j + 1) % n_cols if closed else mini(j + 1, n_cols - 1)
			var jm := (j - 1 + n_cols) % n_cols if closed else maxi(j - 1, 0)
			var du := rows[i][jp] - rows[i][jm]
			var dv := rows[mini(i + 1, n_rows - 1)][j] - rows[maxi(i - 1, 0)][j]
			raw.append(du.cross(dv))
	var probe := raw[widest * n_cols]
	var flip := probe.dot(rows[widest][0] - centroids[widest]) < 0.0

	for i in n_rows:
		for j in n_cols:
			var p := rows[i][j]
			var n := raw[i * n_cols + j]
			if flip:
				n = -n
			if n.length() < 1e-9:
				# Pole: point along the shape's axis, away from the neighbouring ring.
				var adjacent := centroids[1] if i == 0 else centroids[n_rows - 2]
				n = p - adjacent
			part.verts.append(p)
			part.normals.append(n.normalized())
			part.colors.append(row_colors[i] if i < row_colors.size() else Color.WHITE)

	var cols_q := n_cols if closed else n_cols - 1
	for i in n_rows - 1:
		for j in cols_q:
			var j2 := (j + 1) % n_cols
			var a := i * n_cols + j
			var b := i * n_cols + j2
			var c := (i + 1) * n_cols + j2
			var d := (i + 1) * n_cols + j
			_tri(part, a, b, c)
			_tri(part, a, c, d)
	return part


static func _tri(part: Part, a: int, b: int, c: int) -> void:
	var va := part.verts[a]
	var face := (part.verts[b] - va).cross(part.verts[c] - va)
	if face.length_squared() < 1e-16:
		return
	var avg := part.normals[a] + part.normals[b] + part.normals[c]
	var ccw := face.dot(avg) > 0.0
	part.indices.append(a)
	if ccw == CLOCKWISE_FRONT:
		part.indices.append(c)
		part.indices.append(b)
	else:
		part.indices.append(b)
		part.indices.append(c)


static func _spow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


## Ellipsoid (squareness < 1 makes it boxier, like a soft bun).
static func ellipsoid(radii: Vector3, center := Vector3.ZERO, color := Color.WHITE,
		rings := 16, segments := 24, squareness := 1.0) -> Part:
	var rows: Array[PackedVector3Array] = []
	var cols := PackedColorArray()
	for i in rings + 1:
		var phi := -PI / 2.0 + PI * float(i) / rings
		var row := PackedVector3Array()
		var cp := _spow(cos(phi), squareness)
		var sp := _spow(sin(phi), squareness)
		for j in segments:
			var th := TAU * float(j) / segments
			row.append(center + Vector3(
				radii.x * cp * _spow(cos(th), squareness),
				radii.y * sp,
				radii.z * cp * _spow(sin(th), squareness)))
		rows.append(row)
		cols.append(color)
	return grid(rows, cols)


## Surface of revolution around Y. Profile points are (radius, height) and
## should start and end at radius 0 so the shape is closed.
static func lathe(profile: PackedVector2Array, color := Color.WHITE, segments := 28,
		z_scale := 1.0, center := Vector3.ZERO) -> Part:
	var rows: Array[PackedVector3Array] = []
	var cols := PackedColorArray()
	for p in profile:
		var row := PackedVector3Array()
		for j in segments:
			var th := TAU * float(j) / segments
			row.append(center + Vector3(p.x * cos(th), p.y, p.x * sin(th) * z_scale))
		rows.append(row)
		cols.append(color)
	return grid(rows, cols)


## Tapered tube through points, with rounded (hemispherical) end caps.
## side_ref picks which way the cross-section's X points; flat squashes the
## cross-section (x along side_ref, y perpendicular). colors are per point.
## cap_scale < 1 flattens the rounded ends (1 = full hemisphere).
static func tube(points: PackedVector3Array, radii: PackedFloat32Array, side_ref: Vector3,
		sides := 12, flat := Vector2.ONE, colors := PackedColorArray(), cap_rings := 4,
		cap_scale := 1.0) -> Part:
	var n := points.size()
	var tangents: Array[Vector3] = []
	for i in n:
		var t := points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]
		tangents.append(t.normalized())
	var col := func(i: int) -> Color:
		if colors.is_empty():
			return Color.WHITE
		return colors[clampi(i, 0, colors.size() - 1)]

	var rows: Array[PackedVector3Array] = []
	var row_cols := PackedColorArray()
	for k in cap_rings:
		var ang := PI / 2.0 * float(k) / cap_rings
		var c := points[0] - tangents[0] * radii[0] * cos(ang) * cap_scale
		rows.append(_ring(c, tangents[0], side_ref, radii[0] * sin(ang), sides, flat))
		row_cols.append(col.call(0))
	for i in n:
		rows.append(_ring(points[i], tangents[i], side_ref, radii[i], sides, flat))
		row_cols.append(col.call(i))
	for k in range(cap_rings - 1, -1, -1):
		var ang := PI / 2.0 * float(k) / cap_rings
		var c := points[n - 1] + tangents[n - 1] * radii[n - 1] * cos(ang) * cap_scale
		rows.append(_ring(c, tangents[n - 1], side_ref, radii[n - 1] * sin(ang), sides, flat))
		row_cols.append(col.call(n - 1))
	return grid(rows, row_cols)


static func _ring(center: Vector3, t: Vector3, side_ref: Vector3, r: float, sides: int, flat: Vector2) -> PackedVector3Array:
	var side := side_ref - t * side_ref.dot(t)
	if side.length() < 1e-4:
		side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT)
	side = side.normalized()
	var up := t.cross(side).normalized()
	var ring := PackedVector3Array()
	for k in sides:
		var a := TAU * float(k) / sides
		ring.append(center + (side * cos(a) * flat.x + up * sin(a) * flat.y) * r)
	return ring


## Catmull-Rom smoothing of a 3D polyline (sub points per segment).
static func smooth(points: PackedVector3Array, sub := 4) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := points.size()
	for i in n - 1:
		var p0 := points[maxi(i - 1, 0)]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, n - 1)]
		for s in sub:
			var t := float(s) / sub
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(points[n - 1])
	return out


## Same as smooth() but for 2D lathe profiles.
static func smooth2(points: PackedVector2Array, sub := 4) -> PackedVector2Array:
	var p3d := PackedVector3Array()
	for p in points:
		p3d.append(Vector3(p.x, p.y, 0.0))
	var out := PackedVector2Array()
	for p in smooth(p3d, sub):
		out.append(Vector2(maxf(p.x, 0.0), p.y))
	return out


## Linear resample of per-point values to match smooth(points, sub).
static func resample(values: PackedFloat32Array, sub := 4) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in values.size() - 1:
		for s in sub:
			out.append(lerpf(values[i], values[i + 1], float(s) / sub))
	out.append(values[values.size() - 1])
	return out


static func resample_colors(values: PackedColorArray, sub := 4) -> PackedColorArray:
	var out := PackedColorArray()
	for i in values.size() - 1:
		for s in sub:
			out.append(values[i].lerp(values[i + 1], float(s) / sub))
	out.append(values[values.size() - 1])
	return out


## Smooth tube in one call: control points, radii and colours get smoothed together.
static func smooth_tube(points: PackedVector3Array, radii: PackedFloat32Array, side_ref: Vector3,
		sides := 12, flat := Vector2.ONE, colors := PackedColorArray(), sub := 4) -> Part:
	var cols := colors
	if not colors.is_empty() and colors.size() == points.size():
		cols = resample_colors(colors, sub)
	return tube(smooth(points, sub), resample(radii, sub), side_ref, sides, flat, cols)


## Turns [[Part, Material], ...] into one ArrayMesh with a surface per entry.
static func to_mesh(surfaces: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in surfaces:
		var part: Part = s[0]
		if part.indices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.verts
		arrays[Mesh.ARRAY_NORMAL] = part.normals
		arrays[Mesh.ARRAY_COLOR] = part.colors
		arrays[Mesh.ARRAY_INDEX] = part.indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, s[1])
	return mesh


## Basis whose +Z points along `normal` and whose +Y stays as close to up as possible.
static func basis_facing(normal: Vector3) -> Basis:
	var z := normal.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 1e-4:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)
