"""Generate a local upstream skill with centralized paths; never edit packages."""
import importlib.resources
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / ".graphify" / "output"


def adapt(text):
    text = text.replace("graphify-out", ".graphify/output")
    # All scratch files used in the pinned upstream skill.
    import re
    text = re.sub(r"(?<![/\w])\.graphify_[\w.]+", r".graphify/output/work/\g<0>", text)
    text = text.replace(
        "from graphify.cache import",
        "import sys; sys.path.insert(0, '.graphify/tools')\nfrom local_cache import",
    )
    text = text.replace(
        "save_manifest(detect['files'])",
        "save_manifest(detect['files'], manifest_path='.graphify/output/manifest.json')",
    )
    text = text.replace(
        "detect_incremental(Path('INPUT_PATH'))",
        "detect_incremental(Path('INPUT_PATH'), manifest_path='.graphify/output/manifest.json')",
    )
    text = text.replace("python3", "python")
    text = text.replace(
        "If no path was given, use `.` (current directory).",
        "If no path was given, prepare the corpus and use `.graphify/corpus`.",
    )
    preamble = (
        "<!-- Generated locally; do not edit. -->\n"
        "Paths are relative to the repository root. Default input: `.graphify/corpus`.\n"
        "Use `.graphify/.venv/Scripts/python.exe` for all Python commands.\n"
        "Do not install hooks or enable --watch; upstream hardcodes their paths.\n\n"
    )
    if text.startswith("---\n"):
        end = text.index("\n---", 4) + len("\n---")
        return text[:end] + "\n\n" + preamble + text[end:].lstrip("\n")
    return preamble + text


def main():
    text = importlib.resources.files("graphify").joinpath("skill.md").read_text(encoding="utf-8")
    adapted = adapt(text)
    (OUTPUT / "work").mkdir(parents=True, exist_ok=True)
    (OUTPUT / "upstream-skill.md").write_text(adapted, encoding="utf-8")
    if len(sys.argv) > 1:
        target = Path(sys.argv[1])
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(adapted, encoding="utf-8")


if __name__ == "__main__":
    main()
