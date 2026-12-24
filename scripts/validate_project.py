"""Check generated target wiring without requiring Xcode or Apple platform SDKs."""
import json
import pathlib
import plistlib
import subprocess

root = pathlib.Path(__file__).resolve().parent.parent
project = root / "OffDuty.xcodeproj/project.pbxproj"
data = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(project)]))
objects = data["objects"]
targets = {obj["name"]: obj for obj in objects.values() if obj.get("isa") == "PBXNativeTarget"}
assert set(targets) == {"OffDuty", "OffDutyWatch", "OffDutyWatchWidgets"}
for name, target in targets.items():
    phases = [objects[key] for key in target["buildPhases"]]
    source_phases = [phase for phase in phases if phase["isa"] == "PBXSourcesBuildPhase"]
    source_paths = [objects[objects[file_id]["fileRef"]]["path"] for phase in source_phases for file_id in phase["files"]]
    entry = {"OffDuty": "OffDutyApp.swift", "OffDutyWatch": "OffDutyWatchApp.swift", "OffDutyWatchWidgets": "OffDutyPetWidget.swift"}[name]
    assert source_paths.count(entry) == 1
    assert {"Models.swift", "V1Models.swift", "PetMood.swift", "PhoneHealthSummary.swift", "MoodArtwork.swift", "PetComplicationStore.swift"}.issubset(source_paths)
    assert ("CompanionStore.swift" in source_paths) == (name != "OffDutyWatchWidgets")
    assert ("WorkoutManager.swift" in source_paths) == (name == "OffDutyWatch")
    resources = [objects[objects[file_id]["fileRef"]]["path"] for phase in phases if phase["isa"] == "PBXResourcesBuildPhase" for file_id in phase["files"]]
    assert "PrivacyInfo.xcprivacy" in resources
    if name != "OffDutyWatchWidgets": assert "Assets.xcassets" in resources
    for character in ("lunara", "nocti", "florin", "nimbus"):
        assert f"pet-{character}.png" in resources, "Every character must ship with both native targets"
    for species in ["thunder", "blaze", "ori", "sprout", "aqua"]:
        assert f"vitamon-{species}-atlas.png" in resources
    if name != "OffDutyWatchWidgets": assert "vitamon-icon-master.png" in resources
    assert "incubation-chamber.png" in resources
    assert {"mood-happy-atlas.png", "mood-sleepy-atlas.png"}.issubset(resources)

phone_phases = [objects[key] for key in targets["OffDuty"]["buildPhases"]]
assert any(phase["isa"] == "PBXCopyFilesBuildPhase" and phase.get("dstPath") == "$(CONTENTS_FOLDER_PATH)/Watch" for phase in phone_phases), "Watch app must be embedded in the phone app"
for filename in ("iPhone-Info.plist", "Watch-Info.plist", "OffDuty.entitlements", "OffDutyWatch.entitlements"):
    with (root / "Configuration" / filename).open("rb") as file:
        plistlib.load(file)
with (root / "Configuration/Watch-Info.plist").open("rb") as file:
    watch_info = plistlib.load(file)
assert watch_info["WKCompanionAppBundleIdentifier"] == "com.offduty.companion"
assert "workout-processing" in watch_info["WKBackgroundModes"]
watch_phases = [objects[key] for key in targets["OffDutyWatch"]["buildPhases"]]
widget_product = targets["OffDutyWatchWidgets"]["productReference"]
assert any(widget_product in [objects[f]["fileRef"] for f in phase.get("files", [])] for phase in watch_phases if phase["isa"] == "PBXCopyFilesBuildPhase")
for filename in ["OffDutyWatch.entitlements", "OffDutyWatchWidgets.entitlements"]:
    with (root / "Configuration" / filename).open("rb") as f: entitlement = plistlib.load(f)
    assert entitlement["com.apple.security.application-groups"] == ["group.com.offduty.companion.watch"]
with (root / "Configuration/WatchWidgets-Info.plist").open("rb") as f: info = plistlib.load(f)
assert info["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension"
print("PASS  Xcode targets, embedded watch app, entitlements, privacy and resources")

for filename in ["iPhone-Info.plist", "Watch-Info.plist"]:
    with (root / "Configuration" / filename).open("rb") as f: info = plistlib.load(f)
    assert info["CFBundleDisplayName"] == "VITAMON"
for platform in ["iPhone", "Watch"]:
    folder = root / platform / "Assets.xcassets/AppIcon.appiconset"
    slots = json.loads((folder / "Contents.json").read_text())["images"]
    assert all((folder / slot["filename"]).exists() for slot in slots)
print("PASS  VITAMON display names, five species atlases and native icon slots")
