#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Công cụ tự kiểm định tính toàn vẹn dự án ngay bên trong Antigravity IDE:
Chạy lệnh: python tools/verify_project.py
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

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
    parser = argparse.ArgumentParser()
    parser.add_argument("--release", action="store_true", help="Enforce LIVE release gate (6 real Id > 0 and DEV_FREE_TEST_IN_STUDIO = false)")
    args = parser.parse_args()

    errors = []
    # 1. Check JSON configs and QA checklist
    for rel in ["default.project.json", "sourcemap.json", ".luaurc", ".vscode/settings.json", ".vscode/tasks.json"]:
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            errors.append(f"Missing config file: {rel}")
        else:
            try:
                json.load(open(p, "r", encoding="utf-8"))
            except Exception as e:
                errors.append(f"Invalid JSON in {rel}: {e}")
    if not os.path.exists(os.path.join(ROOT, "QA_RELEASE_CHECKLIST.md")):
        errors.append("Missing QA_RELEASE_CHECKLIST.md")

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

            if re.search(r':\s*any\b', cleaned):
                errors.append(f"{rel}: Forbidden `: any` type annotation found")
            for dep_pat, dep_label in [
                (r':\s*AwardBadge\s*\(', "Deprecated BadgeService:AwardBadge() — use AwardBadgeAsync()"),
                (r':\s*IsFriendsWith\s*\(', "Deprecated Player:IsFriendsWith() — use IsFriendsWithAsync()"),
                (r'(?<!task\.)\bwait\s*\(', "Deprecated wait()"),
                (r'(?<!task\.)\bspawn\s*\(', "Deprecated spawn()"),
                (r'(?<!task\.)\bdelay\s*\(', "Deprecated delay()"),
                (r'\bBodyVelocity\b', "Deprecated BodyVelocity"),
                (r'\bBodyGyro\b', "Deprecated BodyGyro"),
            ]:
                if re.search(dep_pat, cleaned):
                    errors.append(f"{rel}: {dep_label}")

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

    # 2C. DataManager SessionLock / durability guards
    dm_code = open(os.path.join(ROOT, "src", "server", "DataManager.luau"), "r", encoding="utf-8").read()
    for req_tok in ("SessionLock", "IsReady", "UpdateAsync", "ProcessedReceipts", "BindToClose"):
        if req_tok not in dm_code:
            errors.append(f"DataManager.luau: Missing required durability guard '{req_tok}'")

    if errors:
        print("[VERIFY FAILED]")
        for err in errors:
            print(" -", err)
        return 1

    # 5. External Roblox toolchain (Selene, Rojo, luau-lsp)
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.rokit' / 'bin'}{os.pathsep}{env.get('PATH', '')}"

    selene = shutil.which("selene", path=env["PATH"])
    if selene:
        r = subprocess.run([selene, "src"], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        if r.returncode != 0:
            print(f"[VERIFY FAILED] Selene:\n{r.stdout}\n{r.stderr}")
            return 1
        print("[PASS] Selene lint (0 errors, 0 warnings)")
    elif args.release:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: selene not found in PATH")
        return 1

    rojo = shutil.which("rojo", path=env["PATH"])
    if rojo:
        with tempfile.TemporaryDirectory() as tmp:
            out_rbxl = Path(tmp) / "check.rbxl"
            r = subprocess.run([rojo, "build", "default.project.json", "-o", str(out_rbxl)], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
            if r.returncode != 0 or not out_rbxl.exists():
                print(f"[VERIFY FAILED] Rojo build:\n{r.stdout}\n{r.stderr}")
                return 1
        print("[PASS] Rojo build verified")
    elif args.release:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: rojo not found in PATH")
        return 1

    lsp = env.get("LUAU_LSP_BIN")
    if not (lsp and Path(lsp).exists()):
        lsp = shutil.which("luau-lsp", path=env["PATH"])
    defs = env.get("LUAU_DEFS")
    if lsp and defs and Path(defs).exists():
        r = subprocess.run(
            [lsp, "analyze", "--platform=roblox", f"--definitions={defs}", "--sourcemap=sourcemap.json", "src"],
            cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8"
        )
        out = (r.stdout or "") + (r.stderr or "")
        errs = [ln for ln in out.splitlines() if re.search(r"TypeError|SyntaxError|DeprecatedApi|UnknownGlobal|Sourcemap parsing failed", ln)]
        if errs:
            print("[VERIFY FAILED] luau-lsp errors:\n" + "\n".join(errs[:40]))
            return 1
        print("[PASS] Extra: luau-lsp strict type check (0 errors, sourcemap synced)")
    elif args.release:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: luau-lsp/LUAU_DEFS not found")
        return 1
    else:
        print("[SKIP] Extra: luau-lsp (set LUAU_LSP_BIN & LUAU_DEFS)")

    lune = env.get("LUNE_BIN")
    if not (lune and Path(lune).exists()):
        lune = shutil.which("lune", path=env["PATH"])
    tests_entry = Path(ROOT) / "tests" / "run.luau"
    if lune and tests_entry.exists():
        r = subprocess.run([lune, "run", "tests/run.luau"], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        if r.returncode != 0:
            print(f"[VERIFY FAILED] Lune layout tests:\n{r.stdout}\n{r.stderr}")
            return 1
        print(f"[PASS] Extra: {(r.stdout or '').strip()}")
    elif args.release:
        print("[VERIFY FAILED] RELEASE GATE BLOCKED: lune not found")
        return 1
    else:
        print("[SKIP] Extra: lune (set LUNE_BIN)")

    # 6. Release readiness & --release gate
    mon_raw = open(os.path.join(ROOT, "src", "shared", "MonetizationConfig.luau"), "r", encoding="utf-8").read()
    mon_code = strip_comments_strings(mon_raw)
    zero_ids = len(re.findall(r"\bId\s*=\s*0\b", mon_code))
    studio_free = bool(re.search(r"DEV_FREE_TEST_IN_STUDIO\s*=\s*true\b", mon_code))
    gc_raw = open(os.path.join(ROOT, "src", "shared", "GameConfig.luau"), "r", encoding="utf-8").read()
    gc_code = strip_comments_strings(gc_raw)
    place_zero = bool(re.search(r"GAMEPLAY_PLACE_ID\s*=\s*0\b", gc_code))
    badge_zero = len(re.findall(r"\bId\s*=\s*0\b", gc_code.split("GameConfig.BADGES", 1)[1].split("\n}", 1)[0])) if "GameConfig.BADGES" in gc_code else 0

    if args.release:
        rel_errs = []
        if zero_ids > 0:
            rel_errs.append(f"{zero_ids} monetization Id entries are still 0 in MonetizationConfig.luau")
        if studio_free:
            rel_errs.append("DEV_FREE_TEST_IN_STUDIO must be false for LIVE publish")
        if rel_errs:
            for re_msg in rel_errs:
                print(f"[FAIL] RELEASE GATE BLOCKED: {re_msg}")
            return 1
        print(f"[PASS] LIVE Release Gate verified (GAMEPLAY_PLACE_ID=0? {place_zero}, unset badges={badge_zero})")
    else:
        print(f"[INFO] Release readiness: {zero_ids} unset monetization Ids, {badge_zero} unset badges, GAMEPLAY_PLACE_ID_zero={place_zero}, DEV_FREE_TEST_IN_STUDIO={studio_free}")

    print(f"[VERIFY PASSED] {luau_count} Luau strict modules, {len(declared_remotes)} RemoteEvents, {xml_count} Roblox XML packages OK!")
    return 0

if __name__ == "__main__":
    sys.exit(main())
