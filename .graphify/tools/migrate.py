"""Move legacy artifacts without overwriting files or changing historical content."""
import hashlib
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRATCH = (
    ".graphify_cached.json", ".graphify_analysis.json", ".graphify_labels.json",
    ".graphify_detect.json", ".graphify_ast.json", ".graphify_extract.json",
    ".graphify_semantic.json", ".graphify_semantic_new.json",
    ".graphify_uncached.txt", ".graphify_uncached.json", ".graphify_old.json",
    ".graphify_render.py", ".graphify_detect_incremental.json",
)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def update_manifest(output):
    manifest = output / "manifest.json"
    if not manifest.is_file():
        return
    data = json.loads(manifest.read_text(encoding="utf-8"))
    converted = {
        (".graphify/corpus/" + key.replace("\\", "/").split("/", 1)[1]
         if key.replace("\\", "/").startswith(".graphify-corpus/") else key): value
        for key, value in data.items()
    }
    if converted != data:
        backup = output / "work" / "legacy-manifest.json"
        backup.parent.mkdir(parents=True, exist_ok=True)
        if backup.exists():
            raise FileExistsError(backup)
        shutil.copy2(manifest, backup)
        manifest.write_text(json.dumps(converted, indent=2), encoding="utf-8")


def migrate(root=ROOT):
    root = Path(root)
    output = root / ".graphify" / "output"
    moves = []
    for old, new in (
        (root / ".graphify-corpus", root / ".graphify" / "corpus"),
        (root / "graphify-out", output),
    ):
        if old.exists():
            moves.append((old, new))
    moves += [(root / name, output / "work" / name) for name in SCRATCH if (root / name).is_file()]
    # Preflight every destination before moving anything.
    for old, new in moves:
        if new.exists():
            raise FileExistsError(f"No se sobrescribe {new}; origen conservado: {old}")
        if old.is_file() and (root / "graphify-out" / "work" / old.name).exists():
            raise FileExistsError(f"Colisión en los temporales migrados: {old.name}")
    for audit in (output / "work/migration.json", root / "graphify-out/work/migration.json"):
        if moves and audit.exists():
            raise FileExistsError(audit)
    inventory = []
    for old, new in moves:
        files = sorted(old.rglob("*")) if old.is_dir() else [old]
        checksums = {
            p.relative_to(old).as_posix() if old.is_dir() else "": digest(p)
            for p in files if p.is_file()
        }
        new.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(old), str(new))
        for relative, expected in checksums.items():
            target = new / relative if relative else new
            if digest(target) != expected:
                raise RuntimeError(f"Contenido alterado al mover {target}")
        inventory.append({
            "from": old.relative_to(root).as_posix(),
            "to": new.relative_to(root).as_posix(),
            "sha256": checksums,
        })
    if inventory:
        work = output / "work"
        work.mkdir(parents=True, exist_ok=True)
        # Keep an audit without overwriting a previous migration record.
        audit = work / "migration.json"
        audit.write_text(json.dumps(inventory, indent=2), encoding="utf-8")
    update_manifest(output)
    print(f"Migrados y verificados {len(moves)} elementos. Entorno anterior intacto.")
    return inventory


if __name__ == "__main__":
    migrate()
