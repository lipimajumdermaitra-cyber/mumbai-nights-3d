"""Blender 4.2+ procedural PBR asset generator for Mumbai Nights 3D.

Exports clean .glb models into assets/models/ for Godot 4 Mobile:
  - kaali_peeli_taxi.glb
  - auto_rickshaw.glb
  - mumbai_building_a.glb
  - mumbai_building_b.glb
  - street_lamp.glb
  - tetrapod.glb
  - palm_tree.glb
"""

import bpy
import math
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent / "models"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgb, metal=0.0, rough=0.35, emit=None, emit_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if emit is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def box(name, loc, dims, mat, bevel=0.04, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    if bevel > 0:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 3
        b.limit_method = "ANGLE"
    return ob


def cyl(name, loc, r, depth, mat, verts=28, rot=(0, 0, 0), top=None):
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts, radius1=r, radius2=r if top is None else top,
        depth=depth, location=loc, rotation=rot
    )
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = len(p.vertices) <= 4
    return ob


def export_glb(filename):
    path = OUT_DIR / filename
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {path} ({path.stat().st_size} bytes)")


def build_wheel(name, loc, radius, width, rubber, rim):
    x, y, z = loc
    cyl(name + "_tire", (x, y, z), radius, width, rubber, verts=24, rot=(0, math.pi / 2, 0))
    cyl(name + "_rim", (x, y, z), radius * 0.58, width + 0.02, rim, verts=18, rot=(0, math.pi / 2, 0))


def build_kaali_peeli_taxi():
    clear_scene()
    black = make_mat("TaxiBlack", (0.04, 0.042, 0.048), metal=0.65, rough=0.18)
    yellow = make_mat("TaxiYellow", (0.96, 0.72, 0.05), metal=0.35, rough=0.22)
    chrome = make_mat("Chrome", (0.88, 0.90, 0.94), metal=0.98, rough=0.14)
    glass = make_mat("TintedGlass", (0.05, 0.08, 0.12), metal=0.25, rough=0.06)
    rubber = make_mat("Rubber", (0.05, 0.05, 0.055), metal=0.0, rough=0.82)
    head = make_mat("Headlight", (1.0, 0.92, 0.70), emit=(1.0, 0.90, 0.62), emit_strength=6.5)
    tail = make_mat("Taillight", (1.0, 0.12, 0.08), emit=(1.0, 0.10, 0.06), emit_strength=5.5)

    # Lower black chassis (facing -Y)
    box("Chassis", (0, 0, 0.62), (1.72, 4.10, 0.62), black, bevel=0.08)
    # Hood slightly raised & trunk
    box("Hood", (0, -1.25, 0.94), (1.58, 1.35, 0.14), black, bevel=0.05)
    box("Trunk", (0, 1.48, 0.94), (1.56, 0.92, 0.14), black, bevel=0.05)
    # Iconic yellow cabin roof & upper pillars
    box("Cabin", (0, 0.08, 1.24), (1.46, 2.02, 0.62), yellow, bevel=0.09)
    # Windshield & rear glass
    box("Windshield", (0, -0.94, 1.24), (1.32, 0.06, 0.44), glass, bevel=0.01, rot=(math.radians(14), 0, 0))
    box("RearGlass", (0, 1.09, 1.24), (1.30, 0.06, 0.44), glass, bevel=0.01, rot=(math.radians(-14), 0, 0))
    # Side windows
    box("SideWinL", (-0.74, 0.08, 1.25), (0.04, 1.66, 0.40), glass, bevel=0.008)
    box("SideWinR", (0.74, 0.08, 1.25), (0.04, 1.66, 0.40), glass, bevel=0.008)
    # Yellow roof taxi sign
    box("TaxiSign", (0, -0.10, 1.64), (0.58, 0.22, 0.16), yellow, bevel=0.025)
    box("TaxiSignGlow", (0, -0.21, 1.64), (0.48, 0.03, 0.11), head, bevel=0.005)
    # Chrome bumpers
    box("FrontBumper", (0, -2.10, 0.42), (1.76, 0.16, 0.14), chrome, bevel=0.03)
    box("RearBumper", (0, 2.10, 0.42), (1.76, 0.16, 0.14), chrome, bevel=0.03)
    # Front grille
    box("Grille", (0, -2.06, 0.66), (0.92, 0.05, 0.22), chrome, bevel=0.01)
    # Headlights & taillights + side mirrors + wipers + number plate
    for sx in (-0.64, 0.64):
        cyl("HL", (sx, -2.07, 0.68), 0.13, 0.08, head, verts=20, rot=(math.pi / 2, 0, 0))
        box("TL", (sx, 2.06, 0.68), (0.28, 0.08, 0.13), tail, bevel=0.015)
        box("Mirror", (sx * 1.38, -0.78, 1.06), (0.18, 0.10, 0.11), chrome, bevel=0.02)
    box("PlateF", (0, -2.14, 0.50), (0.48, 0.04, 0.13), yellow, bevel=0.008)
    box("PlateR", (0, 2.14, 0.50), (0.48, 0.04, 0.13), yellow, bevel=0.008)
    # Subtle chrome roof luggage rack
    for sx in (-0.52, 0.52):
        cyl("RackSide", (sx, 0.35, 1.59), 0.022, 1.15, chrome, verts=10, rot=(math.pi / 2, 0, 0))
    for sy in (-0.15, 0.35, 0.85):
        cyl("RackBar", (0, sy, 1.59), 0.02, 1.04, chrome, verts=10, rot=(0, math.pi / 2, 0))
    # 4 wheels
    for sx in (-0.82, 0.82):
        for sy in (-1.28, 1.28):
            build_wheel(f"W_{sx}_{sy}", (sx, sy, 0.34), 0.34, 0.24, rubber, chrome)
    export_glb("kaali_peeli_taxi.glb")


