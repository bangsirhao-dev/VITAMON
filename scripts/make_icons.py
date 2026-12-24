"""Create native iPhone/Watch asset slots from the approved opaque VITAMON master."""
import json
import pathlib
import subprocess

root = pathlib.Path(__file__).resolve().parent.parent
source = root / "Shared/Resources/Brand/vitamon-icon-master.png"
assert source.exists(), "VITAMON icon master is missing"

def catalog(platform, entries):
    assets = root / platform / "Assets.xcassets"
    directory = assets / "AppIcon.appiconset"
    directory.mkdir(parents=True, exist_ok=True)
    (assets / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}))
    images = []
    for index, (points, scale, idiom, extra) in enumerate(entries):
        pixels = round(points * scale)
        name = f"icon-{pixels}-{index}.png"
        subprocess.run(["sips", "-z", str(pixels), str(pixels), str(source), "--out", str(directory / name)], check=True, stdout=subprocess.DEVNULL)
        images.append({"filename": name, "idiom": idiom, "scale": f"{scale}x", "size": f"{points:g}x{points:g}", **extra})
    (directory / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2))

phone = [(size, scale, "iphone", {}) for size in (20, 29, 40, 60) for scale in (2, 3)]
phone.append((1024, 1, "ios-marketing", {}))
watch = [(24, 2, "watch", {"role": "notificationCenter", "subtype": "38mm"}),
         (27.5, 2, "watch", {"role": "notificationCenter", "subtype": "42mm"}),
         (29, 2, "watch", {"role": "companionSettings"}),
         (29, 3, "watch", {"role": "companionSettings"})]
watch += [(size, 2, "watch", {"role": "appLauncher", "subtype": subtype})
          for size, subtype in ((40, "38mm"), (44, "40mm"), (46, "41mm"), (50, "44mm"), (51, "45mm"), (54, "49mm"))]
watch += [(size, 2, "watch", {"role": "quickLook", "subtype": subtype})
          for size, subtype in ((86, "38mm"), (98, "42mm"), (108, "44mm"), (117, "45mm"), (129, "49mm"))]
watch.append((1024, 1, "watch-marketing", {}))
catalog("iPhone", phone)
catalog("Watch", watch)
print("Generated iPhone and Apple Watch app icons")
