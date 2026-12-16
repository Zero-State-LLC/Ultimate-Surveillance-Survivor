"""Deterministic low-poly builder shared by the cast recipes. Runs inside Blender's Python.

Authoring space is the game's: X right, Y up, Z back, forward is -Z, metres. Geometry is
converted to Blender's Z-up space on commit, so the glTF exporter's +Y-up conversion lands
back in game space with no residual rotation. Colour is stored per face corner (linear) and
two material slots separate lit paint ("matte") from emissive practicals ("glow").
"""
import math

import bpy
from mathutils import Matrix, Vector

PALETTE = {
    # Civic Seam families. Values are sRGB hex; see docs/art/CHARACTER_DESIGN_BIBLE.md.
    "ink": "141a22", "navy": "26323f", "steel": "3a4754", "slate": "55626e", "fog": "8f9aa0",
    "char": "34373a", "olive": "5a6247", "coat": "4a5143", "ochre": "c9942f", "hide": "6a4a33",
    "bone": "cfc5ae", "stone": "a89f8c", "brick": "5e4540", "maroon": "6e2a2c", "teal": "3c6663",
    "brass": "a68449", "gold": "d29a37", "white": "d9d6cc", "red": "a83d39", "violet": "4b3e5c",
    # Emissive roles. Only these may go in the glow slot.
    "g_red": "ff4a44", "g_amber": "ffb648", "g_cyan": "45d8e6", "g_mint": "5cf2cf",
    "g_gold": "ffd070", "g_ivory": "fff0cb",
}


