"""Package the Windows ZIP and verify the universal macOS export.

Run after exporting both desktop presets. Leave Godot's signed app bundle intact.
"""
from hashlib import sha256
from pathlib import Path
from plistlib import loads
from struct import unpack_from
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile

from package_deck import NOTICES, ROOT, check_pack, require

BUILD = ROOT / "build"
APP = "Gloamdeep.app/Contents/"


def check_universal(data):
    magic, count = unpack_from(">II", data)
    require((magic, count) == (0xCAFEBABE, 2), "Expected a two-architecture binary")
    cpus = set()
    for index in range(count):
        cpu, _, start, length, _ = unpack_from(">5I", data, 8 + 20 * index)
        cpus.add(cpu)
        end = start + length
        require(end <= len(data), "Truncated Mach-O slice")
        magic, cpu_id, _, kind, ncmds, command_bytes = unpack_from("<6I", data, start)
        require((magic, cpu_id, kind) == (0xFEEDFACF, cpu, 2), "Invalid Mach-O header")
        pos = start + 32
        signed = False
        for _ in range(ncmds):
            cmd, size = unpack_from("<II", data, pos)
            require(size >= 8 and pos + size <= end, "Invalid Mach-O load command")
            if cmd == 0x1D:
                off, size_sig = unpack_from("<II", data, pos + 8)
                signed = (off + size_sig <= length and size_sig > 12
                          and unpack_from(">I", data, start + off)[0] == 0xFADE0CC0)
            pos += size
        require(signed and pos == start + 32 + command_bytes, "Missing code signature")
    require(cpus == {0x01000007, 0x0100000C}, "Expected x86_64 and arm64")


def check_mac():
    with ZipFile(BUILD / "Gloamdeep-macOS.zip") as z:
        require(z.testzip() is None, "Invalid macOS ZIP")
        info = loads(z.read(APP + "Info.plist"))
        binary = APP + "MacOS/" + info["CFBundleExecutable"]
        require(info["CFBundleIdentifier"] == "com.whimsyman.gloamdeep", "Wrong bundle")
        version = info["CFBundleShortVersionString"]
        project = (ROOT / "project.godot").read_text(encoding="utf8")
        require(f'config/version="{version}"' in project, "Incorrect release version")
        require(z.getinfo(binary).external_attr >> 16 & 0o111, "App is not executable")
        check_universal(z.read(binary))
        entries = loads(z.read(APP + "_CodeSignature/CodeResources"))["files2"]
        require("Resources/Gloamdeep.pck" in entries, "Missing pack in signature")
        for name, record in entries.items():
            require(sha256(z.read(APP + name)).digest() == record["hash2"], name)
        pack = z.read(APP + "Resources/Gloamdeep.pck")
        # A standalone pack has no embedded-executable length footer.
        check_pack(pack + len(pack).to_bytes(8, "little") + b"GDPC", "macOS universal")


def package_windows():
    exe = BUILD / "Gloamdeep.exe"
    data = exe.read_bytes()
    offset, = unpack_from("<I", data, 60)
    require(data[:2] == b"MZ" and unpack_from("<4sH", data, offset) == (b"PE\0\0", 0x8664),
            "Expected a Windows x64 executable")
    size, = unpack_from("<Q", data, len(data) - 12)
    check_pack(memoryview(data)[-12 - size:], "Windows x64")
    output = BUILD / "Gloamdeep-Windows.zip"
    with NamedTemporaryFile(dir=BUILD, delete=False, suffix=".tmp") as f:
        temporary = Path(f.name)
    files = [ROOT / "README.md", ROOT / "net/README.md"]
    files.extend(ROOT / "assets" / name for name in NOTICES)
    files.extend(sorted((ROOT / "docs").glob("*.png")))
    try:
        with ZipFile(temporary, "w", ZIP_DEFLATED, compresslevel=6) as z:
            z.write(exe, "Gloamdeep/" + exe.name)
            for path in files:
                z.write(path, "Gloamdeep/" + path.relative_to(ROOT).as_posix())
        with ZipFile(temporary) as z:
            require(z.testzip() is None, "Corrupt Windows ZIP")
            require(z.read("Gloamdeep/" + exe.name) == data, "Executable changed")
        temporary.replace(output)
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    check_mac()
    package_windows()
