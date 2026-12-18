#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Đồng bộ tự động gói Night_Bus_Express_Package.rbxmx từ thư mục src/
Chạy lệnh: python tools/build_package_rbxmx.py
"""
import os
import sys
import uuid
import xml.sax.saxutils as saxutils

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_PATH = os.path.join(ROOT, "Night_Bus_Express_Package.rbxmx")

FOLDER_MAP = [
    ("Shared", os.path.join(ROOT, "src", "shared")),
    ("Server", os.path.join(ROOT, "src", "server")),
    ("Client", os.path.join(ROOT, "src", "client")),
]

GUIDE_SOURCE = """-- CACH BUNG GOI MODEL (.rbxmx) VAO PLACE CO SAN:
-- Copy doan lenh duoi day dan vao thanh Command Bar cua Roblox Studio:
local pkg = workspace:FindFirstChild('NightBusExpress_Package')
if pkg then
\tlocal rep = game:GetService('ReplicatedStorage')
\tlocal sss = game:GetService('ServerScriptService')
\tlocal sps = game:GetService('StarterPlayer'):WaitForChild('StarterPlayerScripts')
\tif rep:FindFirstChild('Shared') then rep.Shared:Destroy() end
\tif sss:FindFirstChild('Server') then sss.Server:Destroy() end
\tif sps:FindFirstChild('Client') then sps.Client:Destroy() end
\tpkg.Shared.Parent = rep
\tpkg.Server.Parent = sss
\tpkg.Client.Parent = sps
\tpkg:Destroy()
\tprint('[NightBusExpress v1.2] Da cai dat goi code thanh cong! Bam Play (F5) de choi ngay!')
end
"""


def escape_cdata(text: str) -> str:
    return text.replace("]]>", "]]]]><![CDATA[>")


def script_class_and_name(filename: str) -> tuple[str, str]:
    if filename.endswith(".server.luau"):
        return "Script", filename[: -len(".server.luau")]
    if filename.endswith(".client.luau"):
        return "LocalScript", filename[: -len(".client.luau")]
    return "ModuleScript", filename[: -len(".luau")]


def make_guid(key: str) -> str:
    return "{" + str(uuid.uuid5(uuid.NAMESPACE_DNS, f"nightbusexpress.{key}")).upper() + "}"


def main() -> int:
    ref_counter = 0

    def next_ref() -> str:
        nonlocal ref_counter
        ref_counter += 1
        return f"RBX{ref_counter:05d}"

    lines = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        "\t<External>null</External>",
        "\t<External>nil</External>",
        f'\t<Item class="Folder" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">NightBusExpress_Package</string>',
        "\t\t</Properties>",
        f'\t\t<Item class="Script" referent="{next_ref()}">',
        "\t\t\t<Properties>",
        '\t\t\t\t<string name="Name">HUONG_DAN_BUNG_GOI</string>',
        f'\t\t\t\t<string name="ScriptGuid">{make_guid("guide")}</string>',
        '\t\t\t\t<bool name="Disabled">true</bool>',
        f'\t\t\t\t<ProtectedString name="Source"><![CDATA[{escape_cdata(GUIDE_SOURCE)}]]></ProtectedString>',
        "\t\t\t</Properties>",
        "\t\t</Item>",
    ]

    total_scripts = 0
    for folder_name, folder_path in FOLDER_MAP:
        lines.extend(
            [
                f'\t\t<Item class="Folder" referent="{next_ref()}">',
                "\t\t\t<Properties>",
                f'\t\t\t\t<string name="Name">{saxutils.escape(folder_name)}</string>',
                "\t\t\t</Properties>",
            ]
        )
        for fn in sorted(os.listdir(folder_path)):
            if not fn.endswith(".luau"):
                continue
            cls, obj_name = script_class_and_name(fn)
            full_path = os.path.join(folder_path, fn)
            with open(full_path, "r", encoding="utf-8") as fh:
                source = fh.read().replace("\r\n", "\n")
            total_scripts += 1
            lines.extend(
                [
                    f'\t\t\t<Item class="{cls}" referent="{next_ref()}">',
                    "\t\t\t\t<Properties>",
                    f'\t\t\t\t\t<string name="Name">{saxutils.escape(obj_name)}</string>',
                    f'\t\t\t\t\t<string name="ScriptGuid">{make_guid(f"{folder_name}.{obj_name}")}</string>',
                    f'\t\t\t\t\t<ProtectedString name="Source"><![CDATA[{escape_cdata(source)}]]></ProtectedString>',
                    "\t\t\t\t</Properties>",
                    "\t\t\t</Item>",
                ]
            )
        lines.append("\t\t</Item>")

    lines.extend(["\t</Item>", "</roblox>", ""])

    with open(OUTPUT_PATH, "w", encoding="utf-8", newline="\n") as out:
        out.write("\n".join(lines))

    print(f"Built package {os.path.basename(OUTPUT_PATH)} ({total_scripts} Luau scripts synced from src/)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
