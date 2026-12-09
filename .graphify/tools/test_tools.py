"""Offline tests for local Graphify tooling, not Roblox gameplay tests."""
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import adapt_skill
import local_cache
import migrate
import prepare_corpus


class ToolsTests(unittest.TestCase):
    def test_migration_preserves_content_and_is_repeatable(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "graphify-out" / "memory").mkdir(parents=True)
            (root / "graphify-out" / "memory" / "answer.md").write_bytes(b"historical")
            (root / "graphify-out/manifest.json").write_text(
                json.dumps({".graphify-corpus\\a.md": 123}), encoding="utf-8"
            )
            (root / ".graphify-corpus").mkdir()
            (root / ".graphify-corpus" / "a.md").write_bytes(b"document")
            (root / ".graphify_ast.json").write_bytes(b"{}")
            migrate.migrate(root)
            self.assertEqual((root / ".graphify/output/memory/answer.md").read_bytes(), b"historical")
            self.assertEqual((root / ".graphify/corpus/a.md").read_bytes(), b"document")
            self.assertEqual((root / ".graphify/output/work/.graphify_ast.json").read_bytes(), b"{}")
            manifest = json.loads((root / ".graphify/output/manifest.json").read_text())
            self.assertEqual(manifest, {".graphify/corpus/a.md": 123})
            self.assertEqual(migrate.migrate(root), [])

    def test_collision_aborts_before_moving(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("graphify-out", ".graphify-corpus", ".graphify/output"):
                (root / name).mkdir(parents=True)
            with self.assertRaises(FileExistsError):
                migrate.migrate(root)
            self.assertTrue((root / ".graphify-corpus").is_dir())

    def test_cache_maps_original_source_to_document(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            document = root / ".graphify/corpus/src__server__Race.luau.md"
            document.parent.mkdir(parents=True)
            document.write_text("document", encoding="utf-8")
            node = {"id": "race", "source_file": "src/server/Race.luau"}
            self.assertEqual(local_cache.save_semantic_cache([node], [], root), 1)
            self.assertEqual(local_cache.check_semantic_cache([document], root), ([node], [], []))
            document.write_text("changed", encoding="utf-8")
            self.assertIsNone(local_cache.load_cached(document, root))
            self.assertFalse((root / "graphify-out").exists())

    def test_corpus_accepts_legacy_marker_but_protects_foreign_file(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "src").mkdir()
            (root / "README.md").write_text("readme", encoding="utf-8")
            (root / "default.project.json").write_text("{}", encoding="utf-8")
            output = root / ".graphify/corpus"
            output.mkdir(parents=True)
            target = output / "README.md.md"
            target.write_text(prepare_corpus.LEGACY_MARKER, encoding="utf-8")
            with patch.object(prepare_corpus, "ROOT", root), patch.object(prepare_corpus, "OUTPUT", output):
                prepare_corpus.main()
                self.assertIn(prepare_corpus.MARKER, target.read_text(encoding="utf-8"))
                target.write_text("user document", encoding="utf-8")
                with self.assertRaises(RuntimeError):
                    prepare_corpus.main()

    def test_upstream_adaptation(self):
        text = (
            "---\nname: graphify\n---\n"
            "from graphify.cache import check_semantic_cache\n"
            "save_manifest(detect['files'])\n"
            "detect_incremental(Path('INPUT_PATH'))\n"
            "Path('.graphify_ast.json')\n"
            "graphify-out/graph.json\n"
        )
        adapted = adapt_skill.adapt(text)
        self.assertTrue(adapted.startswith("---\n"))
        self.assertIn("from local_cache import", adapted)
        self.assertIn(".graphify/output/work/.graphify_ast.json", adapted)
        self.assertIn("manifest_path='.graphify/output/manifest.json'", adapted)
        self.assertNotIn("graphify-out", adapted)


if __name__ == "__main__":
    unittest.main()
