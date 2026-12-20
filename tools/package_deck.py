"""Check a native Godot 4.7.2 Linux release and write a Steam Deck ZIP.

Run from the project folder after exporting the Linux preset:
    python tools/package_deck.py [build/Gloamdeep-Linux.zip]
"""

import argparse
from hashlib import md5, sha256
from pathlib import Path
from struct import unpack_from
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "build/Gloamdeep.x86_64"
NOTICES = ("alegreyasans.txt", "cinzel.txt", "pirataone.txt",
           "godot-COPYRIGHT.txt", "godot-LICENSE.txt")


def require(valid, message):
    if not valid:
        raise ValueError(message)


def embedded_pack(elf):
    """Locate the mounted pack using the Linux executable's section table."""
    require(elf[:6] == b"\x7fELF\x02\x01" and unpack_from("<H", elf, 18)[0] == 62,
            "Expected a 64-bit little-endian x86-64 ELF executable")
    sections, = unpack_from("<Q", elf, 40)
    stride, count, names = unpack_from("<HHH", elf, 58)
    require(stride == 64 and names < count and sections + count * stride <= len(elf),
            "Invalid ELF section table")
    strings, = unpack_from("<Q", elf, sections + names * stride + 24)
    for index in range(count):
        header = sections + index * stride
        name, = unpack_from("<I", elf, header)
        if elf[strings + name:strings + name + 4] == b"pck\0":
            start, size = unpack_from("<QQ", elf, header + 24)
            require(start + size == len(elf), "Missing or truncated embedded pack")
            return memoryview(elf)[start:]
    raise ValueError("Export the Linux preset with binary_format/embed_pck enabled")


def check_pack(pack, platform="Linux x86-64"):
    """Validate the unencrypted Godot pack and every member's stored checksum."""
    magic, fmt, major, minor, patch, flags, base, directory = unpack_from("<4s5IQQ", pack)
    require((magic, fmt, major, minor, patch, flags) == (b"GDPC", 4, 4, 7, 2, 2),
            "Expected a Godot 4.7.2 release with an embedded unencrypted PCK")
    require(unpack_from("<Q4s", pack, len(pack) - 12) == (len(pack) - 12, b"GDPC"),
            "PCK footer does not match the executable")
    count, = unpack_from("<I", pack, directory)
    cursor = directory + 4
    seen = set()
    for _ in range(count):
        length, = unpack_from("<I", pack, cursor)
        cursor += 4
        name = bytes(pack[cursor:cursor + length]).rstrip(b"\0").decode()
        cursor += length
        offset, size, digest, flags = unpack_from("<QQ16sI", pack, cursor)
        cursor += 36
        end = base + offset + size
        require(name not in seen and end <= directory and not flags, f"Bad entry {name}")
        data = pack[base + offset:end]
        require(md5(data, usedforsecurity=False).digest() == digest, f"Bad checksum for {name}")
        require(not name.startswith("tests/"), f"Development file in export: {name}")
        seen.add(name)
    # Embedded exports align the end of the executable to eight bytes.
    # Depending on the path lengths the directory has a four-byte zero pad.
    padding = len(pack) - 12 - cursor
    require(padding in (0, 4) and not any(pack[cursor:-12]),
            "PCK directory length mismatch")
    required = {"main.tscn.remap", "main.gdc", "project.binary", "game/run.gdc",
                "game/grimoire.gdc", "game/motion.gdc", "game/arcana.gdc", "game/treasures.gdc",
                "game/vault_gear.gdc", "game/vigils_fx.gdc", "game/vigil.gdshader",
                "world/belfry.gdc", "ui/input_meter.gdc", "ui/controller_family.gdc",
                "ui/pad.gdc", "ui/focus.gdc", "ui/typewriter.gdc", "ui/pad_guide.gdc", "world/dungeon.gdc", "world/water.gdshader"}
    required.update("assets/" + name for name in NOTICES)
    require(required <= seen, f"Missing runtime files: {sorted(required - seen)}")
    print(f"Verified {platform} executable and {count} embedded resources")


def package(output):
    require(output.suffix.lower() == ".zip", "Output must be a ZIP file")
    game = GAME.read_bytes()
    check_pack(embedded_pack(game))
    files = [ROOT / "README.md", ROOT / "net/README.md"]
    files.extend(ROOT / "assets" / name for name in NOTICES)
    files.extend(sorted((ROOT / "docs").glob("*.png")))
    output.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=output.parent, delete=False, suffix=".tmp") as pending:
        temporary = Path(pending.name)
    try:
        with ZipFile(temporary, "w") as archive:
            for source in [GAME, *files]:
                name = GAME.name if source == GAME else source.relative_to(ROOT).as_posix()
                # Stable entry order and timestamps. Preserve the execute bit
                # across a Windows build machine and a Linux file manager.
                info = ZipInfo("Gloamdeep/" + name, (1980, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = (0o100755 if source == GAME else 0o100644) << 16
                data = game if source == GAME else source.read_bytes()
                archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=6)
        with ZipFile(temporary) as archive:
            binary = archive.getinfo("Gloamdeep/" + GAME.name)
            require(binary.external_attr >> 16 == 0o100755, "Missing execute permission")
            require(archive.testzip() is None, "Corrupt ZIP")
        temporary.replace(output)
    finally:
        temporary.unlink(missing_ok=True)
    print(f"{sha256(output.read_bytes()).hexdigest()}  {output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", type=Path, default=ROOT / "build/Gloamdeep-Linux.zip")
    package(parser.parse_args().output)
