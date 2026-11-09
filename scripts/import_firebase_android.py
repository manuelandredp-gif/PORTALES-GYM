"""Import Android Firebase client options into an ignored dart-define file.

Does not install dependencies, enable automatic collection, or configure FCM
server credentials. Values are never printed to the terminal.
"""
import argparse
import json
from pathlib import Path
import tempfile

PACKAGE = "pe.portalesgym.portales_gym"


def client_options(document):
    info = document.get("project_info", {})
    clients = [c for c in document.get("client", [])
               if c.get("client_info", {}).get("android_client_info", {})
               .get("package_name") == PACKAGE]
    if len(clients) != 1:
        raise ValueError("Expected exactly one matching Portales Android client")
    client = clients[0]
    keys = client.get("api_key", [])
    values = {
        "FIREBASE_PROJECT_ID": info.get("project_id"),
        "FIREBASE_SENDER_ID": info.get("project_number"),
        "FIREBASE_API_KEY": keys[0].get("current_key") if keys else None,
        "FIREBASE_ANDROID_APP_ID": client.get("client_info", {}).get("mobilesdk_app_id"),
    }
    if not all(isinstance(v, str) and v.strip() for v in values.values()):
        raise ValueError("Incomplete Firebase Android client configuration")
    sender = values["FIREBASE_SENDER_ID"]
    if not sender.isdecimal() or not values["FIREBASE_ANDROID_APP_ID"].startswith(f"1:{sender}:android:"):
        raise ValueError("Firebase app ID and project number do not match")
    return values


def import_config(source: Path, destination: Path):
    # Only an existing private JSON build configuration can be updated.
    if destination.name in {"example.json", "pubspec.yaml"} or destination.parent.name != "config":
        raise ValueError("Destination must be a private config/*.json file")
    if destination.suffix != ".json":
        raise ValueError("Destination must be JSON")
    current = json.loads(destination.read_text(encoding="utf-8-sig"))
    if current.get("ENTORNO") != "dev":
        raise ValueError("Only development configuration can be imported")
    current.update(client_options(json.loads(source.read_text(encoding="utf-8-sig"))))
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=destination.parent,
                                     delete=False, suffix=".tmp") as file:
        temporary = Path(file.name)
        json.dump(current, file, ensure_ascii=False, indent=2)
        file.write("\n")
    try:
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    try:
        import_config(args.source, args.destination)
    except (ValueError, OSError, TypeError, AttributeError, KeyError):
        parser.exit(1, "Firebase configuration rejected; no values were logged.\n")
    print("Android Firebase client imported into development configuration.")