def build_auto_rickshaw():
    clear_scene()
    black = make_mat("AutoBlack", (0.04, 0.042, 0.046), metal=0.55, rough=0.22)
    yellow = make_mat("AutoYellow", (0.96, 0.72, 0.04), metal=0.20, rough=0.28)
    green = make_mat("AutoGreen", (0.06, 0.38, 0.18), metal=0.35, rough=0.26)
    chrome = make_mat("Chrome", (0.85, 0.88, 0.92), metal=0.96, rough=0.18)
    glass = make_mat("Glass", (0.08, 0.12, 0.16), metal=0.2, rough=0.06)
    rubber = make_mat("Rubber", (0.05, 0.05, 0.055), metal=0.0, rough=0.84)
    head = make_mat("Headlight", (1.0, 0.92, 0.68), emit=(1.0, 0.90, 0.60), emit_strength=7.0)
    tail = make_mat("Taillight", (1.0, 0.12, 0.08), emit=(1.0, 0.10, 0.06), emit_strength=5.5)

    # Rear passenger tub (green/black Mumbai/metro vibe) + yellow canopy
    box("RearTub", (0, 0.36, 0.56), (1.32, 1.56, 0.56), black, bevel=0.06)
    box("FrontNose", (0, -0.78, 0.64), (0.88, 0.72, 0.72), green, bevel=0.08)
    # Yellow roof canopy
    box("Canopy", (0, 0.22, 1.58), (1.30, 1.78, 0.22), yellow, bevel=0.08)
    # Side roof rails
    for sx in (-0.60, 0.60):
        cyl("PostF", (sx, -0.58, 1.15), 0.032, 0.88, chrome, verts=12)
        cyl("PostR", (sx, 1.05, 1.15), 0.032, 0.88, chrome, verts=12)
    # Windshield
    box("Windshield", (0, -0.72, 1.24), (1.10, 0.05, 0.56), glass, bevel=0.01, rot=(math.radians(10), 0, 0))
    # Rear yellow bumper bar & tail lights
    box("RearPanel", (0, 1.12, 1.05), (1.28, 0.12, 0.88), yellow, bevel=0.04)
    for sx in (-0.46, 0.46):
        box("TL", (sx, 1.18, 0.58), (0.18, 0.06, 0.11), tail, bevel=0.01)
    # Single glowing headlight + front fender + handlebars + passenger seat
    cyl("HL", (0, -1.16, 0.74), 0.13, 0.09, head, verts=20, rot=(math.pi / 2, 0, 0))
    box("Fender", (0, -0.94, 0.56), (0.28, 0.54, 0.14), yellow, bevel=0.04)
    cyl("Handlebar", (0, -0.60, 0.96), 0.028, 0.78, chrome, verts=10, rot=(0, math.pi / 2, 0))
    box("SeatBase", (0, 0.62, 0.64), (1.06, 0.52, 0.18), black, bevel=0.04)
    box("SeatBack", (0, 0.88, 0.96), (1.06, 0.14, 0.56), black, bevel=0.04)
    # 3 wheels: 1 front, 2 rear
    build_wheel("W_Front", (0, -0.92, 0.26), 0.26, 0.16, rubber, chrome)
    build_wheel("W_RL", (-0.64, 0.68, 0.26), 0.26, 0.18, rubber, chrome)
    build_wheel("W_RR", (0.64, 0.68, 0.26), 0.26, 0.18, rubber, chrome)
    export_glb("auto_rickshaw.glb")


