"""Bake tower blueprints into independent editable Godot scenes."""
from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets" / "towers"
COLORS = ("stone", "metal", "enamel", "light")
UPGRADE_COLOR = "#efb96d"
FORMS = (
    "ballista", "battery", "brazier", "obelisk", "cradle", "array",
    "coil", "dish", "beacon", "relay", "howitzer", "harp",
)
DETAILS = (
    "rivet", "fins", "runes", "rail", "rings", "straps",
    "crystal", "vents", "teeth", "braces", "cables", "vanes",
)
MOTIONS = ("recoil", "tilt", "pulse", "spin", "lift", "windup")
ZERO = (0.0, 0.0, 0.0)
ONE = (1.0, 1.0, 1.0)


def number(value):
    return f"{value:.5f}".rstrip("0").rstrip(".") if value else "0"


def vector(values):
    return "Vector3(" + ", ".join(map(number, values)) + ")"


def rgba(hex_color):
    channels = [int(hex_color[index:index + 2], 16) / 255 for index in (1, 3, 5)]
    return "Color(" + ", ".join(map(number, channels)) + ", 1)"


def angle(value):
    return math.radians(value)


def quoted(text):
    return json.dumps(text, ensure_ascii=False)


class TowerScene:
    def __init__(self, entry):
        self.entry = entry
        self.forms = entry["form"]
        self.width, self.height, self.head = entry["proportions"]
        self.sides = 8 if entry["detail"] in ("rivet", "rings", "vents", "cables") else 6
        self.resources = {}
        self.nodes = []
        self.palette = dict(zip(COLORS, entry["colors"], strict=True))
        self.palette["gold"] = UPGRADE_COLOR
        self.palette["champagne"] = "#f8deaa"
        self.mount = "Model/Aim/Idle/Motion"
        self.muzzle = (0.0, 0.30, -0.40)

    def resource(self, kind, id_, fields):
        key = (kind, id_)
        if key not in self.resources:
            self.resources[key] = [f'[sub_resource type="{kind}" id="{id_}"]', *fields]
        return f'SubResource("{id_}")'

    def material(self, tone):
        fields = [
            f'albedo_color = {rgba(self.palette[tone])}',
            'roughness = 0.79',
            'metallic = 0.41' if tone == "metal" else 'metallic = 0.06',
        ]
        if tone in ("light", "champagne"):
            fields.extend([
                "emission_enabled = true",
                f'emission = {rgba(self.palette[tone])}',
                "emission_energy_multiplier = 0.42",
            ])
        return self.resource("StandardMaterial3D", f"Material_{tone}", fields)

    def node(self, name, parent, pos=ZERO, rot=ZERO, *, hidden=False):
        return self.add_node(name, parent, "Node3D", pos, rot, ["visible = false"] if hidden else [])

    def add_node(self, name, parent, kind, pos, rot, extra):
        header = f'[node name={quoted(name)} type="{kind}"'
        if parent is not None:
            header += f' parent="{parent}"'
        lines = [header + ']']
        if pos != ZERO:
            lines.append(f"position = {vector(pos)}")
        if rot != ZERO:
            lines.append(f"rotation = {vector(rot)}")
        lines.extend(extra)
        self.nodes.append(lines)
        return f"{parent}/{name}" if parent and parent != "." else name

    def mesh(self, name, parent, at, tone, mesh_type, params, rot=ZERO):
        id_ = "Mesh_" + str(len(self.resources))
        mesh = self.resource(mesh_type, id_, params)
        material = self.material(tone)
        self.add_node(name, parent, "MeshInstance3D", at, rot, [
            f"material_override = {material}", f"mesh = {mesh}",
        ])

    def box(self, name, parent, at, dimensions, tone, rot=ZERO):
        self.mesh(name, parent, at, tone, "BoxMesh", [f"size = {vector(dimensions)}"], rot)

    def cylinder(self, name, parent, at, upper, lower, height, tone, rot=ZERO, sides=None):
        self.mesh(name, parent, at, tone, "CylinderMesh", [
            f"top_radius = {number(upper)}", f"bottom_radius = {number(lower)}",
            f"height = {number(height)}", f"radial_segments = {sides or self.sides}", "rings = 0",
        ], rot)

    def orb(self, name, parent, at, radius, height, tone):
        self.mesh(name, parent, at, tone, "SphereMesh", [
            f"radius = {number(radius)}", f"height = {number(height)}", "radial_segments = 8", "rings = 4",
        ])

    def ring(self, name, parent, at, radius, thickness, tone, rot=ZERO):
        self.mesh(name, parent, at, tone, "TorusMesh", [
            f"inner_radius = {number(radius - thickness)}", f"outer_radius = {number(radius)}",
            "rings = 10", "ring_segments = 5",
        ], rot)

    def gem(self, name, parent, at, radius, length, tone):
        joint = self.node(name, parent, at)
        self.cylinder("Point", joint, (0, length * 0.21, 0), 0, radius, length * 0.58, tone, sides=5)
        self.cylinder("Shoulder", joint, (0, -length * 0.26, 0), radius, 0, length * 0.36, tone, sides=5)

    def foundation(self):
        body = "Model"
        width = self.width
        height = self.height
        form = self.forms
        width_at_base = width * 0.44
        if form in ("battery", "ballista", "howitzer", "relay", "array"):
            self.box("BasePlate", body, (0, 0.075, 0), (width * 0.90, 0.15, width * 0.90), "stone")
            self.box("Seat", body, (0, 0.17, 0), (width * 0.75, 0.07, width * 0.72), "enamel")
        else:
            self.cylinder("BasePlate", body, (0, 0.075, 0), width_at_base * 0.90, width_at_base, 0.15, "stone")
            self.cylinder("Seat", body, (0, 0.17, 0), width_at_base * 0.78, width_at_base * 0.93, 0.09, "enamel")
        if form in ("howitzer", "brazier", "dish", "cradle"):
            self.cylinder("Pedestal", body, (0, 0.38 * height + 0.06, 0), 0.25 * width, 0.32 * width, 0.42 * height, "metal")
            self.cylinder("Collar", body, (0, 0.61 * height, 0), 0.32 * width, 0.24 * width, 0.10, "enamel")
            lift = 0.71 * height
        elif form in ("obelisk", "beacon", "harp", "coil"):
            self.cylinder("Pedestal", body, (0, 0.43 * height + 0.03, 0), 0.13 * width, 0.30 * width, 0.55 * height, "stone", sides=5)
            self.cylinder("Collar", body, (0, 0.69 * height, 0), 0.17 * width, 0.20 * width, 0.085, "enamel", sides=5)
            lift = 0.75 * height
        else:
            self.box("Pedestal", body, (0, 0.40 * height + 0.05, 0), (0.53 * width, 0.43 * height, 0.48 * width), "stone")
            self.box("Collar", body, (0, 0.63 * height, 0), (0.62 * width, 0.08, 0.50 * width), "enamel")
            lift = 0.72 * height
        for side in [-1, 1]:
            name = "LeftPillar" if side < 0 else "RightPillar"
            self.box(name, body, (side * 0.21 * width, 0.33 * height, 0.20 * width), (0.076, 0.21 * height, 0.066), "metal")
        self.node("Aim", "Model", (0, lift, 0))
        self.node("Idle", "Model/Aim")
        self.node("Motion", "Model/Aim/Idle")

    def head_piece(self, name, at, dimensions, tone, rotation=ZERO):
        scaled_at = tuple(coord * self.head for coord in at)
        dims = tuple(coord * self.head for coord in dimensions)
        self.box(name, self.mount, scaled_at, dims, tone, rotation)

    def barrel(self, name, x, y, depth, radius, length, pitch=0):
        self.cylinder(name, self.mount, (x * self.head, y * self.head, depth * self.head),
                      radius * self.head, radius * self.head * 1.25, length * self.head,
                      "metal", (angle(-90 + pitch), 0, 0))
        self.cylinder(f"{name}Bore", self.mount, (x * self.head, (y + 0.035) * self.head, (depth - length * 0.47) * self.head),
                      radius * self.head * 1.04, radius * self.head * 1.1, 0.05, "light",
                      (angle(-90 + pitch), 0, 0))

    def head_model(self):
        form = self.forms
        if form == "ballista":
            self.head_piece("Stock", (0, 0.13, -0.11), (0.19, 0.18, 0.62), "metal")
            for side in [-1, 1]:
                end = "L" if side < 0 else "R"
                self.head_piece(f"Bow{end}", (side * 0.20, 0.23, -0.19), (0.43, 0.075, 0.094), "enamel", (0, side * 0.30, 0))
                self.head_piece(f"String{end}", (side * 0.15, 0.25, 0.02), (0.028, 0.028, 0.42), "light", (0, -side * 0.48, 0))
            self.muzzle = (0, 0.24, -0.44)
        elif form == "battery":
            self.head_piece("Receiver", (0, 0.14, 0.02), (0.58, 0.28, 0.45), "enamel")
            self.head_piece("ArmorPlate", (0, 0.29, 0.09), (0.49, 0.08, 0.37), "stone")
            for index, x in enumerate((-0.15, 0.15)):
                self.barrel(f"Pipe{index}", x, 0.21, -0.15, 0.072, 0.54)
            self.muzzle = (0, 0.24, -0.41)
        elif form == "brazier":
            self.cylinder("FireBowl", self.mount, (0, 0.12, 0), 0.36, 0.19, 0.25, "metal")
            self.ring("BowlEdge", self.mount, (0, 0.24, 0), 0.35, 0.065, "enamel")
            self.gem("FlameCore", self.mount, (0, 0.35, 0), 0.17, self.head * 0.47, "light")
            for side in [-1, 1]:
                self.head_piece(f"Vent{side:+}", (side * 0.27, 0.17, -0.14), (0.079, 0.16, 0.14), "enamel")
            self.muzzle = (0, 0.34, -0.21)
        elif form == "obelisk":
            self.cylinder("Socket", self.mount, (0, 0.105, 0), 0.20, 0.30, 0.26, "metal", sides=5)
            self.gem("Obelisk", self.mount, (0, 0.40 * self.head, 0), 0.20 * self.head, 0.74 * self.head, "enamel")
            self.gem("Heart", self.mount, (0, 0.44 * self.head, -0.14), 0.115, 0.49 * self.head, "light")
            self.muzzle = (0, 0.51, -0.19)
        elif form == "cradle":
            self.head_piece("Deck", (0, 0.10, 0), (0.60, 0.14, 0.43), "enamel")
            for side in [-1, 1]:
                self.head_piece(f"Fork{side:+}", (side * 0.25, 0.33, 0.03), (0.09, 0.51, 0.13), "metal", (0, 0, -side * 0.24))
            self.orb("FieldCore", self.mount, (0, 0.38 * self.head, -0.04), 0.16 * self.head, 0.31 * self.head, "light")
            self.muzzle = (0, 0.40, -0.21)
        elif form == "array":
            self.head_piece("Rack", (0, 0.17, 0.08), (0.65, 0.31, 0.16), "metal")
            for index, x in enumerate((-0.22, 0, 0.22)):
                self.head_piece(f"Cell{index}", (x, 0.19 + 0.06 * (index == 1), -0.08), (0.17, 0.24, 0.37), "enamel", (0, x * 0.7, 0))
                self.head_piece(f"Lens{index}", (x, 0.24 + 0.06 * (index == 1), -0.26), (0.12, 0.14, 0.05), "light")
            self.muzzle = (0, 0.29, -0.29)
        elif form == "coil":
            self.cylinder("CoreShaft", self.mount, (0, 0.21, 0), 0.09, 0.12, 0.42, "metal")
            for index in range(3):
                self.ring(f"Toroid{index}", self.mount, (0, 0.13 + index * 0.119 * self.head, 0), (0.27 - index * 0.029) * self.head, 0.055,
                          "enamel" if index == 0 else "light")
            self.gem("Terminal", self.mount, (0, 0.49 * self.head, 0), 0.095, 0.29, "light")
            self.muzzle = (0, 0.48, -0.12)
        elif form == "dish":
            self.head_piece("Crank", (0, 0.15, 0), (0.34, 0.27, 0.30), "metal")
            self.cylinder("Reflector", self.mount, (0, 0.40, -0.085), 0.14, 0.33 * self.head, 0.22, "enamel", (angle(65), 0, 0), sides=10)
            self.ring("ReflectorRim", self.mount, (0, 0.44, -0.17), 0.33 * self.head, 0.041, "metal", (angle(65), 0, 0))
            self.orb("Feed", self.mount, (0, 0.47, -0.25), 0.083, 0.168, "light")
            self.muzzle = (0, 0.47, -0.33)
        elif form == "beacon":
            self.cylinder("LanternFoot", self.mount, (0, 0.16, 0), 0.21, 0.29, 0.26, "metal")
            for index in range(3):
                offset = index * math.tau / 3
                point = (math.cos(offset) * 0.22, 0.40 * self.head, math.sin(offset) * 0.22)
                self.box(f"Guard{index}", self.mount, point, (0.09, 0.42 * self.head, 0.09), "enamel")
            self.gem("Lens", self.mount, (0, 0.44 * self.head, 0), 0.14, 0.48 * self.head, "light")
            self.muzzle = (0, 0.43, -0.20)
        elif form == "relay":
            self.head_piece("Trunk", (0, 0.29, 0.08), (0.13, 0.54, 0.14), "metal")
            for index, x in enumerate((-0.21, 0.21)):
                self.head_piece(f"Arm{index}", (x, 0.32, 0.05), (0.43, 0.07, 0.11), "enamel", (0, 0, x * 2.3))
                self.gem(f"Terminal{index}", self.mount, (x * 1.52, 0.46, -0.065), 0.071, 0.25, "light")
            self.ring("Crown", self.mount, (0, 0.61 * self.head, 0.065), 0.15, 0.042, "light")
            self.muzzle = (0, 0.52, -0.20)
        elif form == "howitzer":
            self.head_piece("Carriage", (0, 0.14, 0.13), (0.53, 0.27, 0.45), "enamel")
            self.barrel("Barrel", 0, 0.30, -0.10, 0.14, 0.60, 18)
            for side in [-1, 1]:
                self.cylinder(f"Trunnion{side:+}", self.mount, (side * 0.25, 0.28, 0.12), 0.13, 0.13, 0.12, "metal", (0, 0, angle(90)))
            self.muzzle = (0, 0.35, -0.39)
        elif form == "harp":
            self.head_piece("Bridge", (0, 0.12, -0.05), (0.65, 0.15, 0.30), "metal")
            for index, x in enumerate((-0.24, -0.08, 0.08, 0.24)):
                length = 0.43 - index * 0.058
                self.head_piece(f"Resonator{index}", (x, 0.30 + length * 0.17, -0.06), (0.070, length, 0.080), "enamel" if index % 2 == 0 else "light", (0.08, 0, 0.14))
            self.ring("Frame", self.mount, (0, 0.39, 0.08), 0.31, 0.055, "metal", (angle(90), 0, 0))
            self.muzzle = (0, 0.43, -0.13)
        self.node("Muzzle", self.mount, tuple(axis * self.head for axis in self.muzzle))
        self.node("Flash", self.mount, tuple(axis * self.head for axis in self.muzzle), hidden=True)
        self.gem("FiringCrystal", self.mount + "/Flash", ZERO, 0.095, 0.20, "champagne")

    def details(self):
        body = "Model"
        detail = self.entry["detail"]
        height = self.height
        width = self.width
        if detail in ("rings", "cables"):
            for index in range(2 if detail == "rings" else 3):
                self.ring(f"Band{index}", body, (0, 0.22 + index * 0.13 * height, 0), 0.35 * width - index * 0.027,
                          0.027, "enamel" if index == 0 else "metal")
        elif detail in ("runes", "crystal", "teeth"):
            for index, z in enumerate((-0.23, 0.10, 0.26)):
                side = -1 if index % 2 else 1
                self.gem(f"Inlay{index}", body, (side * 0.31 * width, 0.22 + 0.055 * index * height, z),
                         0.07 if detail == "runes" else 0.105, 0.17 if detail == "teeth" else 0.26, "enamel" if detail == "teeth" else "light")
        else:
            for index, x in enumerate((-0.28, 0.28)):
                placement = (x * width, 0.34 * height, 0.14)
                if detail == "rivet":
                    self.orb(f"Rivet{index}", body, placement, 0.057, 0.10, "light")
                    self.orb(f"LowerRivet{index}", body, (placement[0], 0.20, 0.26), 0.04, 0.07, "enamel")
                else:
                    thick = 0.097 if detail in ("fins", "vanes", "vents") else 0.061
                    tilt = (index * 2 - 1) * (0.27 if detail in ("fins", "rail", "vanes", "braces") else 0.09)
                    self.box(f"Brace{index}", body, placement, (thick, 0.39 * height, 0.22), "enamel", (0, 0, tilt))
                    if detail in ("vents", "straps", "vanes"):
                        self.box(f"Tab{index}", body, (placement[0] * 1.19, 0.20, -0.21), (0.09, 0.07, 0.20), "metal")
        self.node("UpgradeTrim", body, hidden=True)
        upgrade_path = "Model/UpgradeTrim"
        self.ring("UpgradeSeal", upgrade_path, (0, 0.19, 0), 0.42 * width, 0.033, "gold")
        for index in range(3 if detail in ("crystal", "runes", "teeth", "straps") else 2):
            theta = math.pi / 4 + index * math.pi * 0.73
            offset = (math.cos(theta) * 0.36 * width, 0.30, math.sin(theta) * 0.36 * width)
            self.gem(f"UpgradeMarker{index}", upgrade_path, offset, 0.054, 0.22 + index * 0.038, "champagne")

    def animation(self, name, length, tracks, loop=False):
        resource_id = f"Animation_{name}"
        fields = [f'resource_name = "{name}"', f"length = {number(length)}"]
        if loop:
            fields.append("loop_mode = 1")
        for index, (path, times, keys, discrete) in enumerate(tracks):
            prefix = f"tracks/{index}"
            serialized = [str(key).lower() if isinstance(key, bool) else vector(key) for key in keys]
            fields.extend([
                f'{prefix}/type = "value"',
                f'{prefix}/imported = false',
                f'{prefix}/enabled = true',
                f'{prefix}/path = NodePath("{path}")',
                f'{prefix}/interp = 1',
                f'{prefix}/loop_wrap = true',
                f'{prefix}/keys = {{',
                '"times": PackedFloat32Array(' + ", ".join(map(number, times)) + '),',
                '"transitions": PackedFloat32Array(' + ", ".join("1" for _ in times) + '),',
                f'"update": {int(discrete)},',
                '"values": [' + ", ".join(serialized) + ']',
                '}',
            ])
        return self.resource("Animation", resource_id, fields)

    def clips(self):
        choices = self.entry["motion"]
        period, amount = choices["idle"]
        fire_duration, force = choices["fire"]
        idle_path = "Model/Aim/Idle"
        mount = self.mount
        shots = {
            "recoil": ((0, 0, force * 0.65), (-force * 0.17, 0, 0), (1.04, 0.96, 1.05)),
            "tilt": ((0, force * 0.10, force * 0.31), (-force * 1.31, 0, 0), ONE),
            "pulse": ((0, force * 0.12, 0), ZERO, (1 + force * 0.65, 1 + force * 0.30, 1 + force * 0.65)),
            "spin": ((0, force * 0.14, 0), (0, force * 0.75, force * 1.79), ONE),
            "lift": ((0, force * 0.63, force * 0.24), (-force * 0.35, 0, 0), ONE),
            "windup": ((0, 0, force * 0.28), (-force * 0.23, force * 1.35, -force * 0.44), (1.04, 0.93, 1.04)),
        }
        move, turn, swell = shots[choices["style"]]
        clips = {}
        clips["RESET"] = self.animation("RESET", 0.0, [
            ("Model:scale", [0], [ONE], False),
            (f"{idle_path}:position", [0], [ZERO], False),
            (f"{mount}:position", [0], [ZERO], False),
            (f"{mount}:rotation", [0], [ZERO], False),
            (f"{mount}:scale", [0], [ONE], False),
            (f"{mount}/Flash:visible", [0], [False], True),
            ("Model/UpgradeTrim:scale", [0], [ONE], False),
        ])
        for key, multiplier in [("idle", 1.0), ("idle_upgraded", 1.20)]:
            cycle = period / multiplier
            clips[key] = self.animation(key, cycle, [
                ("Model:scale", [0], [ONE], False),
                (f"{mount}:position", [0], [ZERO], False),
                (f"{mount}:rotation", [0], [ZERO], False),
                (f"{mount}:scale", [0], [ONE], False),
                (f"{mount}/Flash:visible", [0], [False], True),
                (f"{idle_path}:position", [0, cycle * 0.47, cycle], [ZERO, (0, amount * multiplier, 0), ZERO], False),
            ], loop=True)
        for key, multiplier in [("fire", 1.0), ("fire_upgraded", 1.17)]:
            duration = fire_duration / (1 + (multiplier - 1) * 0.42)
            crest = duration * (0.22 if choices["style"] in ("windup", "spin") else 0.13)
            stage = max(0.012, crest - 0.009)
            times = [0, crest, duration * 0.58, duration]
            clips[key] = self.animation(key, duration, [
                ("Model:scale", [0], [ONE], False),
                ("Model/UpgradeTrim:scale", [0], [ONE], False),
                (f"{mount}:position", times, [ZERO, tuple(x * multiplier for x in move), tuple(x * -0.13 for x in move), ZERO], False),
                (f"{mount}:rotation", times, [ZERO, tuple(x * multiplier for x in turn), tuple(x * -0.13 for x in turn), ZERO], False),
                (f"{mount}:scale", [0, crest, duration], [ONE, tuple(1 + (x - 1) * multiplier for x in swell), ONE], False),
                (f"{mount}/Flash:visible", [0, stage, duration * 0.33], [False, True, False], True),
            ])
        build = choices["build"]
        upgrade = choices["upgrade"]
        clips["build"] = self.animation("build", build, [
            ("Model:scale", [0, build * 0.63, build], [(0.82, 0.25, 0.82), (1.04, 1 + amount, 1.04), ONE], False)
        ])
        clips["upgrade"] = self.animation("upgrade", upgrade, [
            ("Model:scale", [0, upgrade * 0.34, upgrade], [ONE, (1.035, 1.03 + amount, 1.035), ONE], False),
            ("Model/UpgradeTrim:scale", [0, upgrade * 0.53, upgrade], [(0.41, 0.17, 0.41), (1.09, 1.14, 1.09), ONE], False),
        ])
        library = ["_data = {", *[f'{quoted(name)}: {ref},' for name, ref in clips.items()], "}"]
        lib = self.resource("AnimationLibrary", "Library_tower", library)
        self.add_node("AnimationPlayer", ".", "AnimationPlayer", ZERO, ZERO, [
            f'libraries = {{ "" : {lib} }}',
        ])

    def render(self):
        root_name = "".join(word.title() for word in self.entry["id"].split("_"))
        self.add_node(root_name, None, "Node3D", ZERO, ZERO, [
            f'metadata/tower_id = {quoted(self.entry["id"])}',
            f'metadata/shot_color = {rgba(self.palette["light"])}',
        ])
        self.node("Model", ".")
        self.foundation()
        self.head_model()
        self.details()
        self.clips()
        sections = [[f'[gd_scene load_steps={len(self.resources) + 1} format=3]'], *self.resources.values(), *self.nodes]
        return "\n\n".join("\n".join(lines) for lines in sections) + "\n"


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def in_bounds(value, minimum, maximum):
    return type(value) in (int, float) and math.isfinite(value) and minimum <= value <= maximum


