"""스캐너 자체 검증 — 임시 저장소에 위반을 주입해 실제로 잡히는지 확인한다."""

import tempfile
import unittest
from pathlib import Path

from scripts.arch import luau_imports as arch

RS = 'local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'
SSS = 'local ServerScriptService = game:GetService("ServerScriptService")\n'


class ScannerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.config = arch.load_config()
        self.config["dynamic_require_allowlist"] = ["src/shared/Util/Loader.luau"]

    def tearDown(self):
        self.tmp.cleanup()

    def scan(self, rel: str, source: str):
        file = self.root / "src" / rel
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(source, encoding="utf-8")
        return arch.scan_file(file, self.root, self.config)

    def kinds(self, rel: str, source: str):
        return [v.kind for v in self.scan(rel, source)]

    # --- 위반이 잡혀야 하는 경우 ---

    def test_client_cannot_require_server(self):
        found = self.scan(
            "client/Controllers/A.luau",
            SSS + "local X = require(ServerScriptService.Server.Services.X)\n",
        )
        self.assertEqual([v.kind for v in found], ["layer"])
        self.assertEqual((found[0].from_layer, found[0].to_layer), ("client/Controllers", "server/Services"))
        self.assertEqual(found[0].line, 2)
        text = found[0].format()
        self.assertTrue(text.startswith("VIOLATION: src/client/Controllers/A.luau:2 imports "))
        self.assertIn("See docs/architecture/LAYERS.md", text)
        self.assertIn("FIX:", text)

    def test_server_cannot_require_client(self):
        source = 'local X = require(game.StarterPlayer.StarterPlayerScripts.Client.UI.X)\n'
        self.assertEqual(self.kinds("server/Services/A.luau", source), ["layer"])

    def test_shared_cannot_require_server(self):
        source = SSS + "local X = require(ServerScriptService.Server.Data.X)\n"
        self.assertEqual(self.kinds("shared/Util/A.luau", source), ["layer"])

    def test_relative_upward_import(self):
        source = "local X = require(script.Parent.Parent.Net.X)\n"
        self.assertEqual(self.kinds("shared/Util/A.luau", source), ["layer"])

    def test_runtime_cannot_skip_to_data(self):
        source = "local X = require(script.Parent.Parent.Data.X)\n"
        self.assertEqual(self.kinds("server/Runtime/Main.server.luau", source), ["layer"])

    def test_ui_cannot_require_controllers(self):
        source = "local X = require(script.Parent.Parent.Controllers.X)\n"
        self.assertEqual(self.kinds("client/UI/A.luau", source), ["layer"])

    def test_alias_and_waitforchild_are_resolved(self):
        source = (
            RS
            + 'local Shared = ReplicatedStorage:WaitForChild("Shared")\n'
            + 'local Net = Shared:WaitForChild("Net")\n'
            + 'local X = require(Net:WaitForChild("X", 5))\n'
        )
        found = self.scan("client/UI/A.luau", source)
        self.assertEqual([(v.kind, v.to_layer) for v in found], [("layer", "shared/Net")])

    def test_string_require(self):
        self.assertEqual(self.kinds("shared/Util/A.luau", 'local X = require("../Net/X")\n'), ["layer"])
        self.assertEqual(self.kinds("shared/Util/B.luau", 'local X = require("./Sibling")\n'), [])

    def test_init_module_resolves_from_its_folder(self):
        source = "local X = require(script.Parent.Parent.Services.X)\n"
        self.assertEqual(self.kinds("server/Data/Store/init.luau", source), ["layer"])

    def test_dynamic_require_is_rejected(self):
        self.assertEqual(self.kinds("server/Services/A.luau", "local m = require(child)\n"), ["unresolved"])
        self.assertEqual(
            self.kinds("server/Services/B.luau", "local m = (require :: any)(child)\n"), ["unresolved"]
        )

    def test_require_alias_is_rejected(self):
        self.assertEqual(self.kinds("server/Services/A.luau", "local r = require\n"), ["unresolved"])

    def test_unlayered_file_and_target(self):
        self.assertEqual(self.kinds("shared/Loose.luau", "return {}\n"), ["unlayered-file"])
        source = RS + "local X = require(ReplicatedStorage.Shared.Loose)\n"
        self.assertEqual(self.kinds("server/Services/A.luau", source), ["unlayered-target"])

    def test_datastore_only_in_data_layer(self):
        source = 'local DSS = game:GetService("DataStoreService")\n'
        self.assertEqual(self.kinds("server/Services/A.luau", source), ["api"])
        self.assertEqual(self.kinds("server/Data/A.luau", source), [])

    # --- 위반이 아니어야 하는 경우 ---

    def test_allowed_imports(self):
        source = (
            RS
            + "local Config = require(ReplicatedStorage.Shared.Config.GameConfig)\n"
            + "local Store = require(script.Parent.Parent.Data.Store)\n"
            + "local Sibling = require(script.Parent.Sibling)\n"
            + "local Promise = require(ReplicatedStorage.Packages.Promise)\n"
        )
        self.assertEqual(self.kinds("server/Services/A.luau", source), [])

    def test_comments_and_strings_are_ignored(self):
        source = (
            SSS
            + "-- require(ServerScriptService.Server.Services.X)\n"
            + "--[[ require(ServerScriptService.Server.Services.X) ]]\n"
            + 'local s = "require(ServerScriptService.Server.Services.X)"\n'
            + "local t = [[ require(child) ]]\n"
        )
        self.assertEqual(self.kinds("client/UI/A.luau", source), [])

    def test_dynamic_require_allowlist(self):
        self.assertEqual(self.kinds("shared/Util/Loader.luau", "local m = (require :: any)(child)\n"), [])

    # --- 래칫 ---

    def test_baseline_diff(self):
        found = self.scan("shared/Util/A.luau", "local X = require(script.Parent.Parent.Net.X)\n")
        baseline = [found[0].to_baseline(), {"file": "src/gone.luau", "imports": "x"}]
        new, stale = arch.diff_baseline(found, baseline)
        self.assertEqual(new, [])
        self.assertEqual([e["file"] for e in stale], ["src/gone.luau"])
        new, stale = arch.diff_baseline(found, [])
        self.assertEqual(len(new), 1)


if __name__ == "__main__":
    unittest.main()
