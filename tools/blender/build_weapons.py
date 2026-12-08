"""Builds every Karton Shahar water weapon, throwable and the water core.

Run inside Blender (MCP or `blender -b --python tools/blender/build_weapons.py`).
Set ONLY = ["nishon_l10"] before exec() to rebuild a subset.
Each item is saved to assets/source/weapons/<id>.blend and exported to
assets/weapons/<id>.glb with a joined `FoldedCardboard` mesh, a `PulseOrigin`
empty at the nozzle and, for scoped guns, a `ScopeAnchor` empty at the eyepiece.
Axes: +Y forward (nozzle), +Z up, origin near the grip.
"""
import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = os.environ.get("KARTON_ROOT", "/home/kira/check/game")
GLB_DIR = os.path.join(ROOT, "assets", "weapons")
BLEND_DIR = os.path.join(ROOT, "assets", "source", "weapons")

KRAFT = (0.62, 0.43, 0.26)
CUT = (0.80, 0.62, 0.40)
TAPE = (0.55, 0.36, 0.18)
CHARCOAL = (0.07, 0.08, 0.09)
LINER = (0.93, 0.88, 0.76)
STEEL = (0.55, 0.58, 0.60)
WATER = (0.35, 0.72, 0.95)

_materials = {}


def hex_color(value):
    value = value.lstrip("#")
    srgb = [int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


def material(name, color, rough=0.85, metal=0.0, alpha=1.0, emission=0.0):
    key = (name, color, alpha)
    if key in _materials:
        return _materials[key]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        for attr, value in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(mat, attr, value)
            except (AttributeError, TypeError):
                pass
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*color, alpha)
    _materials[key] = mat
    return mat


