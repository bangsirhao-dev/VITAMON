#!/usr/bin/env python3
"""Read-only release checks. A passing local check never submits an app to Apple."""
import argparse
import datetime
import ipaddress
import json
import pathlib
import re
import subprocess
import sys
from urllib.parse import urlsplit

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG = ROOT / "appstore/release-config.local.json"
EXAMPLE = ROOT / "appstore/release-config.example.json"
METADATA_LIMITS = {"name": 30, "subtitle": 30, "keywords": 100,
                   "promotional_text": 170, "description": 4000, "release_notes": 4000}


def command(args):
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=30)
        return result.returncode, (result.stdout + result.stderr).strip()
    except (OSError, subprocess.TimeoutExpired):
        return 1, "unavailable"


def public_https(value):
    if not isinstance(value, str) or not value or any(token in value for token in ("{{", "$(", "<", ">")):
        return False
    try:
        url = urlsplit(value)
        host = url.hostname or ""
        if url.scheme != "https" or not host or url.username or url.password:
            return False
        if host in {"localhost", "example.com", "www.example.com", "example.org", "example.net"}:
            return False
        if host.endswith((".invalid", ".example", ".test", ".localhost", ".local")):
            return False
        try:
            return ipaddress.ip_address(host).is_global
        except ValueError:
            return "." in host
    except ValueError:
        return False


def check_metadata():
    errors = []
    for name, limit in METADATA_LIMITS.items():
        path = ROOT / "appstore/metadata/en-US" / f"{name}.txt"
        content = path.read_text().strip() if path.is_file() else ""
        length = len(content.encode("utf-8")) if name == "keywords" else len(content)
        if not content or length > limit or "{{" in content:
            errors.append(f"{name}: missing, placeholder, or exceeds {limit} characters")
    return errors


def check(config, phase="submission"):
    results = []

    def add(key, passed, detail, severity="blocker"):
        results.append({"key": key, "passed": bool(passed), "severity": severity, "detail": detail})

    add("developer_membership", config.get("apple_developer_membership_active") is True,
        "Requires an active Apple Developer Program membership; currently reported inactive by the user.")
    add("developer_team", bool(re.fullmatch(r"[A-Z0-9]{10}", config.get("team_id") or "")),
        "A real 10-character Apple Developer Team ID is required.")
    code, version = command(["xcodebuild", "-version"])
    match = re.search(r"Xcode (\d+)", version)
    full_xcode = code == 0 and match is not None
    add("xcode_26_or_later", full_xcode and int(match[1]) >= 26,
        "App Store uploads require Xcode 26+ and the iOS/watchOS 26+ SDKs as of 2026-04-28.")
    for sdk in ("iphoneos", "watchos"):
        code, sdk_version = command(["xcrun", "--sdk", sdk, "--show-sdk-version"]) if full_xcode else (1, "")
        sdk_match = re.match(r"(\d+)", sdk_version)
        add(f"{sdk}_sdk_26_or_later", code == 0 and sdk_match is not None and int(sdk_match[1]) >= 26,
            f"A release {sdk} SDK version 26 or later must be installed.")
    code, identities = command(["security", "find-identity", "-v", "-p", "codesigning"])
    match = re.search(r"(\d+) valid identities found", identities)
    add("signing_identity", code == 0 and match is not None and int(match[1]) > 0,
        "No valid signing identity was found on this machine." if not match or int(match[1]) == 0 else "At least one signing identity exists; profile suitability still needs Xcode validation.")
    for key in ("privacy_policy_url", "support_url"):
        add(key, public_https(config.get(key)), "A real public HTTPS URL is required. Placeholder and local URLs are rejected.")
    metadata_errors = check_metadata()
    add("en_us_metadata_lengths", not metadata_errors, "; ".join(metadata_errors) or "Store text is present and within field limits; name availability is not verified.")
    add("us_territory_plan", config.get("territories") == ["USA"], "The local release plan targets the United States only; no remote availability has been changed.")
    code, _ = command([sys.executable, str(ROOT / "scripts/validate_project.py")])
    add("native_project_resources", code == 0, "Native targets, companion embedding, entitlements, privacy manifest and bundled art are checked.")
    if phase == "submission":
        for key in ("app_store_connect_access_verified", "bundle_ids_registered", "on_device_validation_completed",
                    "content_rights_confirmed_by_publisher", "privacy_answers_confirmed_by_publisher",
                    "age_rating_questionnaire_completed", "screenshots_from_native_ios_and_watchos"):
            add(key, config.get(key) is True, f"Publisher/account/device prerequisite still needs verification: {key}.")
        for key in ("publisher_legal_name", "support_email", "review_contact_name", "review_contact_email", "review_contact_phone"):
            value = config.get(key)
            add(key, isinstance(value, str) and bool(value.strip()) and "{{" not in value,
                "Required publisher or review-contact detail is missing. Values are not written to this report.")
        screenshot_dir = ROOT / "appstore/screenshots"
        screenshots = list(screenshot_dir.glob("*.png")) if screenshot_dir.is_dir() else []
        add("native_store_screenshots", bool(screenshots) and config.get("screenshots_from_native_ios_and_watchos") is True,
            "Mac-rendered previews in docs/previews are not marked as native App Store screenshots.")
        add("processed_app_store_build", config.get("app_store_build_processed") is True,
            "No signed build has been uploaded to and processed by App Store Connect.")
    blocked = [item for item in results if not item["passed"] and item["severity"] == "blocker"]
    return {
        "checked_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "status": "blocked" if blocked else "local_checks_passed_external_review_still_required",
        "phase": phase, "submitted": False, "published": False,
        "target_territories": config.get("territories"),
        "blocking_count": len(blocked), "checks": results,
        "prepared_materials": ["en-US store-copy draft", "App Review notes draft", "privacy answers draft", "public-page templates", "archive/export script"],
        "official_references": ["https://developer.apple.com/news/upcoming-requirements/?id=04282026a",
                                "https://developer.apple.com/cn/programs/enroll/",
                                "https://developer.apple.com/app-store/app-privacy-details/",
                                "https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store/"]
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=pathlib.Path, default=CONFIG if CONFIG.exists() else EXAMPLE)
    parser.add_argument("--phase", choices=("archive", "submission"), default="submission")
    parser.add_argument("--report", type=pathlib.Path, default=ROOT / "appstore/readiness.json")
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    report = check(config, args.phase)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    for item in report["checks"]:
        print(f"{'PASS' if item['passed'] else 'NEEDED'}  {item['key']}: {item['detail']}")
    print(f"Not submitted or published. {report['blocking_count']} blocking prerequisite(s). Report: {args.report}")
    return 1 if report["blocking_count"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
