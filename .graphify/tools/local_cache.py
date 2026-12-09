"""Content-addressed Graphify cache with a project-local output directory.

Same fragment format as graphify.cache; source_file remains the original source.
Cache entries are keyed by the exported document's contents, not its path.
"""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def cache_dir(root=ROOT):
    directory = Path(root) / ".graphify" / "output" / "cache"
    directory.mkdir(parents=True, exist_ok=True)
    return directory


def file_hash(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def load_cached(path, root=ROOT):
    try:
        entry = cache_dir(root) / f"{file_hash(path)}.json"
        return json.loads(entry.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def save_cached(path, result, root=ROOT):
    entry = cache_dir(root) / f"{file_hash(path)}.json"
    entry.write_text(json.dumps(result, indent=2), encoding="utf-8")


def check_semantic_cache(files, root=ROOT):
    nodes, edges, uncached = [], [], []
    for path in files:
        result = load_cached(path, root)
        if result is None:
            uncached.append(path)
        else:
            nodes.extend(result.get("nodes", []))
            edges.extend(result.get("edges", []))
    return nodes, edges, uncached


def save_semantic_cache(nodes, edges, root=ROOT):
    # source_file is an original path; map it back to its exported document.
    fragments = {}
    for kind, items in (("nodes", nodes), ("edges", edges)):
        for item in items:
            source = item.get("source_file")
            if source:
                fragments.setdefault(source, {"nodes": [], "edges": []})[kind].append(item)
    saved = 0
    for source, fragment in fragments.items():
        document = Path(root) / ".graphify" / "corpus" / (source.replace("\\", "/").replace("/", "__") + ".md")
        if document.is_file():
            save_cached(document, fragment, root)
            saved += 1
    return saved
