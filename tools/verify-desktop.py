"""Check the actual ZIPs, including Godot's cross-exported Windows resources."""
from pathlib import Path
import os
import plistlib
import struct
import subprocess
import sys
import tempfile
import zipfile


def require(ok, message):
    if not ok:
        raise SystemExit("Release check failed: " + message)


def check_x64(data, name, is_dll=False):
    require(len(data) >= 64 and data[:2] == b"MZ", f"invalid {name}")
    pe = struct.unpack_from("<I", data, 60)[0]
    require(pe + 24 <= len(data) and data[pe:pe + 6] == b"PE\0\0\x64\x86", f"expected x64 {name}")
    characteristics = struct.unpack_from("<H", data, pe + 22)[0]
    require(bool(characteristics & 0x2000) == is_dll, f"unexpected executable type for {name}")
    return pe


def check_windows(exe, version):
    pe = check_x64(exe, "Double Touch.exe")
    require(exe[-4:] == b"GDPC", "missing embedded game pack")
    count = struct.unpack_from("<H", exe, pe + 6)[0]
    start = pe + 24 + struct.unpack_from("<H", exe, pe + 20)[0]
    for i in range(count):
        offset = start + 40 * i
        if exe[offset:offset + 8].rstrip(b"\0") == b".rsrc":
            length, position = struct.unpack_from("<II", exe, offset + 16)
            resources = exe[position:position + length]
            break
    else:
        raise SystemExit("Missing Windows resources")
    # Inspect only .rsrc, not the project strings in the appended game data.
    for key, value in {"FileDescription": "Double Touch", "ProductName": "Double Touch",
                       "CompanyName": "SnackKing", "FileVersion": version + ".0",
                       "ProductVersion": version + ".0"}.items():
        part = resources.partition((key + "\0").encode("utf-16le"))[2]
        require(part.lstrip(b"\0").startswith((value + "\0").encode("utf-16le")), key)
    for side in (16, 32, 48, 64, 128, 256):
        header = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + struct.pack(">II", side, side)
        require(header in resources, f"missing {side}px Windows icon")
    print("Windows x64, embedded game, six icon sizes and version resources verified")


def verify(folder, version):
    guide = Path("docs/store/INSTALL.txt").read_bytes()
    stem = f"Double-Touch-{version}"
    dll = "libwebrtc_native.windows.template_release.x86_64.dll"
    with zipfile.ZipFile(folder / (stem + "-Windows-x64.zip")) as z:
        require(sorted(z.namelist()) == sorted(["Double Touch.exe", dll, "START HERE.txt", "NOTICES.txt"]),
                "unexpected or missing Windows payload")
        check_windows(z.read("Double Touch.exe"), version)
        check_x64(z.read(dll), dll, is_dll=True)
        notices = z.read("NOTICES.txt")
        instructions = z.read("START HERE.txt")
        require(notices and instructions.endswith(guide) and version.encode() in instructions, "Windows guide or notices")
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ditto", "-x", "-k", folder / (stem + "-Mac.zip"), tmp], check=True)
        app = Path(tmp) / "Double Touch.app"
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
        require(info["CFBundleName"] == "Double Touch" and
                info["CFBundleVersion"] == info["CFBundleShortVersionString"] == version, "Mac version")
        require((app / "Contents/Resources/NOTICES.txt").read_bytes() == notices, "Mac notices")
        require((Path(tmp) / "START HERE.txt").read_bytes() == instructions, "Mac guide")
        require(any((app / "Contents/Frameworks").glob("*webrtc*.framework")), "Mac WebRTC library")
        encoder = app / "Contents/MacOS/epee-encode"
        require(encoder.is_file() and os.access(encoder, os.X_OK), "Mac replay encoder")
    print("Mac bundle, signature, version, encoder, WebRTC, notices and both installation guides verified")


if __name__ == "__main__":
    verify(Path(sys.argv[1]), sys.argv[2])
