import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("itch_deploy", Path(__file__).resolve().parents[1] / "tools/itch_deploy.py")
deploy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(deploy)


class DeploymentTests(unittest.TestCase):
    def test_exact_project(self):
        games = [{"id": 5, "url": "https://owner.itch.io/another-game"}, {"id": 7, "url": "https://owner.itch.io/idle-weekend-farm"}]
        self.assertEqual(deploy.select_project(games)["target"], "owner/idle-weekend-farm")

    def test_rejects_ambiguous_authorization(self):
        games = [{"id": 1, "url": "https://first.itch.io/idle-weekend-farm"}, {"id": 2, "url": "https://second.itch.io/idle-weekend-farm"}]
        with self.assertRaises(ValueError):
            deploy.select_project(games)
        self.assertEqual(deploy.select_project(games, "second/idle-weekend-farm")["game_id"], 2)

    def test_rejects_wrong_hosts_and_paths(self):
        for url in ["https://owner.itch.io.evil.test/idle-weekend-farm", "https://evil.test/idle-weekend-farm", "file:///idle-weekend-farm", "https://owner.itch.io/idle-weekend-farm-copy"]:
            with self.subTest(url=url), self.assertRaises(ValueError):
                deploy.select_project([{"id": 3, "url": url}])

    def test_rejects_wrong_configured_target(self):
        with self.assertRaises(ValueError):
            deploy.select_project([{"id": 3, "url": "https://owner.itch.io/idle-weekend-farm"}], "other/idle-weekend-farm")

    def test_secret_required_without_logging_value(self):
        with patch.dict(deploy.os.environ, {"BUTLER_API_KEY": ""}), self.assertRaisesRegex(RuntimeError, "missing or empty"):
            deploy.resolve(Path("unused"))

    def test_http_error_is_sanitized(self):
        error = deploy.HTTPError("https://api.itch.io/profile/games", 401, "private-body", {}, None)
        with patch.object(deploy, "urlopen", side_effect=error), self.assertRaisesRegex(RuntimeError, "HTTP 401") as caught:
            deploy.request_json("https://api.itch.io/profile/games", "test-only-secret")
        self.assertNotIn("test-only-secret", str(caught.exception))
        self.assertNotIn("private-body", str(caught.exception))

    def test_verification_waits_for_exact_version(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / "report.json"
            report.write_text('{"target":"owner/idle-weekend-farm","channel":"html5","version":"0.40-abc1234","url":"https://owner.itch.io/idle-weekend-farm"}')
            with patch.object(deploy, "request_json", side_effect=[{"latest": "0.39-old"}, {"latest": "0.40-abc1234"}]) as request, patch.object(deploy.time, "sleep"):
                deploy.verify(report)
                self.assertEqual(request.call_count, 2)


if __name__ == "__main__":
    unittest.main()
