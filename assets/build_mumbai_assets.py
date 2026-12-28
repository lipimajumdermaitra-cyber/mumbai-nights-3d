"""Blender 4.2+ procedural PBR asset generator for Mumbai Open World (Mumbai Nights 3D).

Exports clean, beveled, mobile-optimized .glb models into assets/models/ for Godot 4.3 Mobile:
  Vehicles:
    - kaali_peeli_taxi.glb
    - auto_rickshaw.glb
    - best_bus.glb
    - motorcycle.glb
  Architecture & Landmarks:
    - mumbai_building_a.glb   (Art-Deco heritage apartment + balconies + neon shopfront)
    - mumbai_building_b.glb   (Modern commercial glass tower + rooftop crown)
    - mumbai_building_c.glb   (Fort/CST Victorian Gothic heritage block + colonnade + dome)
    - mumbai_building_d.glb   (Worli/Bandra luxury high-rise + glass balconies + rooftop antennas)
    - mumbai_building_e.glb   (Dharavi/market chawl + tin awnings + pipes + shop signs)
    - gateway_of_india.glb    (Iconic Indo-Saracenic Gateway of India arch landmark)
  Street Furniture & Nature:
    - street_lamp.glb
    - tetrapod.glb
    - palm_tree.glb           (Curved multi-segment trunk + arched fronds + coconuts)
    - roadside_tree.glb       (Tropical rain-tree with branching trunk & layered canopy)
    - bus_stop.glb
    - sea_railing.glb
    - street_stall.glb        (Roadside chai/vada-pav stall)
    - traffic_signal.glb      (3-aspect Mumbai traffic signal)
"""

import bpy
import math
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent / "models"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgb, metal=0.0, rough=0.42, emit=None, emit_strength=0.0):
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


