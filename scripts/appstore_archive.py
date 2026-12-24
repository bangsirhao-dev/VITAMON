#!/usr/bin/env python3
"""Create and export a signed native IPA after prerequisites pass. Does not upload or submit."""
import argparse
import json
import pathlib
import plistlib
import re
import subprocess
import sys
from appstore_preflight import ROOT, CONFIG, EXAMPLE, check


def run(args):
    subprocess.run(args, cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=pathlib.Path, default=CONFIG if CONFIG.exists() else EXAMPLE)
    parser.add_argument("--output", type=pathlib.Path, default=ROOT / "appstore/build")
    parser.add_argument("--allow-provisioning", action="store_true", help="Let authenticated Xcode create/update signing profiles.")
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    report = check(config, phase="archive")
    if report["blocking_count"]:
        print("Archive not started. Complete these prerequisites first:")
        for item in report["checks"]:
            if not item["passed"]:
                print(f"- {item['key']}: {item['detail']}")
        return 1
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    archive = output / "OffDuty.xcarchive"
    command = ["xcodebuild", "-project", "OffDuty.xcodeproj", "-scheme", "OffDuty", "-configuration", "Release",
               "-destination", "generic/platform=iOS", "-archivePath", str(archive),
               f"DEVELOPMENT_TEAM={config['team_id']}",
               f"OFFDUTY_PRIVACY_POLICY_URL={config['privacy_policy_url']}",
               f"OFFDUTY_SUPPORT_URL={config['support_url']}", "archive"]
    if args.allow_provisioning:
        command.append("-allowProvisioningUpdates")
    run(command)
    phone = archive / "Products/Applications/OffDuty.app"
    phone_info = plistlib.loads((phone / "Info.plist").read_bytes())
    watch_apps = list((phone / "Watch").glob("*.app"))
    if len(watch_apps) != 1:
        raise RuntimeError("Expected exactly one embedded watchOS app")
    for app in (phone, watch_apps[0]):
        info = plistlib.loads((app / "Info.plist").read_bytes())
        sdk = re.search(r"(\d+)", info.get("DTSDKName", ""))
        if sdk is None or int(sdk[1]) < 26:
            raise RuntimeError("Archive was not built with the required SDK 26 or later")
        for key in ("CFBundleShortVersionString", "CFBundleVersion"):
            if info[key] != phone_info[key]:
                raise RuntimeError("Phone and watch versions must match")
    if phone_info["CFBundleIdentifier"] != config["bundle_id"]:
        raise RuntimeError("Archive Bundle ID differs from the planned App Store app record")
    options = output / "ExportOptions.plist"
    options.write_bytes(plistlib.dumps({
        "method": "app-store-connect", "teamID": config["team_id"], "signingStyle": "automatic",
        "destination": "export", "uploadSymbols": True, "stripSwiftSymbols": True,
        "manageAppVersionAndBuildNumber": False
    }))
    export = output / "export"
    command = ["xcodebuild", "-exportArchive", "-archivePath", str(archive), "-exportPath", str(export),
               "-exportOptionsPlist", str(options)]
    if args.allow_provisioning:
        command.append("-allowProvisioningUpdates")
    run(command)
    ipas = list(export.glob("*.ipa"))
    if len(ipas) != 1:
        raise RuntimeError("Expected one exported IPA; inspect the Xcode export log")
    print(f"Signed IPA exported: {ipas[0]}")
    print("No upload, review submission, or public release was performed. Validate on devices before submission.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
