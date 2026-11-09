import json
from pathlib import Path
import tempfile
import unittest

from import_firebase_android import PACKAGE, client_options, import_config


def fixture(package=PACKAGE):
    return {"project_info": {"project_id": "test-only", "project_number": "123"},
            "client": [{"client_info": {"android_client_info": {"package_name": package},
                                        "mobilesdk_app_id": "1:123:android:test"},
                        "api_key": [{"current_key": "test-key"}]}]}


class FirebaseImportTest(unittest.TestCase):
    def test_wrong_package_and_duplicate_rejected(self):
        for document in [fixture("other.app"), {**fixture(), "client": fixture()["client"] * 2}]:
            with self.assertRaises(ValueError):
                client_options(document)

    def test_missing_and_inconsistent_options_rejected(self):
        for field in ["project_id", "project_number"]:
            document = fixture()
            del document["project_info"][field]
            with self.assertRaises(ValueError):
                client_options(document)
        document = fixture()
        document["project_info"]["project_number"] = "456"
        with self.assertRaises(ValueError):
            client_options(document)

    def test_preserves_supabase_and_ios_and_rejects_production(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source = root / "google-services.json"
            source.write_text(json.dumps(fixture()), encoding="utf-8")
            (root / "config").mkdir()
            destination = root / "config/dev.json"
            before = {"ENTORNO": "dev", "SUPABASE_URL": "test-only", "FIREBASE_IOS_APP_ID": "ios-test"}
            destination.write_text(json.dumps(before), encoding="utf-8")
            import_config(source, destination)
            after = json.loads(destination.read_text(encoding="utf-8"))
            self.assertEqual(after["SUPABASE_URL"], before["SUPABASE_URL"])
            self.assertEqual(after["FIREBASE_IOS_APP_ID"], before["FIREBASE_IOS_APP_ID"])
            self.assertEqual(after["FIREBASE_ANDROID_APP_ID"], "1:123:android:test")
            after["ENTORNO"] = "prod"
            destination.write_text(json.dumps(after), encoding="utf-8")
            unchanged = destination.read_bytes()
            with self.assertRaises(ValueError):
                import_config(source, destination)
            self.assertEqual(destination.read_bytes(), unchanged)


if __name__ == "__main__":
    unittest.main()
