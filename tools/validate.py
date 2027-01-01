#!/usr/bin/env python3
"""Static validation for the Threnvale scaffold (no Godot binary needed).

Checks: required files exist, GDScript delimiter balance and tab
indentation, quest chain shape, referenced scripts exist, compose file
mentions both services and localhost binding. This is NOT a substitute
for opening the project in Godot.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors = []
warnings = []

REQUIRED = [
    "project.godot", "icon.svg", "README.md", "ARCHITECTURE.md",
    "scenes/main.tscn",
    "scripts/main.gd", "scripts/player.gd", "scripts/mob.gd",
    "scripts/npc.gd", "scripts/game_state.gd", "scripts/quest_data.gd",
    "server/docker-compose.yml", "server/README.md",
    "server/modules/threnvale.lua",
    "docs/TERRAIN3D_EFFEKSEER.md",
]
for rel in REQUIRED:
    if not (ROOT / rel).is_file():
        errors.append(f"missing file: {rel}")

# project.godot sanity
project = (ROOT / "project.godot").read_text() if (ROOT / "project.godot").exists() else ""
for needle in ["config_version=5", "run/main_scene", "Jolt Physics"]:
    if needle not in project:
        errors.append(f"project.godot missing: {needle}")
for action in ["move_forward", "move_back", "move_left", "move_right",
               "jump", "interact", "target_next",
               "ability_1", "ability_2", "ability_3"]:
    if action not in project:
        errors.append(f"project.godot missing input action: {action}")

# GDScript checks
for gd in sorted((ROOT / "scripts").glob("*.gd")):
    text = gd.read_text()
    # Strip strings and comments for delimiter counting.
    stripped = re.sub(r'"(?:[^"\\]|\\.)*"', '""', text)
    stripped = re.sub(r"#.*", "", stripped)
    for open_c, close_c in [("(", ")"), ("[", "]"), ("{", "}")]:
        if stripped.count(open_c) != stripped.count(close_c):
            errors.append(
                f"{gd.name}: unbalanced {open_c}{close_c} "
                f"({stripped.count(open_c)} vs {stripped.count(close_c)})")
    for i, line in enumerate(text.splitlines(), 1):
        if line.startswith("    ") and line.strip():
            warnings.append(f"{gd.name}:{i}: space indentation (GDScript prefers tabs)")
            break
        if "\t " in line[: len(line) - len(line.lstrip())]:
            warnings.append(f"{gd.name}:{i}: mixed tab/space indentation")
            break
    if "func _ready" not in text and gd.name != "quest_data.gd" and gd.name != "game_state.gd":
        warnings.append(f"{gd.name}: no _ready()")

# Cross-references: preloads and class names
main = (ROOT / "scripts/main.gd").read_text()
for rel in re.findall(r'preload\("res://([^"]+)"\)', main):
    if not (ROOT / rel).is_file():
        errors.append(f"main.gd preloads missing file: {rel}")
for cls in ["GameState", "QuestData", "ThrenvalePlayer", "ThrenvaleMob", "ThrenvaleNpc"]:
    found = any(f"class_name {cls}" in p.read_text()
                for p in (ROOT / "scripts").glob("*.gd"))
    if not found:
        errors.append(f"class_name not defined anywhere: {cls}")

# Quest chain shape
quest_text = (ROOT / "scripts/quest_data.gd").read_text()
quest_ids = re.findall(r'"id":\s*"([^"]+)"', quest_text)
if len(quest_ids) != 5:
    errors.append(f"expected 5 quests, found {len(quest_ids)}: {quest_ids}")
for kind in ["thornback_boar", "sunpetal", "duskfang_wolf", "ember_shard", "old_bristle"]:
    if kind not in quest_text:
        errors.append(f"quest target_kind missing: {kind}")
    if kind not in main:
        errors.append(f"quest target_kind {kind} never spawned in main.gd")

# No WoW IP strings in code (docs may mention WoW to say it's excluded)
for gd in sorted((ROOT / "scripts").glob("*.gd")):
    text = gd.read_text().lower()
    for banned in ["azeroth", "stormwind", "orgrimmar", "blizzard"]:
        if banned in text:
            errors.append(f"{gd.name}: contains banned IP term: {banned}")

# Compose sanity
compose = (ROOT / "server/docker-compose.yml").read_text()
for needle in ["heroiclabs/nakama", "postgres", "127.0.0.1:7350", "127.0.0.1:7351"]:
    if needle not in compose:
        errors.append(f"docker-compose.yml missing: {needle}")
try:
    import yaml  # type: ignore
    parsed = yaml.safe_load(compose)
    services = set(parsed.get("services", {}).keys())
    if services != {"nakama", "postgres"}:
        errors.append(f"compose services unexpected: {services}")
except ImportError:
    warnings.append("PyYAML not installed; compose YAML not parsed")
except Exception as exc:  # noqa: BLE001
    errors.append(f"docker-compose.yml YAML parse failed: {exc}")

for warning in warnings:
    print(f"WARN: {warning}")
if errors:
    for error in errors:
        print(f"ERROR: {error}")
    print(f"\nFAILED: {len(errors)} error(s), {len(warnings)} warning(s)")
    sys.exit(1)
print(f"OK: all static checks passed ({len(warnings)} warning(s))")
print("NOTE: Godot binary was not available; open in Godot 4.3+ for the real test.")
