"""Checks the exported Mac app and puts it in one zip with the read-me and the licences. Used by tools/build_mac.sh.
Copies entry by entry: unpacking on Windows would lose the mark that says "this file is a program"."""
import os
import struct
import sys
import zipfile

folder, read_me, version = sys.argv[1:4]
app = zipfile.ZipFile(os.path.join(folder, "app.zip"))
problems = []
programs = [i for i in app.infolist() if "/Contents/MacOS/" in i.filename and not i.is_dir()]
if len(programs) != 1 or not (programs[0].external_attr >> 16) & 0o111:
    problems.append("the program inside is missing or not marked as a program")
data = app.read(programs[0])
kinds = {}
for number in range(struct.unpack(">I", data[4:8])[0]):
    kind, _, start, size, _ = struct.unpack(">IIIII", data[8 + 20 * number:28 + 20 * number])
    part = data[start:start + size]
    at, signed = 32, False
    for _ in range(struct.unpack("<I", part[16:20])[0]):
        what, length = struct.unpack("<II", part[at:at + 8])
        signed = signed or what == 0x1D
        at += length
    kinds[{0x1000007: "Intel", 0x100000C: "M-series"}.get(kind, hex(kind))] = signed
if kinds != {"Intel": True, "M-series": True}:
    problems.append(f"not both kinds of Mac, or not signed: {kinds}")
info = app.read(next(i for i in app.infolist() if i.filename.endswith(".app/Contents/Info.plist"))).decode()
if f"<string>{version}</string>" not in info:
    problems.append(f"the app does not say version {version}")
if not any(i.filename.endswith("CodeResources") for i in app.infolist()):
    problems.append("no signature folder")
if problems:
    sys.exit("NOT zipped: " + "; ".join(problems))
target = os.path.join(folder, f"PartyInvaders-Mac-{version}.zip")
with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as done:
    for entry in app.infolist():
        done.writestr(entry, app.read(entry))
    done.write(read_me, "READ ME FIRST.txt")
    done.write(os.path.join(folder, "LICENCES.txt"), "LICENCES.txt")
app.close()
os.remove(os.path.join(folder, "app.zip"))
print(f"ok: both kinds of Mac, signed the free way, version {version}: {target}, {os.path.getsize(target) // 1048576} MB")