def validate(entry):
    tower_id = entry["id"]
    if not re.fullmatch(r"[a-z0-9_]+", tower_id):
        raise ValueError(f"Invalid tower ID {tower_id}")
    if entry["form"] not in FORMS or entry["detail"] not in DETAILS:
        raise ValueError(f"Unknown form or detail for {tower_id}")
    colors = entry["colors"]
    if len(colors) != 4 or any(not re.fullmatch(r"#[0-9a-fA-F]{6}", color) for color in colors):
        raise ValueError(f"Expected four hex colors for {tower_id}")
    limits = ((0.7, 1.12), (0.74, 1.32), (0.74, 1.28))
    if len(entry["proportions"]) != 3 or any(
        not in_bounds(value, *bounds) for value, bounds in zip(entry["proportions"], limits, strict=True)
    ):
        raise ValueError(f"Invalid proportions for {tower_id}")
    motion = entry["motion"]
    if motion["style"] not in MOTIONS:
        raise ValueError(f"Unknown motion style for {tower_id}")
    for kind, ranges in {
        "fire": ((0.11, 0.44), (0.075, 0.34)),
        "idle": ((1.2, 4.0), (0.014, 0.08)),
        "build": ((0.16, 0.42),),
        "upgrade": ((0.24, 0.70),),
    }.items():
        values = motion[kind] if isinstance(motion[kind], list) else [motion[kind]]
        if len(values) != len(ranges) or any(
            not in_bounds(value, *bounds) for value, bounds in zip(values, ranges, strict=True)
        ):
            raise ValueError(f"Invalid {kind} motion for {tower_id}")


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tower", help="Bake one tower by ID.")
    parser.add_argument("--replace", action="store_true", help="Replace existing scenes with freshly baked assets.")
    args = parser.parse_args()

    ids = set(read_json(ROOT / "data/towers/roster.json"))
    entries = {}
    for path in sorted((ASSET_ROOT / "blueprints").glob("*.json")):
        for entry in read_json(path):
            validate(entry)
            tower_id = entry["id"]
            if tower_id in entries:
                raise ValueError(f"Duplicate blueprint for {tower_id}")
            entries[tower_id] = entry
    if args.tower:
        if args.tower not in ids or args.tower not in entries:
            raise ValueError(f"No registered blueprint for {args.tower}")
        ids = {args.tower}
    elif set(entries) != ids:
        raise ValueError(f"Blueprint mismatch. Missing: {sorted(ids - entries.keys())}. Extra: {sorted(entries.keys() - ids)}")

    folder = ASSET_ROOT / "models"
    folder.mkdir(parents=True, exist_ok=True)
    count = 0
    for tower_id in sorted(ids):
        output = folder / f"{tower_id}.tscn"
        if output.exists() and not args.replace:
            continue
        output.write_text(TowerScene(entries[tower_id]).render(), encoding="utf-8")
        count += 1
    print(f"Baked {count} tower scenes. {len(ids) - count} existing scenes kept.")


if __name__ == "__main__":
    run()