def srgb_to_linear(hex_code: str):
    out = []
    for i in (0, 2, 4):
        c = int(hex_code[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def to_blender(v) -> Vector:
    return Vector((v[0], -v[2], v[1]))


class Part:
    """One mesh object. Faces carry colour, material slot and an optional bone name."""

    def __init__(self, name: str):
        self.name = name
        self.verts = []
        self.faces = []      # (indices, colour key, bone)
        self.shade = 1.0

    def _color(self, key: str):
        r, g, b, a = srgb_to_linear(PALETTE[key])
        return (r * self.shade, g * self.shade, b * self.shade, a)

    def face(self, points, color: str, bone=None):
        base = len(self.verts)
        self.verts.extend(Vector(p) for p in points)
        self.faces.append((list(range(base, base + len(points))), color, bone))

    def _orient(self, start: int):
        """Every primitive here is convex: make each new face point away from the centroid."""
        used = [i for f in self.faces[start:] for i in f[0]]
        if not used:
            return
        centre = sum((self.verts[i] for i in used), Vector()) / len(used)
        for f in self.faces[start:]:
            pts = [self.verts[i] for i in f[0]]
            normal = Vector()
            for k in range(len(pts)):
                a, b = pts[k], pts[(k + 1) % len(pts)]
                normal += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            middle = sum(pts, Vector()) / len(pts)
            if normal.dot(middle - centre) < 0:
                f[0].reverse()

    def frustum(self, a, b, r0, r1, color, sides=8, bone=None, cap=True, squash=1.0, up=(0, 0, 1), spin=0.0):
        """Faceted tube from a to b. r0/r1 are radii; squash flattens the second axis."""
        start = len(self.faces)
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        ref = Vector(up)
        if abs(axis.dot(ref)) > 0.95:
            ref = Vector((1, 0, 0))
        u = axis.cross(ref).normalized()
        w = axis.cross(u).normalized()
        ring = lambda c, r: [c + (u * math.cos(spin + i * math.tau / sides) + w * math.sin(spin + i * math.tau / sides) * squash) * r
                             for i in range(sides)]
        lo, hi = ring(a, r0), ring(b, r1)
        for i in range(sides):
            j = (i + 1) % sides
            self.face([lo[i], lo[j], hi[j], hi[i]], color, bone)
        if cap:
            if r1 > 1e-5:
                self.face(hi, color, bone)
            if r0 > 1e-5:
                self.face(list(reversed(lo)), color, bone)
        self._orient(start)

    def prism(self, center, size, color, taper=1.0, bevel=0.72, bone=None, pitch=0.0, yaw=0.0):
        """The house octagonal block: size is the full extent, taper scales the top."""
        start = len(self.faces)
        c = Vector(center)
        rot = Matrix.Rotation(yaw, 3, "Y") @ Matrix.Rotation(pitch, 3, "X")
        h = Vector((0, size[1] * 0.5, 0))
        ring = [(1, bevel), (bevel, 1), (-bevel, 1), (-1, bevel), (-1, -bevel), (-bevel, -1), (bevel, -1), (1, -bevel)]
        lo = [c + rot @ (Vector((p[0] * size[0] * 0.5, 0, p[1] * size[2] * 0.5)) - h) for p in ring]
        hi = [c + rot @ (Vector((p[0] * size[0] * 0.5 * taper, 0, p[1] * size[2] * 0.5 * taper)) + h) for p in ring]
        for i in range(8):
            j = (i + 1) % 8
            self.face([lo[j], lo[i], hi[i], hi[j]], color, bone)
        self.face(list(reversed(hi)), color, bone)
        self.face(lo, color, bone)
        self._orient(start)

    def box(self, center, size, color, bone=None, pitch=0.0, yaw=0.0, roll=0.0):
        start = len(self.faces)
        c = Vector(center)
        rot = Matrix.Rotation(yaw, 3, "Y") @ Matrix.Rotation(pitch, 3, "X") @ Matrix.Rotation(roll, 3, "Z")
        x, y, z = (s * 0.5 for s in size)
        p = [c + rot @ Vector(v) for v in ((-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
                                           (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z))]
        for quad in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)):
            self.face([p[i] for i in quad], color, bone)
        self._orient(start)

    def panel(self, a, b, c, d, color, bone=None, thickness=0.012):
        """Thin two-sided quad (cloth, flaps, blades). Extruded so it survives backface culling."""
        start = len(self.faces)
        a, b, c, d = (Vector(v) for v in (a, b, c, d))
        n = (b - a).cross(d - a).normalized() * thickness
        self.face([a, b, c, d], color, bone)
        self.face([d + n, c + n, b + n, a + n], color, bone)
        for p, q in ((a, b), (b, c), (c, d), (d, a)):
            self.face([q, p, p + n, q + n], color, bone)
        self._orient(start)

    def lattice(self, a, b, r0, r1, color, alt=None, bays=4, bone=None):
        """Four-post tapering truss with cross braces. alt colours alternate bays (aviation paint)."""
        a, b = Vector(a), Vector(b)
        for k in range(bays):
            t0, t1 = k / bays, (k + 1) / bays
            p0, p1 = a.lerp(b, t0), a.lerp(b, t1)
            ra, rb = r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1
            tint = alt if (alt and k % 2) else color
            corners = lambda p, r: [p + Vector((sx * r, 0, sz * r)) for sx, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
            lo, hi = corners(p0, ra), corners(p1, rb)
            for i in range(4):
                self.frustum(lo[i], hi[i], 0.012, 0.012, tint, sides=4, bone=bone, cap=False)
                self.frustum(lo[i], hi[(i + 1) % 4], 0.008, 0.008, tint, sides=3, bone=bone, cap=False)
                self.frustum(hi[i], hi[(i + 1) % 4], 0.008, 0.008, tint, sides=3, bone=bone, cap=False)

    def commit(self, collection, origin=(0, 0, 0), parent=None, armature=None):
        """Create the Blender object. origin is the pivot in game space."""
        pivot = Vector(origin)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([to_blender(v - pivot) for v in self.verts], [], [f[0] for f in self.faces])
        mesh.materials.append(material("matte"))
        mesh.materials.append(material("glow"))
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        for poly, (_, key, _) in zip(mesh.polygons, self.faces):
            poly.material_index = 1 if key.startswith("g_") else 0
            poly.use_smooth = False
            rgba = self._color(key)
            for loop in poly.loop_indices:
                layer.data[loop].color = rgba
        mesh.color_attributes.active_color = layer
        mesh.color_attributes.render_color_index = 0
        mesh.update()
        mesh.validate()
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        obj.location = to_blender(pivot if parent is None else pivot - Vector(parent["pivot"]))
        obj["pivot"] = tuple(pivot)
        if parent is not None:
            obj.parent = parent
        if armature is not None:
            groups = {}
            for indices, _, bone in self.faces:
                name = bone or "hips"
                if name not in groups:
                    groups[name] = obj.vertex_groups.new(name=name)
                groups[name].add(indices, 1.0, "REPLACE")
            modifier = obj.modifiers.new("Armature", "ARMATURE")
            modifier.object = armature
            obj.parent = armature
            obj.location = (0, 0, 0)
        return obj


_materials = {}


def material(name: str):
    if name not in _materials:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Color"
        links.new(attr.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 0.72
        shader.inputs["Metallic"].default_value = 0.0
        if name == "glow":
            links.new(attr.outputs["Color"], shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value = 3.0
        _materials[name] = mat
    return _materials[name]


def reset_scene(fps=60):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    scene = bpy.context.scene
    scene.render.fps = fps
    scene.unit_settings.system = "METRIC"
    return scene


def stats(objects):
    out = {}
    for obj in objects:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        out[obj.name] = {
            "vertices": len(mesh.vertices),
            "triangles": sum(len(p.vertices) - 2 for p in mesh.polygons),
            "glow_faces": sum(1 for p in mesh.polygons if p.material_index == 1),
        }
    return out