def box(name, loc, dims, mat, bevel=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    if bevel > 0:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    return ob


def cyl(name, loc, r, depth, mat, verts=20, rot=(0, 0, 0), top=None):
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


def sphere(name, loc, r, mat, segs=16, rings=10, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = True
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
    cyl(name + "_tire", (x, y, z), radius, width, rubber, verts=20, rot=(0, math.pi / 2, 0))
    cyl(name + "_rim", (x, y, z), radius * 0.58, width + 0.02, rim, verts=14, rot=(0, math.pi / 2, 0))
    cyl(name + "_hub", (x, y, z), radius * 0.22, width + 0.04, rim, verts=10, rot=(0, math.pi / 2, 0))


def build_kaali_peeli_taxi():
    clear_scene()
    black = make_mat("TaxiBlack", (0.04, 0.042, 0.048), metal=0.65, rough=0.18)
    yellow = make_mat("TaxiYellow", (0.96, 0.72, 0.05), metal=0.35, rough=0.22)
    chrome = make_mat("Chrome", (0.88, 0.90, 0.94), metal=0.98, rough=0.14)
    glass = make_mat("TintedGlass", (0.05, 0.08, 0.12), metal=0.25, rough=0.06)
    rubber = make_mat("Rubber", (0.05, 0.05, 0.055), metal=0.0, rough=0.82)
    head = make_mat("Headlight", (1.0, 0.92, 0.70), emit=(1.0, 0.90, 0.62), emit_strength=6.5)
    tail = make_mat("Taillight", (1.0, 0.12, 0.08), emit=(1.0, 0.10, 0.06), emit_strength=5.5)

    box("Chassis", (0, 0, 0.62), (1.72, 4.10, 0.62), black, bevel=0.08)
    box("Hood", (0, -1.25, 0.94), (1.58, 1.35, 0.14), black, bevel=0.05)
    box("Trunk", (0, 1.48, 0.94), (1.56, 0.92, 0.14), black, bevel=0.05)
    box("Cabin", (0, 0.08, 1.24), (1.46, 2.02, 0.62), yellow, bevel=0.09)
    box("Windshield", (0, -0.94, 1.24), (1.32, 0.06, 0.44), glass, bevel=0.01, rot=(math.radians(14), 0, 0))
    box("RearGlass", (0, 1.09, 1.24), (1.30, 0.06, 0.44), glass, bevel=0.01, rot=(math.radians(-14), 0, 0))
    box("SideWinL", (-0.74, 0.08, 1.25), (0.04, 1.66, 0.40), glass, bevel=0.008)
    box("SideWinR", (0.74, 0.08, 1.25), (0.04, 1.66, 0.40), glass, bevel=0.008)
    box("PillarMidL", (-0.74, 0.08, 1.25), (0.06, 0.10, 0.44), yellow, bevel=0.006)
    box("PillarMidR", (0.74, 0.08, 1.25), (0.06, 0.10, 0.44), yellow, bevel=0.006)
    box("TaxiSign", (0, -0.10, 1.64), (0.58, 0.22, 0.16), yellow, bevel=0.025)
    box("TaxiSignGlow", (0, -0.21, 1.64), (0.48, 0.03, 0.11), head, bevel=0.005)
    box("FrontBumper", (0, -2.10, 0.42), (1.76, 0.16, 0.14), chrome, bevel=0.03)
    box("RearBumper", (0, 2.10, 0.42), (1.76, 0.16, 0.14), chrome, bevel=0.03)
    box("Grille", (0, -2.06, 0.66), (0.92, 0.05, 0.22), chrome, bevel=0.01)
    for sx in (-0.64, 0.64):
        cyl("HL", (sx, -2.07, 0.68), 0.13, 0.08, head, verts=16, rot=(math.pi / 2, 0, 0))
        box("TL", (sx, 2.06, 0.68), (0.28, 0.08, 0.13), tail, bevel=0.015)
        box("Mirror", (sx * 1.38, -0.78, 1.06), (0.18, 0.10, 0.11), chrome, bevel=0.02)
    box("PlateF", (0, -2.14, 0.50), (0.48, 0.04, 0.13), yellow, bevel=0.008)
    box("PlateR", (0, 2.14, 0.50), (0.48, 0.04, 0.13), yellow, bevel=0.008)
    for sx in (-0.52, 0.52):
        cyl("RackSide", (sx, 0.35, 1.59), 0.022, 1.15, chrome, verts=8, rot=(math.pi / 2, 0, 0))
    for sy in (-0.15, 0.35, 0.85):
        cyl("RackBar", (0, sy, 1.59), 0.02, 1.04, chrome, verts=8, rot=(0, math.pi / 2, 0))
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

    box("RearTub", (0, 0.36, 0.56), (1.32, 1.56, 0.56), black, bevel=0.06)
    box("FrontNose", (0, -0.78, 0.64), (0.88, 0.72, 0.72), green, bevel=0.08)
    box("Canopy", (0, 0.22, 1.58), (1.30, 1.78, 0.22), yellow, bevel=0.08)
    for sx in (-0.60, 0.60):
        cyl("PostF", (sx, -0.58, 1.15), 0.032, 0.88, chrome, verts=10)
        cyl("PostR", (sx, 1.05, 1.15), 0.032, 0.88, chrome, verts=10)
    box("Windshield", (0, -0.72, 1.24), (1.10, 0.05, 0.56), glass, bevel=0.01, rot=(math.radians(10), 0, 0))
    box("RearPanel", (0, 1.12, 1.05), (1.28, 0.12, 0.88), yellow, bevel=0.04)
    for sx in (-0.46, 0.46):
        box("TL", (sx, 1.18, 0.58), (0.18, 0.06, 0.11), tail, bevel=0.01)
    cyl("HL", (0, -1.16, 0.74), 0.13, 0.09, head, verts=16, rot=(math.pi / 2, 0, 0))
    box("Fender", (0, -0.94, 0.56), (0.28, 0.54, 0.14), yellow, bevel=0.04)
    cyl("Handlebar", (0, -0.60, 0.96), 0.028, 0.78, chrome, verts=8, rot=(0, math.pi / 2, 0))
    box("SeatBase", (0, 0.62, 0.64), (1.06, 0.52, 0.18), black, bevel=0.04)
    box("SeatBack", (0, 0.88, 0.96), (1.06, 0.14, 0.56), black, bevel=0.04)
    build_wheel("W_Front", (0, -0.92, 0.26), 0.26, 0.16, rubber, chrome)
    build_wheel("W_RL", (-0.64, 0.68, 0.26), 0.26, 0.18, rubber, chrome)
    build_wheel("W_RR", (0.64, 0.68, 0.26), 0.26, 0.18, rubber, chrome)
    export_glb("auto_rickshaw.glb")


def build_best_bus():
    clear_scene()
    red = make_mat("BestRed", (0.78, 0.09, 0.08), metal=0.28, rough=0.26)
    cream = make_mat("BestCream", (0.90, 0.86, 0.76), metal=0.12, rough=0.38)
    dark = make_mat("BusDark", (0.08, 0.09, 0.11), metal=0.5, rough=0.45)
    glass = make_mat("BusGlass", (0.07, 0.12, 0.18), metal=0.35, rough=0.06)
    rubber = make_mat("Rubber", (0.05, 0.05, 0.055), rough=0.84)
    chrome = make_mat("Chrome", (0.86, 0.88, 0.92), metal=0.95, rough=0.16)
    head = make_mat("Head", (1.0, 0.92, 0.70), emit=(1.0, 0.90, 0.62), emit_strength=6.5)
    tail = make_mat("Tail", (1.0, 0.12, 0.08), emit=(1.0, 0.10, 0.06), emit_strength=5.5)
    route = make_mat("RouteLED", (1.0, 0.78, 0.18), emit=(1.0, 0.74, 0.12), emit_strength=5.0)

    box("Body", (0, 0, 1.55), (2.48, 8.8, 2.35), red, bevel=0.10)
    box("Stripe", (0, 0, 1.28), (2.52, 8.82, 0.24), cream, bevel=0.02)
    box("Roof", (0, 0, 2.78), (2.44, 8.70, 0.18), cream, bevel=0.06)
    box("ACUnit", (0, -0.6, 2.98), (1.4, 2.2, 0.28), dark, bevel=0.04)
    box("Windshield", (0, -4.42, 1.98), (2.22, 0.08, 0.92), glass, bevel=0.01)
    box("RouteBox", (0, -4.41, 2.58), (1.52, 0.08, 0.26), route, bevel=0.01)
    for sy in (-3.0, -1.5, 0.0, 1.5, 3.0):
        for sx in (-1.25, 1.25):
            box(f"Win_{sx}_{sy}", (sx, sy, 2.02), (0.06, 1.22, 0.78), glass, bevel=0.01)
    for sx in (-0.85, 0.85):
        box("HL", (sx, -4.42, 0.72), (0.34, 0.08, 0.20), head, bevel=0.01)
        box("TL", (sx, 4.42, 0.78), (0.30, 0.08, 0.28), tail, bevel=0.01)
    box("BumperF", (0, -4.46, 0.44), (2.50, 0.16, 0.22), dark, bevel=0.03)
    box("BumperR", (0, 4.46, 0.44), (2.50, 0.16, 0.22), dark, bevel=0.03)
    for sx in (-1.24, 1.24):
        for sy in (-2.7, 2.6):
            build_wheel(f"BW_{sx}_{sy}", (sx, sy, 0.48), 0.48, 0.30, rubber, chrome)
    export_glb("best_bus.glb")


def build_motorcycle():
    clear_scene()
    red = make_mat("BikeRed", (0.72, 0.10, 0.12), metal=0.55, rough=0.22)
    black = make_mat("BikeBlack", (0.06, 0.06, 0.07), metal=0.35, rough=0.52)
    chrome = make_mat("Chrome", (0.88, 0.90, 0.94), metal=0.96, rough=0.14)
    rubber = make_mat("Rubber", (0.05, 0.05, 0.055), rough=0.84)
    head = make_mat("Head", (1.0, 0.94, 0.76), emit=(1.0, 0.90, 0.65), emit_strength=6.5)
    tail = make_mat("Tail", (1.0, 0.12, 0.08), emit=(1.0, 0.10, 0.06), emit_strength=5.5)

    build_wheel("W_F", (0, -0.72, 0.32), 0.32, 0.11, rubber, chrome)
    build_wheel("W_R", (0, 0.68, 0.32), 0.32, 0.14, rubber, chrome)
    box("Frame", (0, -0.02, 0.56), (0.22, 1.12, 0.26), black, bevel=0.03)
    box("Tank", (0, -0.26, 0.80), (0.34, 0.52, 0.22), red, bevel=0.06)
    box("Seat", (0, 0.28, 0.74), (0.26, 0.64, 0.11), black, bevel=0.04)
    for sx in (-0.11, 0.11):
        cyl("Fork", (sx, -0.60, 0.62), 0.025, 0.72, chrome, verts=8, rot=(math.radians(20), 0, 0))
    cyl("Handle", (0, -0.46, 0.98), 0.022, 0.74, chrome, verts=8, rot=(0, math.pi / 2, 0))
    cyl("Exhaust", (0.18, 0.32, 0.32), 0.045, 0.92, chrome, verts=10, rot=(math.pi / 2, 0, 0))
    cyl("HL", (0, -0.74, 0.84), 0.095, 0.12, head, verts=14, rot=(math.pi / 2, 0, 0))
    box("TL", (0, 0.84, 0.74), (0.14, 0.08, 0.08), tail, bevel=0.01)
    export_glb("motorcycle.glb")


def build_mumbai_building_a():
    clear_scene()
    concrete = make_mat("ArtDecoConcrete", (0.62, 0.55, 0.45), rough=0.72)
    trim = make_mat("Trim", (0.34, 0.30, 0.26), rough=0.58)
    win_warm = make_mat("WinWarm", (1.0, 0.78, 0.42), emit=(1.0, 0.72, 0.34), emit_strength=2.6)
    win_cool = make_mat("WinCool", (0.42, 0.76, 0.96), emit=(0.35, 0.68, 0.94), emit_strength=2.0)
    neon_teal = make_mat("NeonTeal", (0.12, 0.95, 0.88), emit=(0.12, 0.95, 0.88), emit_strength=4.6)

    w, d, h = 10.5, 9.5, 19.0
    box("MainBody", (0, 0, h * 0.5), (w, d, h), concrete, bevel=0.06)
    for z in (4.2, 8.6, 13.0, 17.4, h):
        box(f"Ledge_{z}", (0, 0, z), (w + 0.6, d + 0.6, 0.36), trim, bevel=0.03)
    box("Awning", (0, -d * 0.5 - 0.55, 3.8), (w * 0.86, 1.1, 0.18), trim, bevel=0.03)
    box("ShopNeon", (0, -d * 0.5 - 0.18, 4.55), (w * 0.58, 0.12, 0.48), neon_teal, bevel=0.02)
    # Vertical Art-Deco fluted fins
    for sx in (-4.8, 0.0, 4.8):
        box(f"Fin_{sx}", (sx, -d * 0.5 - 0.16, h * 0.5 + 1.2), (0.36, 0.34, h - 2.4), trim, bevel=0.02)
    for fy in (-1, 1):
        for r in range(4):
            z = 6.2 + r * 3.1
            for c in range(4):
                x = -3.6 + c * 2.4
                m = win_warm if (r + c) % 3 != 0 else win_cool
                if (r * 5 + c) % 4 == 1:
                    continue
                box(f"Win_{fy}_{r}_{c}", (x, fy * (d * 0.5 + 0.04), z), (1.35, 0.10, 1.65), m, bevel=0.015)
                box(f"WFrame_{fy}_{r}_{c}", (x, fy * (d * 0.5 + 0.08), z - 0.86), (1.56, 0.18, 0.12), trim, bevel=0.01)
    cyl("WaterTank", (-2.6, 1.2, h + 1.05), 1.05, 1.9, trim, verts=14)
    cyl("Pipe", (w * 0.5 + 0.08, -d * 0.4, h * 0.5), 0.09, h, trim, verts=8)
    for r in range(4):
        z = 5.4 + r * 3.1
        box(f"BalcSlab_{r}", (0, -d * 0.5 - 0.46, z), (w * 0.76, 0.90, 0.16), trim, bevel=0.02)
        box(f"BalcRail_{r}", (0, -d * 0.5 - 0.86, z + 0.52), (w * 0.76, 0.08, 0.88), trim, bevel=0.01)
        if r % 2 == 0:
            box(f"AC_{r}", (3.5, -d * 0.5 - 0.30, z + 0.55), (0.76, 0.40, 0.50), trim, bevel=0.02)
    export_glb("mumbai_building_a.glb")


def build_mumbai_building_b():
    clear_scene()
    glass_dark = make_mat("TowerGlass", (0.08, 0.14, 0.22), metal=0.82, rough=0.14)
    frame = make_mat("TowerFrame", (0.20, 0.22, 0.26), metal=0.65, rough=0.34)
    win_band = make_mat("OfficeLight", (0.95, 0.82, 0.56), emit=(0.95, 0.78, 0.48), emit_strength=2.0)
    crown = make_mat("CrownNeon", (1.0, 0.30, 0.58), emit=(1.0, 0.26, 0.54), emit_strength=4.8)

    w, d, h = 11.5, 11.0, 32.0
    box("Tower", (0, 0, h * 0.5), (w, d, h), glass_dark, bevel=0.06)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("Pier", (sx * w * 0.49, sy * d * 0.49, h * 0.5), (0.65, 0.65, h), frame, bevel=0.03)
    for z in range(5, 30, 3):
        if z % 6 == 2:
            continue
        box(f"Band_{z}", (0, 0, z), (w + 0.12, d + 0.12, 0.62), win_band, bevel=0.02)
    box("Podium", (0, 0, 2.2), (w + 1.8, d + 1.8, 4.4), frame, bevel=0.04)
    box("Crown", (0, 0, h - 0.5), (w + 0.35, d + 0.35, 0.55), crown, bevel=0.03)
    cyl("Antenna", (0, 0, h + 3.2), 0.10, 6.4, frame, verts=8, top=0.03)
    export_glb("mumbai_building_b.glb")


def build_mumbai_building_c():
    """Fort / CST Victorian Gothic heritage block with arches, colonnade & turret dome."""
    clear_scene()
    sandstone = make_mat("Sandstone", (0.68, 0.52, 0.36), rough=0.78)
    terracotta = make_mat("Terracotta", (0.58, 0.24, 0.16), rough=0.72)
    trim = make_mat("GothicTrim", (0.80, 0.72, 0.58), rough=0.64)
    win = make_mat("GothicWin", (1.0, 0.76, 0.38), emit=(1.0, 0.70, 0.32), emit_strength=2.2)

    w, d, h = 16.0, 11.0, 18.0
    box("Main", (0, 0, h * 0.5), (w, d, h), sandstone, bevel=0.05)
    # Colonnade arches along front
    for i in range(5):
        x = -6.0 + i * 3.0
        box(f"Col_{i}", (x, -d * 0.5 - 0.55, 2.6), (0.68, 0.72, 5.2), trim, bevel=0.03)
    box("ArcadeBeam", (0, -d * 0.5 - 0.55, 5.4), (w + 0.4, 1.3, 0.48), trim, bevel=0.03)
    # Windows + pilasters
    for r in range(2):
        z = 8.4 + r * 4.4
        box(f"Cornice_{r}", (0, 0, z - 1.9), (w + 0.5, d + 0.5, 0.34), trim, bevel=0.02)
        for c in range(5):
            x = -6.0 + c * 3.0
            box(f"W_{r}_{c}", (x, -d * 0.5 - 0.05, z), (1.3, 0.12, 2.2), win, bevel=0.015)
            box(f"Arch_{r}_{c}", (x, -d * 0.5 - 0.12, z + 1.25), (1.58, 0.22, 0.32), terracotta, bevel=0.02)
    # Sloped terracotta roof + central heritage dome
    box("Roof", (0, 0, h + 0.8), (w + 0.6, d + 0.6, 1.6), terracotta, bevel=0.08)
    cyl("Drum", (0, 0, h + 2.8), 2.3, 2.8, trim, verts=16)
    sphere("Dome", (0, 0, h + 4.3), 2.3, terracotta, segs=16, rings=10, scale=(1, 1, 1.15))
    cyl("Spire", (0, 0, h + 7.2), 0.12, 2.2, trim, verts=8, top=0.02)
    export_glb("mumbai_building_c.glb")


def build_mumbai_building_d():
    """Worli / Bandra luxury residential high-rise with glass balconies & rooftop pad."""
    clear_scene()
    plaster = make_mat("LuxPlaster", (0.78, 0.78, 0.80), rough=0.46)
    glass = make_mat("LuxGlass", (0.12, 0.24, 0.34), metal=0.72, rough=0.10)
    dark = make_mat("LuxDark", (0.16, 0.18, 0.22), metal=0.55, rough=0.36)
    warm = make_mat("LuxWarm", (1.0, 0.82, 0.52), emit=(1.0, 0.78, 0.44), emit_strength=2.2)

    w, d, h = 13.0, 12.0, 44.0
    box("Core", (0, 0, h * 0.5), (w, d, h), plaster, bevel=0.08)
    box("GlassCore", (0, 0, h * 0.5), (w - 0.8, d + 0.12, h - 4.0), glass, bevel=0.02)
    for z in range(6, 42, 4):
        box(f"Balc_{z}", (0, 0, z), (w + 1.1, d + 1.1, 0.28), plaster, bevel=0.03)
        box(f"Rail_{z}", (0, 0, z + 0.58), (w + 1.05, d + 1.05, 0.78), glass, bevel=0.01)
        if z % 8 == 6:
            box(f"Glow_{z}", (0, -d * 0.5 - 0.08, z + 1.8), (w * 0.72, 0.08, 1.4), warm, bevel=0.01)
    # Rooftop helipad rim, water tank & satellite dish
    cyl("HeliPad", (0, 0, h + 0.25), 4.6, 0.4, dark, verts=20)
    cyl("Tank", (-3.2, 3.0, h + 1.4), 1.2, 2.2, dark, verts=14)
    cyl("Mast", (3.6, -3.2, h + 3.0), 0.12, 6.0, dark, verts=8, top=0.04)
    export_glb("mumbai_building_d.glb")


def build_mumbai_building_e():
    """Dharavi / market narrow chawl building with tin awning, pipes & colorful signs."""
    clear_scene()
    wall = make_mat("ChawlWall", (0.52, 0.46, 0.36), rough=0.86)
    tin = make_mat("CorrugatedTin", (0.32, 0.36, 0.40), metal=0.65, rough=0.58)
    sign_a = make_mat("SignOrange", (0.94, 0.36, 0.08), emit=(0.94, 0.36, 0.08), emit_strength=2.4)
    win = make_mat("ChawlWin", (1.0, 0.76, 0.36), emit=(1.0, 0.72, 0.32), emit_strength=2.2)

    w, d, h = 7.4, 7.2, 10.5
    box("Body", (0, 0, h * 0.5), (w, d, h), wall, bevel=0.05)
    box("TinRoof", (0, 0, h + 0.22), (w + 0.6, d + 0.6, 0.28), tin, bevel=0.02, rot=(0.06, 0, 0))
    box("Awning", (0, -d * 0.5 - 0.85, 3.2), (w + 0.2, 1.7, 0.12), tin, bevel=0.01, rot=(0.24, 0, 0))
    box("ShopSign", (0, -d * 0.5 - 0.16, 3.9), (w * 0.72, 0.14, 0.62), sign_a, bevel=0.02)
    for r in range(2):
        z = 5.6 + r * 2.8
        for c in range(3):
            x = -2.1 + c * 2.1
            box(f"W_{r}_{c}", (x, -d * 0.5 - 0.04, z), (1.1, 0.08, 1.3), win, bevel=0.01)
    cyl("WaterTank", (1.8, 1.4, h + 1.1), 0.78, 1.5, tin, verts=12)
    cyl("DrainPipe", (-w * 0.5 - 0.08, -d * 0.4, h * 0.5), 0.08, h, tin, verts=8)
    export_glb("mumbai_building_e.glb")


def build_gateway_of_india():
    """Iconic Indo-Saracenic Gateway of India arch landmark (Colaba waterfront)."""
    clear_scene()
    basalt = make_mat("BasaltStone", (0.64, 0.50, 0.34), rough=0.78)
    trim = make_mat("BasaltTrim", (0.76, 0.62, 0.44), rough=0.66)
    glow = make_mat("ArchGlow", (1.0, 0.78, 0.38), emit=(1.0, 0.74, 0.32), emit_strength=2.8)

    # Plinth base
    box("Plinth", (0, 0, 0.8), (28.0, 14.0, 1.6), basalt, bevel=0.08)
    # Two massive side piers framing central triumphal arch
    for sx in (-8.5, 8.5):
        box(f"Pier_{sx}", (sx, 0, 11.2), (8.2, 10.6, 19.6), basalt, bevel=0.10)
        box(f"PierTrim_{sx}", (sx, 0, 14.5), (8.8, 11.2, 0.8), trim, bevel=0.04)
        # Corner turret towers & domes
        for sy in (-4.4, 4.4):
            tx = sx + (3.2 if sx > 0 else -3.2)
            cyl(f"Turret_{sx}_{sy}", (tx, sy, 13.8), 1.55, 22.8, trim, verts=14)
            sphere(f"TDome_{sx}_{sy}", (tx, sy, 25.8), 1.7, trim, segs=14, rings=8, scale=(1, 1, 1.2))
    # Upper arch bridge spanning the central opening
    box("Bridge", (0, 0, 17.6), (11.2, 10.6, 6.8), basalt, bevel=0.08)
    box("Cornice", (0, 0, 21.4), (26.2, 11.6, 1.1), trim, bevel=0.05)
    # Iconic central dome
    cyl("MainDrum", (0, 0, 23.0), 4.4, 3.2, trim, verts=20)
    sphere("MainDome", (0, 0, 25.4), 4.6, basalt, segs=20, rings=12, scale=(1, 1, 1.18))
    cyl("Finial", (0, 0, 31.4), 0.18, 2.8, glow, verts=8, top=0.03)
    # Subtle inner uplight band
    box("ArchLightL", (-4.3, 0, 9.0), (0.35, 9.4, 0.4), glow, bevel=0.01)
    box("ArchLightR", (4.3, 0, 9.0), (0.35, 9.4, 0.4), glow, bevel=0.01)
    export_glb("gateway_of_india.glb")


def build_street_lamp():
    clear_scene()
    steel = make_mat("LampSteel", (0.16, 0.18, 0.21), metal=0.88, rough=0.32)
    bulb = make_mat("SodiumBulb", (1.0, 0.72, 0.28), emit=(1.0, 0.70, 0.24), emit_strength=8.5)
    cyl("Base", (0, 0, 0.35), 0.22, 0.70, steel, verts=12)
    cyl("Pole", (0, 0, 3.35), 0.085, 5.6, steel, verts=12)
    box("Arm", (0, -0.75, 6.08), (0.11, 1.55, 0.10), steel, bevel=0.02)
    box("Housing", (0, -1.48, 6.06), (0.34, 0.56, 0.14), steel, bevel=0.02)
    box("Lens", (0, -1.48, 5.98), (0.28, 0.46, 0.04), bulb, bevel=0.005)
    export_glb("street_lamp.glb")


def build_tetrapod():
    clear_scene()
    concrete = make_mat("WetConcrete", (0.24, 0.25, 0.27), rough=0.66)
    dirs = [(0, 0, 1), (0.94, 0, -0.33), (-0.47, 0.81, -0.33), (-0.47, -0.81, -0.33)]
    for i, (dx, dy, dz) in enumerate(dirs):
        rot_x = math.atan2(dy, dz)
        rot_y = math.atan2(dx, math.hypot(dy, dz))
        cyl(f"Leg_{i}", (dx * 0.55, dy * 0.55, 0.72 + dz * 0.55), 0.34, 1.45, concrete, verts=10, rot=(-rot_x, rot_y, 0), top=0.22)
    export_glb("tetrapod.glb")


def build_palm_tree():
    clear_scene()
    bark = make_mat("PalmBark", (0.32, 0.22, 0.14), rough=0.88)
    leaf = make_mat("PalmLeaf", (0.11, 0.34, 0.13), rough=0.52)
    coconut = make_mat("Coconut", (0.26, 0.18, 0.08), rough=0.72)
    segs = [(0.0, 0.0, 1.2, 0.26, 0.22, 0.06, 0.04),
            (0.14, -0.10, 3.2, 0.22, 0.18, 0.09, 0.06),
            (0.32, -0.24, 5.0, 0.18, 0.14, 0.11, 0.08)]
    for i, (x, y, z, r1, r2, rx, ry) in enumerate(segs):
        cyl(f"Trunk_{i}", (x, y, z), r1, 2.2, bark, verts=10, top=r2, rot=(rx, ry, 0))
    top = (0.44, -0.34, 6.05)
    for i in range(4):
        ang = i * (math.pi * 0.5)
        sphere(f"Nut_{i}", (top[0] + math.cos(ang) * 0.22, top[1] + math.sin(ang) * 0.22, top[2] - 0.18), 0.13, coconut, segs=8, rings=6)
    for i in range(10):
        ang = i * (2 * math.pi / 10)
        pitch = 0.26 if i % 2 == 0 else 0.48
        fx = top[0] + math.cos(ang) * 1.35
        fy = top[1] + math.sin(ang) * 1.35
        fz = top[2] - (0.05 if i % 2 == 0 else 0.35)
        box(f"Frond_{i}", (fx, fy, fz), (2.7, 0.38, 0.05), leaf, bevel=0.01, rot=(0, pitch, ang))
    export_glb("palm_tree.glb")


def build_roadside_tree():
    clear_scene()
    bark = make_mat("TreeBark", (0.28, 0.19, 0.12), rough=0.88)
    canopy_a = make_mat("LeafDark", (0.08, 0.26, 0.10), rough=0.68)
    canopy_b = make_mat("LeafLight", (0.14, 0.36, 0.14), rough=0.62)
    cyl("Trunk", (0, 0, 2.0), 0.34, 4.0, bark, verts=10, top=0.22)
    for ang in (0.4, 2.4, 4.4):
        cyl(f"Branch_{ang}", (math.cos(ang) * 0.55, math.sin(ang) * 0.55, 4.1), 0.14, 1.9, bark, verts=8, top=0.09,
            rot=(math.sin(ang) * 0.55, -math.cos(ang) * 0.55, 0))
    clusters = [(0, 0, 5.4, 1.9, canopy_a), (1.3, 0.6, 5.0, 1.4, canopy_b),
                (-1.2, 0.7, 5.1, 1.45, canopy_a), (0.2, -1.2, 5.0, 1.35, canopy_b),
                (-0.8, -0.9, 5.6, 1.25, canopy_b)]
    for i, (cx, cy, cz, r, m) in enumerate(clusters):
        sphere(f"Crown_{i}", (cx, cy, cz), r, m, segs=10, rings=7, scale=(1.1, 1.1, 0.78))
    export_glb("roadside_tree.glb")


def build_bus_stop():
    clear_scene()
    steel = make_mat("BusSteel", (0.14, 0.16, 0.19), metal=0.88, rough=0.30)
    red = make_mat("BestRed", (0.78, 0.12, 0.10), metal=0.35, rough=0.28)
    glass = make_mat("BusGlass", (0.12, 0.22, 0.28), metal=0.25, rough=0.08)
    glow = make_mat("RouteGlow", (1.0, 0.84, 0.42), emit=(1.0, 0.82, 0.36), emit_strength=5.5)
    for sx in (-2.1, 2.1):
        cyl("Post", (sx, 0.65, 1.45), 0.08, 2.9, steel, verts=12)
    box("Roof", (0, 0.0, 2.92), (4.8, 1.95, 0.18), red, bevel=0.04)
    box("BackPanel", (0, 0.78, 1.45), (4.1, 0.08, 2.15), glass, bevel=0.01)
    box("Bench", (0, 0.35, 0.52), (3.4, 0.48, 0.12), steel, bevel=0.02)
    box("RouteSign", (0, -0.92, 2.75), (2.4, 0.10, 0.36), glow, bevel=0.01)
    export_glb("bus_stop.glb")


def build_sea_railing():
    clear_scene()
    concrete = make_mat("RailConcrete", (0.28, 0.29, 0.31), rough=0.68)
    iron = make_mat("RailIron", (0.14, 0.16, 0.18), metal=0.82, rough=0.38)
    for sx in (-2.0, 2.0):
        box(f"Post_{sx}", (sx, 0, 0.58), (0.24, 0.24, 1.16), concrete, bevel=0.02)
    box("RailTop", (0, 0, 1.02), (4.2, 0.07, 0.07), iron, bevel=0.01)
    box("RailMid", (0, 0, 0.62), (4.2, 0.05, 0.05), iron, bevel=0.01)
    export_glb("sea_railing.glb")


def build_street_stall():
    clear_scene()
    wood = make_mat("Wood", (0.42, 0.28, 0.15), rough=0.78)
    tarp = make_mat("BlueTarp", (0.10, 0.36, 0.74), rough=0.64)
    steel = make_mat("StallSteel", (0.58, 0.60, 0.62), metal=0.8, rough=0.32)
    bulb = make_mat("WarmBulb", (1.0, 0.80, 0.42), emit=(1.0, 0.76, 0.32), emit_strength=6.5)
    box("Counter", (0, 0, 0.52), (2.8, 1.15, 1.04), wood, bevel=0.03)
    for sx in (-1.3, 1.3):
        for sy in (-0.5, 0.5):
            cyl(f"Pole_{sx}_{sy}", (sx, sy, 1.45), 0.04, 2.9, steel, verts=8)
    box("Canopy", (0, 0, 2.95), (3.4, 2.1, 0.10), tarp, bevel=0.02, rot=(0.12, 0, 0))
    sphere("Bulb", (0, -0.35, 2.52), 0.09, bulb, segs=8, rings=6)
    cyl("Pot", (-0.5, 0.0, 1.24), 0.24, 0.36, steel, verts=12)
    export_glb("street_stall.glb")


def build_traffic_signal():
    clear_scene()
    steel = make_mat("SigSteel", (0.16, 0.18, 0.20), metal=0.85, rough=0.34)
    red = make_mat("SigRed", (1.0, 0.12, 0.08), emit=(1.0, 0.12, 0.08), emit_strength=6.5)
    amb = make_mat("SigAmb", (1.0, 0.68, 0.08), emit=(1.0, 0.68, 0.08), emit_strength=4.5)
    grn = make_mat("SigGrn", (0.12, 0.96, 0.38), emit=(0.12, 0.96, 0.38), emit_strength=6.5)
    cyl("Pole", (0, 0, 2.8), 0.10, 5.6, steel, verts=10)
    box("Arm", (1.2, 0, 5.2), (2.5, 0.10, 0.10), steel, bevel=0.01)
    box("Housing", (2.1, 0, 4.9), (0.42, 0.34, 1.22), steel, bevel=0.03)
    cyl("RedL", (2.1, -0.18, 5.26), 0.11, 0.06, red, verts=12, rot=(math.pi / 2, 0, 0))
    cyl("AmbL", (2.1, -0.18, 4.90), 0.11, 0.06, amb, verts=12, rot=(math.pi / 2, 0, 0))
    cyl("GrnL", (2.1, -0.18, 4.54), 0.11, 0.06, grn, verts=12, rot=(math.pi / 2, 0, 0))
    export_glb("traffic_signal.glb")


if __name__ == "__main__":
    build_kaali_peeli_taxi()
    build_auto_rickshaw()
    build_best_bus()
    build_motorcycle()
    build_mumbai_building_a()
    build_mumbai_building_b()
    build_mumbai_building_c()
    build_mumbai_building_d()
    build_mumbai_building_e()
    build_gateway_of_india()
    build_street_lamp()
    build_tetrapod()
    build_palm_tree()
    build_roadside_tree()
    build_bus_stop()
    build_sea_railing()
    build_street_stall()
    build_traffic_signal()
    print("All 18 Mumbai Open World 3D assets exported successfully!")
