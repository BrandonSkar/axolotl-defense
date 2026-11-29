class_name Arena
## The battlefield: an open stretch of sea floor with rolling hills, rising
## gently toward the enemy's shoreline. Your base sits at the deep end (west),
## the enemy base on the shore (east). Reef outcrops dot the field, so the armies
## spread out and flow around them instead of marching down one line; beyond
## the arena's edge the sea floor climbs into dunes.
##
## Everything here works on the ground plane (x, z); height() gives the sand's
## height under any point.

const PLAYER_BASE := Vector2(0.0, 0.0)
const ENEMY_BASE := Vector2(46.0, 0.0)
## The playable rectangle (x, z). Units and the commander stay inside it.
const MIN := Vector2(-6.0, -15.0)
const MAX := Vector2(52.0, 15.0)
## Reef outcrops nobody can walk through: [center (x, z), radius].
const OBSTACLES := [
	[Vector2(23.0, 0.6), 3.1],
	[Vector2(13.0, -6.6), 1.7],
	[Vector2(12.4, 8.0), 1.5],
	[Vector2(33.6, 7.0), 1.7],
	[Vector2(33.0, -7.6), 1.5],
	[Vector2(4.6, -10.8), 1.3],
	[Vector2(41.4, 10.8), 1.3],
	[Vector2(25.5, -12.2), 1.2],
	[Vector2(21.0, 12.6), 1.2],
]
## How far units notice foes (on top of their own attack range).
const SIGHT := 8.0
## How high the shoreline end of the arena is.
const SHORE_RISE := 1.4


## Sand height at (x, z).
static func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var slope := SHORE_RISE * smoothstep(8.0, 46.0, x)
	var hills := 0.55 * sin(x * 0.23 + 0.6) * sin(z * 0.37 + 1.1) + 0.32 * sin(x * 0.11 - z * 0.19 + 2.0) \
		+ 0.12 * sin(x * 0.61 + z * 0.47)
	for o in OBSTACLES:
		var r: float = o[1]
		hills += 0.75 * exp(-p.distance_squared_to(o[0]) / (r * r * 2.6))
	# Flat ground around both bases.
	var flat := minf(smoothstep(3.5, 9.0, p.distance_to(PLAYER_BASE)), smoothstep(3.5, 9.0, p.distance_to(ENEMY_BASE)))
	var h := slope + hills * flat
	# Past the edge the sea floor climbs into big dunes.
	var out := maxf(maxf(MIN.x - x, x - MAX.x), maxf(MIN.y - z, z - MAX.y))
	if out > 0.0:
		var dune := 1.0 + 0.25 * sin(x * 0.17 + z * 0.13) + 0.15 * sin(x * 0.41 - z * 0.33)
		h += pow(smoothstep(0.0, 22.0, out), 1.3) * 9.0 * dune
	return h


## Surface normal at (x, z).
static func normal(x: float, z: float) -> Vector3:
	var e := 0.25
	var dx := height(x + e, z) - height(x - e, z)
	var dz := height(x, z + e) - height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


static func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, height(p.x, p.z), p.z)


static func base_position(team: int) -> Vector3:
	var b := PLAYER_BASE if team > 0 else ENEMY_BASE
	return Vector3(b.x, height(b.x, b.y), b.y)


## The arena's middle (for the camera at the end of a battle, fish loops etc.).
static func center() -> Vector3:
	var c := (MIN + MAX) * 0.5
	return Vector3(c.x, height(c.x, c.y), c.y)


static func size() -> Vector2:
	return MAX - MIN


static func inside(x: float, z: float, margin := 0.0) -> bool:
	return x >= MIN.x - margin and x <= MAX.x + margin and z >= MIN.y - margin and z <= MAX.y + margin


## True if a circle at (x, z) with radius r overlaps an obstacle or a base (plus pad).
static func blocked(x: float, z: float, r: float, pad := 0.0) -> bool:
	var p := Vector2(x, z)
	for o in OBSTACLES:
		if p.distance_to(o[0]) < float(o[1]) + r + pad:
			return true
	return p.distance_to(PLAYER_BASE) < GameData.BASE_RADIUS + r + pad or p.distance_to(ENEMY_BASE) < GameData.BASE_RADIUS + r + pad


## Turns a walking direction aside so a walker of radius r slides around the
## outcrops (and bases other than `goal_base`) instead of bumping into them.
static func avoid(pos: Vector2, dir: Vector2, r: float, look := 2.2) -> Vector2:
	var out := dir
	for o in OBSTACLES:
		out = _swerve(pos, out, o[0], float(o[1]) + r, look)
	return out.normalized() if out.length() > 0.001 else dir


static func _swerve(pos: Vector2, dir: Vector2, c: Vector2, rr: float, look: float) -> Vector2:
	var to := c - pos
	var dist := to.length()
	if dist > rr + look or dist < 0.001:
		return dir
	var ahead := to.dot(dir)
	if ahead <= 0.0:
		return dir      # already past it
	# Which way around: keep going the way we were leaning.
	var tangent := Vector2(-to.y, to.x) / dist
	if tangent.dot(dir) < 0.0:
		tangent = -tangent
	var w := clampf(1.0 - (dist - rr) / look, 0.0, 1.0)
	return dir.lerp(tangent, w).normalized()


## Pushes a walker of radius r out of outcrops and bases, keeps it inside the
## arena and puts it on the sand. Returns the corrected position.
static func settle(p: Vector3, r: float, y_offset := 0.0) -> Vector3:
	var q := Vector2(p.x, p.z)
	for o in OBSTACLES:
		q = _push_out(q, o[0], float(o[1]) + r)
	q = _push_out(q, PLAYER_BASE, GameData.BASE_RADIUS + r)
	q = _push_out(q, ENEMY_BASE, GameData.BASE_RADIUS + r)
	q.x = clampf(q.x, MIN.x, MAX.x)
	q.y = clampf(q.y, MIN.y, MAX.y)
	return Vector3(q.x, height(q.x, q.y) + y_offset, q.y)


static func _push_out(q: Vector2, c: Vector2, rr: float) -> Vector2:
	var d := q - c
	var dist := d.length()
	if dist >= rr:
		return q
	return c + (d / dist if dist > 0.001 else Vector2.DOWN) * rr


## Blockers in the format Commander uses: [[Vector3 center, radius], ...].
static func blockers() -> Array:
	var list := []
	for o in OBSTACLES:
		list.append([Vector3(o[0].x, 0.0, o[0].y), float(o[1])])
	list.append([base_position(1), GameData.BASE_RADIUS])
	list.append([base_position(-1), GameData.BASE_RADIUS])
	return list
