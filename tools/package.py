from pathlib import Path
import json, sys, zipfile

root = Path(__file__).resolve().parents[1]
qml = root / "qml"
binary = Path(sys.argv[1])
header = binary.read_bytes()[:20]
assert header[:6] == b"\x7fELF\x01\x01" and header[18:] == b"\x28\x00", "Expected a 32-bit ARM ELF"
with zipfile.ZipFile(binary.parent / "InkPadTimes.zip", "w", zipfile.ZIP_DEFLATED) as z:
    z.write(binary, "applications/InkPadTimes.app")
    z.write(root / "LICENSE", "system/inkpad-nytimes/LICENSE")
    for icon in sorted((root / "icons").glob("InkPadTimes*.bmp")):
        z.write(icon, "applications/icons/" + icon.name)
    for f in sorted(qml.glob("*")):
        if f.suffix not in (".qml", ".js") or f.name == "Device.js":
            continue
        if f.name == "Extract.js":
            source = "(function(url,ticket){\n" + f.read_text() + "\nreturn requestArticle(url,ticket);})"
            z.writestr("system/inkpad-nytimes/Script.js", "var extract=" + json.dumps(source))
        else:
            z.write(f, "system/inkpad-nytimes/" + f.name)
