#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Công cụ tự kiểm định tính toàn vẹn dự án ngay bên trong Antigravity IDE:
Chạy lệnh: python tools/verify_project.py
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

LEXER_RE = re.compile(
    r'--\[\[.*?\]\]|--[^\n]*|\[\[.*?\]\]|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',
    re.S,
)


def strip_comments_strings(code: str) -> str:
    def _repl(match: re.Match[str]) -> str:
        text = match.group(0)
        if text.startswith("--"):
            return " "
        return '""'

    return LEXER_RE.sub(_repl, code)

def main() -> int:
    errors = []
    # 1. Check JSON configs
    for rel in ["default.project.json", "sourcemap.json", ".luaurc", ".vscode/settings.json", ".vscode/tasks.json"]:
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            errors.append(f"Missing config file: {rel}")
        else:
            try:
                json.load(open(p, "r", encoding="utf-8"))
            except Exception as e:
                errors.append(f"Invalid JSON in {rel}: {e}")

    # 2. Check Luau files & Remote contracts
    remotes_path = os.path.join(ROOT, "src", "shared", "RemotesInit.luau")
    remotes_code = open(remotes_path, "r", encoding="utf-8").read()
    declared_remotes = set(re.findall(r'"([A-Za-z0-9_]+)"', remotes_code.split("local REMOTE_NAMES")[1].split("}")[0]))
    server_used_remotes = set()
    client_used_remotes = set()

    luau_count = 0
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "src")):
        for fn in sorted(filenames):
            if not fn.endswith(".luau"):
                continue
            luau_count += 1
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT)
            code = open(full, "r", encoding="utf-8").read()
            if not code.startswith("--!strict"):
                errors.append(f"{rel}: Missing --!strict header")
            cleaned = strip_comments_strings(code)
            pairs = {')': '(', ']': '[', '}': '{'}
            stack = []
            for ch in cleaned:
                if ch in '([{':
                    stack.append(ch)
                elif ch in ')]}':
                    if not stack or stack[-1] != pairs[ch]:
                        errors.append(f"{rel}: Unbalanced bracket {ch}")
                        break
                    stack.pop()
            if stack:
                errors.append(f"{rel}: Unclosed brackets {stack}")

            # Cổng kiểm định AGENTS.md: cấm chuỗi nil-unsafe, giới hạn Shadows = true và kiểm tra dọn bảng [Player]
            nil_unsafe = re.findall(r'\.(Occupant|PrimaryPart|Character|CurrentCamera)\.', cleaned)
            if nil_unsafe:
                errors.append(f"{rel}: Unsafe nil chained property access {nil_unsafe}")

            wb_light_shadow_count = 0
            for line_no, raw_line in enumerate(code.splitlines(), start=1):
                clean_line = strip_comments_strings(raw_line)
                if re.search(r'(?<!Global)\bShadows\s*=\s*true\b', clean_line):
                    if fn != "WorldBuilder.luau":
                        errors.append(f"{rel}:{line_no}: Shadows = true is forbidden outside WorldBuilder main headlights")
                    else:
                        wb_light_shadow_count += 1
            if fn == "WorldBuilder.luau" and wb_light_shadow_count > 1:
                errors.append(f"{rel}: Expected only 1 SpotLight Shadows = true (main headlights), found {wb_light_shadow_count}")

            if re.search(r'\[\s*Player\s*\]', cleaned) and fn != "DataManager.luau":
                if "PlayerRemoving" not in cleaned:
                    errors.append(f"{rel}: Uses [Player] table without Players.PlayerRemoving cleanup")

            for m in re.findall(r'GetEvent\("([A-Za-z0-9_]+)"\)', code):
                if m not in declared_remotes:
                    errors.append(f"{rel}: Undeclared RemoteEvent '{m}'")
                if os.path.basename(dirpath) == "server":
                    server_used_remotes.add(m)
                elif os.path.basename(dirpath) == "client":
                    client_used_remotes.add(m)

    for remote_name in sorted(declared_remotes):
        if remote_name not in server_used_remotes:
            errors.append(f"RemotesInit: Declared RemoteEvent '{remote_name}' is never used in src/server/")
        if remote_name not in client_used_remotes:
            errors.append(f"RemotesInit: Declared RemoteEvent '{remote_name}' is never used in src/client/")

    # 2B. Check AGENTS.md 3D Anchor Contract on WorldBuilder.luau
    wb_path = os.path.join(ROOT, "src", "server", "WorldBuilder.luau")
    wb_code = open(wb_path, "r", encoding="utf-8").read()
    required_anchors = [
        "NightBus",
        "Chassis",
        "RootAttachment",
        "BusAlignPosition",
        "BusAlignOrientation",
        "EngineSound",
        "HornSound",
        "SwitchSound",
        "RepairSound",
        "CrashSound",
        "DriverSeat",
        "HeadlightLeft",
        "HeadlightRight",
        "BeamLight",
        "RefuelPoint",
        "SupplyBusPrompt",
        "WindowFolder",
        "Window_1",
        "Window_2",
        "Window_3",
        "Window_4",
        "RepairWindowPrompt",
    ]
    for anchor in required_anchors:
        if f'"{anchor}"' not in wb_code:
            errors.append(f"WorldBuilder.luau: Missing required 3D Anchor Contract name '{anchor}'")

    # 3. Check Luau block keyword balance (function / if / do / repeat vs end / until)
    expr_prefixes = {"=", "return", "(", ",", "{", "or", "and", "not", "+", "-", "*", "/", ".."}
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "src")):
        for fn in sorted(filenames):
            if not fn.endswith(".luau"):
                continue
            rel = os.path.relpath(os.path.join(dirpath, fn), ROOT)
            cleaned = strip_comments_strings(open(os.path.join(dirpath, fn), "r", encoding="utf-8").read())
            toks = re.findall(r'[A-Za-z_][A-Za-z0-9_]*|::|==|~=|<=|>=|\.\.|[^\s]', cleaned)
            depth = 0
            prev = ";"
            for t in toks:
                if prev in (".", ":"):
                    prev = t
                    continue
                if t == "function":
                    depth += 1
                elif t == "if" and prev not in expr_prefixes:
                    depth += 1
                elif t in ("do", "repeat"):
                    depth += 1
                elif t in ("end", "until"):
                    depth -= 1
                    if depth < 0:
                        errors.append(f"{rel}: Extra '{t}'")
                        break
                prev = t
            if depth != 0:
                errors.append(f"{rel}: Unbalanced Luau blocks (depth={depth})")

    # 4. Check .rbxlx & .rbxmx XML integrity AND 100% source parity with src/
    expected_sources = {}
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "src")):
        for fn in sorted(filenames):
            if not fn.endswith(".luau"):
                continue
            if fn.endswith(".server.luau"):
                script_name = fn[:-len(".server.luau")]
            elif fn.endswith(".client.luau"):
                script_name = fn[:-len(".client.luau")]
            else:
                script_name = fn[:-len(".luau")]
            with open(os.path.join(dirpath, fn), "r", encoding="utf-8") as fh:
                expected_sources[script_name] = fh.read().replace("\r\n", "\n")

    xml_count = 0
    for fn in sorted(os.listdir(ROOT)):
        if fn.endswith((".rbxlx", ".rbxmx")):
            xml_count += 1
            try:
                tree = ET.parse(os.path.join(ROOT, fn))
                xml_sources = {}
                for item in tree.getroot().iter("Item"):
                    if item.attrib.get("class") not in ("Script", "LocalScript", "ModuleScript"):
                        continue
                    props = item.find("Properties")
                    if props is None:
                        continue
                    name_val = None
                    src_val = None
                    for prop in props:
                        pname = prop.attrib.get("name")
                        if pname == "Name":
                            name_val = prop.text or ""
                        elif pname == "Source":
                            src_val = (prop.text or "").replace("\r\n", "\n")
                    if name_val and name_val != "HUONG_DAN_BUNG_GOI" and src_val is not None:
                        xml_sources[name_val] = src_val
                for sname, sbody in expected_sources.items():
                    if sname not in xml_sources:
                        errors.append(f"{fn}: Missing script '{sname}' from src/")
                    elif xml_sources[sname] != sbody:
                        errors.append(f"{fn}: Script '{sname}' is out of sync with src/")
            except Exception as e:
                errors.append(f"Invalid Roblox XML in {fn}: {e}")

    if errors:
        print("[VERIFY FAILED]")
        for err in errors:
            print(" -", err)
        return 1

    print(f"[VERIFY PASSED] {luau_count} Luau strict modules, {len(declared_remotes)} RemoteEvents, {xml_count} Roblox XML packages OK!")
    return 0

if __name__ == "__main__":
    sys.exit(main())