def build_mumbai_building_a():
    clear_scene()
    concrete = make_mat("ArtDecoConcrete", (0.28, 0.25, 0.22), rough=0.72)
    trim = make_mat("Trim", (0.18, 0.16, 0.15), rough=0.58)
    win_warm = make_mat("WinWarm", (1.0, 0.78, 0.42), emit=(1.0, 0.72, 0.34), emit_strength=2.8)
    win_cool = make_mat("WinCool", (0.42, 0.76, 0.96), emit=(0.35, 0.68, 0.94), emit_strength=2.2)
    neon_teal = make_mat("NeonTeal", (0.12, 0.95, 0.88), emit=(0.12, 0.95, 0.88), emit_strength=5.2)

    w, d, h = 10.5, 9.5, 19.0
    box("MainBody", (0, 0, h * 0.5), (w, d, h), concrete, bevel=0.08)
    # Rooftop parapet & cornice ledges
    for z in (4.2, 8.6, 13.0, 17.4, h):
        box(f"Ledge_{z}", (0, 0, z), (w + 0.55, d + 0.55, 0.36), trim, bevel=0.04)
    # Ground-floor neon shop sign
    box("Awning", (0, -d * 0.5 - 0.55, 3.8), (w * 0.85, 1.1, 0.18), trim, bevel=0.03)
    box("ShopNeon", (0, -d * 0.5 - 0.18, 4.55), (w * 0.58, 0.12, 0.48), neon_teal, bevel=0.02)
    # Lit window grid on front & back
    for fy in (-1, 1):
        for r in range(4):
            z = 6.2 + r * 3.1
            for c in range(4):
                x = -3.6 + c * 2.4
                m = win_warm if (r + c) % 3 != 0 else win_cool
                if (r * 5 + c) % 4 == 1:
                    continue
                box(f"Win_{fy}_{r}_{c}", (x, fy * (d * 0.5 + 0.04), z), (1.35, 0.08, 1.65), m, bevel=0.02)
    # Rooftop water tank & AC units + balconies
    cyl("WaterTank", (-2.6, 1.2, h + 1.05), 1.05, 1.9, trim, verts=16)
    for r in range(4):
        z = 5.4 + r * 3.1
        box(f"BalcSlab_{r}", (0, -d * 0.5 - 0.42, z), (w * 0.76, 0.85, 0.16), trim, bevel=0.02)
        box(f"BalcRail_{r}", (0, -d * 0.5 - 0.80, z + 0.52), (w * 0.76, 0.08, 0.88), trim, bevel=0.01)
        if r % 2 == 0:
            box(f"AC_{r}", (3.4, -d * 0.5 - 0.28, z + 0.55), (0.72, 0.36, 0.48), trim, bevel=0.02)
    export_glb("mumbai_building_a.glb")


def build_mumbai_building_b():
    clear_scene()
    glass_dark = make_mat("TowerGlass", (0.04, 0.07, 0.12), metal=0.82, rough=0.14)
    frame = make_mat("TowerFrame", (0.14, 0.16, 0.20), metal=0.65, rough=0.36)
    win_band = make_mat("OfficeLight", (0.85, 0.78, 0.58), emit=(0.95, 0.78, 0.48), emit_strength=2.1)
    crown = make_mat("CrownNeon", (1.0, 0.28, 0.58), emit=(1.0, 0.26, 0.54), emit_strength=5.8)

    w, d, h = 11.5, 11.0, 32.0
    box("Tower", (0, 0, h * 0.5), (w, d, h), glass_dark, bevel=0.08)
    # Corner piers
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("Pier", (sx * w * 0.49, sy * d * 0.49, h * 0.5), (0.65, 0.65, h), frame, bevel=0.04)
    # Glowing floor strips
    for z in range(5, 30, 3):
        if z % 6 == 2:
            continue
        box(f"Band_{z}", (0, 0, z), (w + 0.12, d + 0.12, 0.62), win_band, bevel=0.02)
    # Rooftop neon crown ring
    box("Crown", (0, 0, h - 0.5), (w + 0.35, d + 0.35, 0.55), crown, bevel=0.04)
    export_glb("mumbai_building_b.glb")


