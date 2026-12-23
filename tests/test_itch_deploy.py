import contextlib
import io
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

    def test_verification_requires_completed_head(self):
        pending = '{"type":"result","value":{"channels":[{"name":"html5","pending":{"state":"completed","userVersion":"0.40-abc"}}]}}'
        self.assertIsNone(deploy.completed_channel(pending, "0.40-abc"))
        head = '{"type":"result","value":{"channels":[{"name":"html5","uploadId":77,"head":{"state":"completed","userVersion":"0.40-abc"}}]}}'
        self.assertEqual(deploy.completed_channel(head, "0.40-abc")["uploadId"], 77)
        self.assertIsNone(deploy.completed_channel(head, "0.39-abc"))
        self.assertIsNone(deploy.completed_channel(head.replace('completed', 'processing'), "0.40-abc"))

    def test_private_project_verification_uses_authenticated_status(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / "report.json"
            report.write_text('{"target":"owner/idle-weekend-farm","channel":"html5","version":"0.40-abc","url":"https://owner.itch.io/idle-weekend-farm","game_id":7,"published":false}')
            output = '{"type":"result","value":{"channels":[{"name":"html5","uploadId":77,"head":{"state":"completed","userVersion":"0.40-abc"}}]}}'
            result = deploy.subprocess.CompletedProcess([], 0, stdout=output, stderr="")
            with patch.dict(deploy.os.environ, {"BUTLER_API_KEY": "test-only-secret"}), patch.object(deploy.subprocess, "run", return_value=result), patch.object(deploy, "request_json", side_effect=AssertionError("public API must not be used")):
                with contextlib.redirect_stdout(io.StringIO()):
                    deploy.verify(report)
            self.assertTrue(deploy.json.loads(report.read_text())["verified"])


if __name__ == "__main__":
    unittest.main()