class Kit:
    """Collects parts for one item, then joins and exports them."""

    def __init__(self, item_id, accent):
        self.item_id = item_id
        self.accent = hex_color(accent)
        self.parts = []
        self.empties = {}
        self.m_kraft = material("Kraft cardboard", KRAFT)
        self.m_cut = material("Cut cardboard", CUT)
        self.m_tape = material("Brown packing tape", TAPE, rough=0.45)
        self.m_dark = material("Charcoal print", CHARCOAL, rough=0.6)
        self.m_liner = material("Cream paper liner", LINER)
        self.m_steel = material("Pump steel", STEEL, rough=0.35, metal=0.8)
        self.m_accent = material(item_id + " · printed plastic", self.accent, rough=0.4)
        self.m_shell = material("Clear tank shell", (0.85, 0.95, 1.0), rough=0.08, alpha=0.32)
        self.m_water = material(item_id + " · water", tuple(min(1.0, (a + w) * 0.5) for a, w in zip(self.accent, WATER)),
                                rough=0.05, alpha=0.75, emission=0.25)
        self.m_lens = material("Scope lens", (0.10, 0.35, 0.55), rough=0.02, metal=0.2, emission=0.6)

    def _object(self, bm, mat, bevel, matrix):
        mesh = bpy.data.meshes.new(self.item_id + "_part")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(self.item_id + "_part", mesh)
        obj.matrix_world = matrix
        bpy.context.scene.collection.objects.link(obj)
        mesh.materials.append(mat)
        if bevel > 0:
            mod = obj.modifiers.new("fold", "BEVEL")
            mod.width = bevel
            mod.segments = 1
            mod.limit_method = "ANGLE"
        self.parts.append(obj)
        return obj

    @staticmethod
    def _matrix(loc, rot_degrees, scale=(1, 1, 1)):
        rot = Euler([math.radians(r) for r in rot_degrees]).to_matrix().to_4x4()
        return Matrix.Translation(loc) @ rot @ Matrix.Diagonal((*scale, 1.0))

    def box(self, size, loc, mat, rot=(0, 0, 0), bevel=0.003):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        return self._object(bm, mat, bevel, self._matrix(loc, rot))

    def cyl(self, radius, depth, loc, mat, axis="Y", verts=18, radius2=None, rot_extra=(0, 0, 0), bevel=0.002):
        rot = {"X": (0, 90, 0), "Y": (90, 0, 0), "Z": (0, 0, 0)}[axis]
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=radius,
                              radius2=radius if radius2 is None else radius2, depth=depth)
        matrix = self._matrix((0, 0, 0), rot_extra) @ self._matrix((0, 0, 0), rot)
        matrix = Matrix.Translation(loc) @ matrix
        return self._object(bm, mat, bevel, matrix)

    def torus(self, major, minor, loc, mat, rot=(0, 0, 0)):
        bm = bmesh.new()
        rings, sides = 20, 6
        grid = []
        for i in range(rings):
            u = i / rings * math.tau
            row = []
            for j in range(sides):
                v = j / sides * math.tau
                r = major + minor * math.cos(v)
                row.append(bm.verts.new((r * math.cos(u), r * math.sin(u), minor * math.sin(v))))
            grid.append(row)
        for i in range(rings):
            for j in range(sides):
                bm.faces.new((grid[i][j], grid[(i + 1) % rings][j], grid[(i + 1) % rings][(j + 1) % sides],
                              grid[i][(j + 1) % sides]))
        return self._object(bm, mat, 0, self._matrix(loc, rot))

    def hose(self, points, radius, mat):
        curve = bpy.data.curves.new(self.item_id + "_hose", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = radius
        curve.bevel_resolution = 2
        spline = curve.splines.new("BEZIER")
        spline.bezier_points.add(len(points) - 1)
        for bp, p in zip(spline.bezier_points, points):
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = "AUTO"
        obj = bpy.data.objects.new(self.item_id + "_hose", curve)
        bpy.context.scene.collection.objects.link(obj)
        obj.data.materials.append(mat)
        self.parts.append(obj)
        return obj

    def empty(self, name, loc):
        obj = bpy.data.objects.new(name, None)
        obj.empty_display_size = 0.02
        obj.location = loc
        bpy.context.scene.collection.objects.link(obj)
        self.empties[name] = obj
        return obj

    # ---- reusable assemblies -------------------------------------------------
    def tape_band(self, y, z, width, height, length=0.012):
        self.box((width + 0.004, length, height + 0.004), (0, y, z), self.m_tape, bevel=0.001)

    def gauge(self, loc, radius=0.016):
        x, y, z = loc
        self.cyl(radius, 0.012, (x, y, z), self.m_steel, axis="X")
        self.cyl(radius * 0.8, 0.004, (x + 0.007, y, z), self.m_liner, axis="X", bevel=0)
        self.box((0.002, radius * 1.3, 0.002), (x + 0.0095, y + radius * 0.25, z + radius * 0.25), self.m_accent,
                 rot=(45, 0, 0), bevel=0)

    def tank(self, center, radius, length, axis="Y"):
        self.cyl(radius, length, center, self.m_shell, axis=axis, verts=20, bevel=0)
        fill = list(center)
        fill[2] -= radius * 0.18
        self.cyl(radius * 0.82, length * 0.94, fill, self.m_water, axis=axis, verts=20, bevel=0)
        offset = Vector({"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axis]) * (length * 0.5)
        for sign in (-1, 1):
            cap = Vector(center) + offset * sign
            self.cyl(radius * 1.06, 0.012, tuple(cap), self.m_accent, axis=axis, verts=20)

    def scope(self, rear_y, front_y, z, tube=0.016, bell=0.026):
        length = front_y - rear_y
        mid = (front_y + rear_y) * 0.5
        self.cyl(tube, length * 0.7, (0, mid, z), self.m_dark, verts=20)
        self.cyl(tube * 1.05, length * 0.18, (0, front_y - length * 0.09, z), self.m_dark, radius2=bell, verts=20)
        self.cyl(bell * 0.8, length * 0.16, (0, rear_y + length * 0.08, z), self.m_dark, radius2=tube * 1.05,
                 verts=20)
        self.cyl(bell * 0.93, 0.004, (0, front_y + 0.001, z), self.m_lens, verts=20, bevel=0)
        self.cyl(bell * 0.72, 0.004, (0, rear_y - 0.001, z), self.m_lens, verts=20, bevel=0)
        self.cyl(tube * 0.55, 0.018, (0.0, mid, z + tube + 0.007), self.m_accent, axis="Z")  # turret
        self.cyl(tube * 0.55, 0.018, (tube + 0.007, mid, z), self.m_accent, axis="X")
        for y in (mid - length * 0.22, mid + length * 0.22):
            self.box((0.014, 0.016, z * 0.0 + 0.024), (0, y, z - tube - 0.010), self.m_steel)
        self.empty("ScopeAnchor", (0, rear_y - 0.02, z))

    # ---- export --------------------------------------------------------------
    def export(self):
        depsgraph = bpy.context.evaluated_depsgraph_get()
        combined = bmesh.new()
        slots = []
        for obj in self.parts:
            mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
            mesh.transform(obj.matrix_world)
            mat = obj.data.materials[0] if obj.data.materials else None
            if mat not in slots:
                slots.append(mat)
            index = slots.index(mat)
            for poly in mesh.polygons:
                poly.material_index = index
            combined.from_mesh(mesh)
            bpy.data.meshes.remove(mesh)
        for obj in self.parts:
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
            else:
                bpy.data.curves.remove(data)
        joined_mesh = bpy.data.meshes.new(self.item_id + "_mesh")
        combined.to_mesh(joined_mesh)
        combined.free()
        for mat in slots:
            joined_mesh.materials.append(mat)
        for poly in joined_mesh.polygons:
            poly.use_smooth = False
        joined = bpy.data.objects.new("FoldedCardboard", joined_mesh)
        bpy.context.scene.collection.objects.link(joined)
        os.makedirs(BLEND_DIR, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND_DIR, self.item_id + ".blend"), copy=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(GLB_DIR, self.item_id + ".glb"), export_format="GLB",
                                  use_selection=False, export_apply=True, export_yup=True)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(scene.collection.all_objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.curves, bpy.data.materials):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


# ---- weapon archetypes ---------------------------------------------------------

def frame(k, length, height, width, rear=-0.07):
    """Cardboard receiver with printed stripe and tape. Returns its front Y."""
    center_y = rear + length * 0.5
    k.box((width, length, height), (0, center_y, 0.0), k.m_kraft, bevel=0.004)
    k.box((width + 0.002, length * 0.78, height * 0.22), (0, center_y + length * 0.05, height * 0.18), k.m_accent)
    k.box((width * 0.7, length * 0.96, 0.006), (0, center_y, height * 0.5 + 0.003), k.m_cut)
    for y in (rear + length * 0.18, rear + length * 0.82):
        k.tape_band(y, 0.0, width, height)
    return rear + length


def grip(k, height=0.105, angle=-16, y=-0.02):
    k.box((0.034, 0.048, height), (0, y, -height * 0.55), k.m_dark, rot=(angle, 0, 0), bevel=0.006)
    k.box((0.036, 0.012, height * 0.8), (0, y - 0.024, -height * 0.55), k.m_tape, rot=(angle, 0, 0), bevel=0.002)
    k.torus(0.022, 0.0035, (0, y + 0.035, -0.045), k.m_dark, rot=(0, 90, 0))
    k.box((0.006, 0.010, 0.022), (0, y + 0.030, -0.040), k.m_accent, rot=(20, 0, 0), bevel=0)


def nozzle(k, front_y, z, barrel, radius, tip_radius):
    k.cyl(radius, barrel, (0, front_y + barrel * 0.5, z), k.m_steel, verts=16)
    k.cyl(radius * 1.25, 0.018, (0, front_y + barrel * 0.15, z), k.m_tape, verts=16)
    tip = front_y + barrel
    k.cyl(radius * 1.15, 0.034, (0, tip + 0.017, z), k.m_accent, radius2=tip_radius, verts=16)
    k.cyl(tip_radius * 0.6, 0.004, (0, tip + 0.035, z), k.m_water, verts=12, bevel=0)
    k.empty("PulseOrigin", (0, tip + 0.04, z))
    return tip


def stock(k, rear, length, height):
    k.box((0.028, length, 0.018), (0, rear - length * 0.5, 0.012), k.m_kraft)
    k.box((0.028, length * 0.9, 0.018), (0, rear - length * 0.5, -height + 0.012), k.m_kraft, rot=(-6, 0, 0))
    k.box((0.034, 0.02, height + 0.02), (0, rear - length, -height * 0.45), k.m_dark, bevel=0.005)
    k.box((0.030, 0.014, height * 0.9), (0, rear - length * 0.4, -height * 0.45), k.m_cut)


def build_pistol(k, spec):
    length = spec.get("length", 0.22)
    front = frame(k, length, 0.062, 0.042)
    grip(k)
    tip = nozzle(k, front, 0.006, spec.get("barrel", 0.05), 0.011, 0.007)
    tank_len = length * 0.55
    k.tank((0, -0.07 + length * 0.42, 0.058), spec.get("tank", 0.019), tank_len)
    k.hose([(0, -0.07 + length * 0.42 + tank_len * 0.5, 0.05), (0.0, front - 0.01, 0.045), (0, front + 0.01, 0.02)],
           0.004, k.m_accent)
    k.gauge((0.024, -0.07 + length * 0.25, 0.005), 0.012)
    if spec.get("heavy"):
        k.box((0.05, 0.05, 0.03), (0, front - 0.03, -0.035), k.m_steel)
        k.cyl(0.016, 0.06, (0, front - 0.03, -0.035), k.m_dark)
    if spec.get("long_mag"):
        k.box((0.028, 0.034, 0.075), (0, -0.04, -0.13), k.m_accent, rot=(-16, 0, 0))
    return tip


def build_smg(k, spec):
    length = spec.get("length", 0.30)
    front = frame(k, length, 0.07, 0.046)
    grip(k)
    nozzle(k, front, 0.004, spec.get("barrel", 0.07), 0.012, 0.008)
    drum_y = -0.07 + length * 0.62
    if spec.get("drum", True):
        k.tank((0, drum_y, -0.085), 0.034, 0.05, axis="X")
        k.hose([(0, drum_y, -0.05), (0.0, drum_y + 0.03, -0.02)], 0.005, k.m_accent)
    else:
        k.tank((0, drum_y, 0.062), 0.022, length * 0.6)
    k.box((0.03, 0.06, 0.035), (0, front - 0.04, -0.04), k.m_dark, rot=(10, 0, 0))  # fore grip
    k.gauge((0.026, -0.07 + length * 0.3, 0.01))
    k.box((0.024, 0.08, 0.012), (0, -0.11, 0.0), k.m_steel)  # wire stock
    k.box((0.03, 0.012, 0.06), (0, -0.155, -0.02), k.m_dark)


def build_shotgun(k, spec):
    length = spec.get("length", 0.36)
    front = frame(k, length, 0.074, 0.05)
    grip(k, angle=-22)
    twin = spec.get("twin", False)
    offsets = (-0.014, 0.014) if twin else (0.0,)
    for x in offsets:
        k.cyl(0.015, spec.get("barrel", 0.18), (x, front + 0.09, 0.012), k.m_steel)
        k.cyl(0.019, 0.04, (x, front + 0.18, 0.012), k.m_accent, radius2=0.024)
    k.empty("PulseOrigin", (0, front + 0.205, 0.012))
    k.cyl(0.021, 0.12, (0, front + 0.06, -0.025), k.m_dark, verts=12)  # pump slide
    for y in (front + 0.02, front + 0.06, front + 0.10):
        k.cyl(0.0225, 0.008, (0, y, -0.025), k.m_tape, verts=12)
    k.tank((0, -0.07 + length * 0.45, 0.068), 0.028, length * 0.7)
    k.gauge((0.03, -0.07 + length * 0.2, 0.012), 0.017)
    stock(k, -0.07, 0.14, 0.07)


def build_rifle(k, spec):
    length = spec.get("length", 0.40)
    front = frame(k, length, 0.075, 0.048)
    grip(k, angle=-14)
    tip = nozzle(k, front, 0.008, spec.get("barrel", 0.18), 0.012, 0.0085)
    k.box((0.04, 0.16, 0.04), (0, front + 0.06, -0.02), k.m_dark, bevel=0.005)  # handguard
    for y in (front + 0.01, front + 0.11):
        k.tape_band(y, -0.02, 0.04, 0.04)
    bottle_y = -0.07 + length * 0.55
    k.tank((0, bottle_y, -0.085), 0.026, 0.12, axis="Z")
    k.hose([(0, bottle_y, -0.03), (0.02, bottle_y + 0.04, 0.0), (0, front - 0.02, 0.03)], 0.0045, k.m_accent)
    k.gauge((0.028, -0.07 + length * 0.25, 0.015))
    stock(k, -0.07, 0.16, 0.08)
    if spec.get("scope"):
        k.scope(-0.07 + length * 0.18, -0.07 + length * 0.78, 0.085, tube=0.015, bell=0.023)
    else:
        k.box((0.012, 0.03, 0.025), (0, front - 0.03, 0.05), k.m_dark)  # iron sight
        k.box((0.012, 0.02, 0.02), (0, -0.04, 0.048), k.m_dark)


def build_sniper(k, spec):
    length = spec.get("length", 0.46)
    front = frame(k, length, 0.07, 0.046)
    grip(k, angle=-12)
    nozzle(k, front, 0.004, spec.get("barrel", 0.30), 0.0115, 0.007)
    k.cyl(0.02, 0.10, (0, front + 0.05, 0.004), k.m_kraft, radius2=0.014)  # shroud
    k.tank((0, -0.07 + length * 0.40, -0.06), 0.028, length * 0.62)
    k.hose([(0, front - 0.05, -0.06), (0.03, front, -0.03), (0, front + 0.03, 0.0)], 0.005, k.m_accent)
    k.cyl(0.006, 0.05, (0.035, -0.07 + length * 0.3, 0.02), k.m_steel, axis="X")  # pump bolt
    k.cyl(0.011, 0.016, (0.062, -0.07 + length * 0.3, 0.02), k.m_accent, axis="X")
    k.gauge((0.028, -0.07 + length * 0.15, -0.005), 0.017)
    for x in (-0.03, 0.03):  # bipod
        k.box((0.006, 0.006, 0.11), (x, front + 0.12, -0.06), k.m_steel, rot=(0, -12 if x < 0 else 12, 0), bevel=0)
    stock(k, -0.07, 0.20, 0.09)
    k.box((0.03, 0.08, 0.02), (0, -0.16, 0.035), k.m_cut)  # cheek rest
    k.scope(-0.07 + length * 0.10, -0.07 + length * 0.86, 0.088,
            tube=spec.get("tube", 0.017), bell=spec.get("bell", 0.028))


def build_knife(k, spec):
    k.box((0.03, 0.11, 0.032), (0, -0.02, 0), k.m_dark, bevel=0.006)
    k.box((0.034, 0.012, 0.05), (0, 0.04, 0), k.m_steel)
    k.box((0.006, 0.16, 0.034), (0, 0.125, 0.004), k.m_cut, bevel=0.001)
    k.box((0.0065, 0.15, 0.008), (0, 0.12, -0.01), k.m_accent, bevel=0)
    k.tape_band(-0.04, 0, 0.03, 0.032)
    k.empty("PulseOrigin", (0, 0.2, 0))


def build_balloon(k, spec):
    """Water grenade: cardboard cage around a water balloon."""
    k.cyl(0.05, 0.11, (0, 0, 0), k.m_water, axis="Z", verts=20)
    for z in (-0.05, 0.0, 0.05):
        k.torus(0.051, 0.006, (0, 0, z), k.m_kraft)
    for angle in range(0, 180, 45):
        k.box((0.004, 0.105, 0.12), (0, 0, 0), k.m_cut, rot=(0, 0, angle), bevel=0)
    k.cyl(0.018, 0.03, (0, 0, 0.07), k.m_accent, axis="Z")
    k.box((0.01, 0.05, 0.004), (0, 0.02, 0.087), k.m_steel, bevel=0)
    k.empty("PulseOrigin", (0, 0.06, 0))


def build_canister(k, spec):
    """Smoke / flash / decoy canisters share a body with different heads."""
    style = spec["style"]
    k.cyl(0.045, 0.13, (0, 0, 0), k.m_kraft, axis="Z", verts=20)
    k.cyl(0.0465, 0.04, (0, 0, 0.0), k.m_accent, axis="Z", verts=20)
    k.cyl(0.04, 0.012, (0, 0, 0.071), k.m_dark, axis="Z", verts=20)
    if style == "smoke":
        for angle in range(0, 360, 60):
            a = math.radians(angle)
            k.cyl(0.007, 0.01, (math.cos(a) * 0.025, math.sin(a) * 0.025, 0.078), k.m_liner, axis="Z")
    elif style == "flash":
        k.cyl(0.03, 0.02, (0, 0, 0.087), k.m_lens, axis="Z", verts=20)
        k.torus(0.032, 0.004, (0, 0, 0.087), k.m_steel)
    elif style == "decoy":
        # Rotating paint sprinkler with four coloured nozzles.
        k.cyl(0.012, 0.03, (0, 0, 0.09), k.m_steel, axis="Z")
        colors = ["#ff4fd8", "#39e6ff", "#c6ff3d", "#ff9a2e"]
        for index, angle in enumerate(range(0, 360, 90)):
            a = math.radians(angle)
            paint = material("Decoy paint %d" % index, hex_color(colors[index]), rough=0.3, emission=0.4)
            k.cyl(0.006, 0.05, (math.cos(a) * 0.025, math.sin(a) * 0.025, 0.1), paint, axis="X",
                  rot_extra=(0, 0, angle))
            k.cyl(0.009, 0.012, (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.1), paint, axis="X",
                  rot_extra=(0, 0, angle))
        for z in (-0.04, 0.04):
            k.box((0.094, 0.006, 0.01), (0, 0, z), k.m_tape, bevel=0)
    k.box((0.012, 0.06, 0.005), (0.047, 0.0, 0.03), k.m_steel, rot=(0, 90, 0), bevel=0)  # lever
    k.torus(0.012, 0.0025, (0.0, 0.0, 0.093 if style != "decoy" else 0.12), k.m_steel, rot=(90, 0, 0))
    k.empty("PulseOrigin", (0, 0.06, 0))


def build_core(k, spec):
    """Water core for the objective mode: pressurised drum in a folded cardboard cradle."""
    k.box((0.36, 0.26, 0.05), (0, 0, 0.025), k.m_kraft, bevel=0.01)
    for x in (-0.15, 0.15):
        k.box((0.03, 0.26, 0.2), (x, 0, 0.12), k.m_cut, bevel=0.006)
    k.tank((0, 0, 0.17), 0.11, 0.28, axis="X")
    for x in (-0.07, 0.07):
        k.torus(0.112, 0.008, (x, 0, 0.17), k.m_accent, rot=(0, 90, 0))
    k.gauge((0.0, -0.115, 0.26), 0.03)
    k.cyl(0.02, 0.05, (0, 0, 0.3), k.m_steel, axis="Z")
    k.cyl(0.03, 0.012, (0, 0, 0.33), k.m_accent, axis="Z")
    k.hose([(0.12, 0.0, 0.25), (0.2, 0.08, 0.2), (0.17, 0.12, 0.06)], 0.009, k.m_dark)
    k.box((0.07, 0.006, 0.05), (0, 0.131, 0.1), k.m_lens, bevel=0)  # timer screen
    k.empty("PulseOrigin", (0, 0, 0.36))


SPECS = [
    ("oddiy_impuls", "#50e0d1", build_pistol, {}),
    ("yelpin_p9", "#a5ebb4", build_pistol, {"length": 0.19, "tank": 0.016, "barrel": 0.04}),
    ("chiziq_p18", "#86b1f4", build_pistol, {"length": 0.23, "long_mag": True}),
    ("tasma_p6", "#efaa67", build_pistol, {"length": 0.25, "barrel": 0.09, "tank": 0.017}),
    ("ogir_impuls", "#f7889a", build_pistol, {"length": 0.25, "tank": 0.024, "heavy": True, "barrel": 0.06}),
    ("tez_impuls", "#ffba67", build_smg, {"length": 0.27}),
    ("qirra_m25", "#d2adf6", build_smg, {"length": 0.31, "drum": False}),
    ("yelvizak_m32", "#6fdcdf", build_smg, {"length": 0.30, "barrel": 0.05}),
    ("bukik_s12", "#e88761", build_shotgun, {}),
    ("juft_s2", "#e1c18b", build_shotgun, {"twin": True, "length": 0.32, "barrel": 0.16}),
    ("karton_karabin", "#97aff7", build_rifle, {}),
    ("qatlam_r30", "#f4b077", build_rifle, {"length": 0.44, "barrel": 0.2, "scope": True}),
    ("sarhad_r24", "#adbbec", build_rifle, {"length": 0.43, "barrel": 0.22, "scope": True}),
    ("nishon_l10", "#cee58a", build_sniper, {}),
    ("ufq_l5", "#e6afc3", build_sniper, {"length": 0.5, "barrel": 0.34, "tube": 0.019, "bell": 0.033}),
    ("karton_granata", "#ed9069", build_balloon, {}),
    ("tutun_qutisi", "#8eb2aa", build_canister, {"style": "smoke"}),
    ("yorug_chiroq", "#f2d67d", build_canister, {"style": "flash"}),
    ("rangli_sachratgich", "#ff4fd8", build_canister, {"style": "decoy"}),
    ("buklama_pichoq", "#ffd16a", build_knife, {}),
    ("suv_yadrosi", "#3fb6ff", build_core, {}),
]


def build_all(only=None):
    built = []
    for item_id, accent, builder, spec in SPECS:
        if only and item_id not in only:
            continue
        reset_scene()
        _materials.clear()
        kit = Kit(item_id, accent)
        builder(kit, spec)
        kit.export()
        built.append(item_id)
    return built


if __name__ == "__main__" or "ONLY" in globals():
    print("built:", build_all(globals().get("ONLY")))