def build_street_lamp():
    clear_scene()
    steel = make_mat("LampSteel", (0.16, 0.18, 0.21), metal=0.88, rough=0.32)
    bulb = make_mat("SodiumBulb", (1.0, 0.72, 0.28), emit=(1.0, 0.70, 0.24), emit_strength=8.5)
    cyl("Base", (0, 0, 0.35), 0.22, 0.70, steel, verts=16)
    cyl("Pole", (0, 0, 3.35), 0.085, 5.6, steel, verts=16)
    box("Arm", (0, -0.75, 6.08), (0.11, 1.55, 0.10), steel, bevel=0.02)
    box("Housing", (0, -1.48, 6.06), (0.34, 0.56, 0.14), steel, bevel=0.02)
    box("Lens", (0, -1.48, 5.98), (0.28, 0.46, 0.04), bulb, bevel=0.005)
    export_glb("street_lamp.glb")


def build_tetrapod():
    clear_scene()
    concrete = make_mat("WetConcrete", (0.20, 0.21, 0.23), rough=0.62)
    # Iconic 4-legged Marine Drive concrete tetrapod
    dirs = [
        (0, 0, 1),
        (0.94, 0, -0.33),
        (-0.47, 0.81, -0.33),
        (-0.47, -0.81, -0.33),
    ]
    for i, (dx, dy, dz) in enumerate(dirs):
        rot_x = math.atan2(dy, dz)
        rot_y = math.atan2(dx, math.hypot(dy, dz))
        cyl(f"Leg_{i}", (dx * 0.55, dy * 0.55, 0.72 + dz * 0.55), 0.34, 1.45, concrete, verts=12, rot=(-rot_x, rot_y, 0), top=0.22)
    export_glb("tetrapod.glb")


def build_palm_tree():
    clear_scene()
    bark = make_mat("PalmBark", (0.24, 0.17, 0.11), rough=0.86)
    leaf = make_mat("PalmLeaf", (0.09, 0.28, 0.12), rough=0.52)
    cyl("Trunk1", (0, 0, 1.6), 0.26, 3.2, bark, verts=12, top=0.20, rot=(0.06, 0.04, 0))
    cyl("Trunk2", (0.18, -0.16, 4.4), 0.19, 3.0, bark, verts=12, top=0.14, rot=(0.09, 0.08, 0))
    top = (0.36, -0.32, 5.85)
    for i in range(8):
        ang = i * (2 * math.pi / 8)
        fx = top[0] + math.cos(ang) * 1.15
        fy = top[1] + math.sin(ang) * 1.15
        fz = top[2] - 0.12
        box(f"Frond_{i}", (fx, fy, fz), (2.25, 0.42, 0.06), leaf, bevel=0.015, rot=(0, 0.35, ang))
    export_glb("palm_tree.glb")


def build_bus_stop():
    clear_scene()
    steel = make_mat("BusSteel", (0.14, 0.16, 0.19), metal=0.88, rough=0.30)
    red = make_mat("BestRed", (0.78, 0.12, 0.10), metal=0.35, rough=0.28)
    glass = make_mat("BusGlass", (0.12, 0.22, 0.28), metal=0.25, rough=0.08)
    glow = make_mat("RouteGlow", (1.0, 0.84, 0.42), emit=(1.0, 0.82, 0.36), emit_strength=5.5)
    for sx in (-2.1, 2.1):
        cyl("Post", (sx, 0.65, 1.45), 0.08, 2.9, steel, verts=14)
    box("Roof", (0, 0.0, 2.92), (4.8, 1.95, 0.18), red, bevel=0.04)
    box("BackPanel", (0, 0.78, 1.45), (4.1, 0.08, 2.15), glass, bevel=0.01)
    box("Bench", (0, 0.35, 0.52), (3.4, 0.48, 0.12), steel, bevel=0.02)
    box("RouteSign", (0, -0.92, 2.75), (2.4, 0.10, 0.36), glow, bevel=0.01)
    export_glb("bus_stop.glb")


def build_sea_railing():
    clear_scene()
    concrete = make_mat("RailConcrete", (0.24, 0.25, 0.27), rough=0.68)
    iron = make_mat("RailIron", (0.12, 0.14, 0.16), metal=0.82, rough=0.38)
    for sx in (-2.0, 2.0):
        box(f"Post_{sx}", (sx, 0, 0.58), (0.24, 0.24, 1.16), concrete, bevel=0.02)
    box("RailTop", (0, 0, 1.02), (4.2, 0.07, 0.07), iron, bevel=0.01)
    box("RailMid", (0, 0, 0.62), (4.2, 0.05, 0.05), iron, bevel=0.01)
    export_glb("sea_railing.glb")


if __name__ == "__main__":
    build_kaali_peeli_taxi()
    build_auto_rickshaw()
    build_mumbai_building_a()
    build_mumbai_building_b()
    build_street_lamp()
    build_tetrapod()
    build_palm_tree()
    build_bus_stop()
    build_sea_railing()
    print("All Mumbai 3D assets exported successfully!")
