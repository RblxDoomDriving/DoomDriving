$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path
$venv = Join-Path $root ".venv-graphify-py312"

# Entorno aislado: no cambia paquetes globales ni instala hooks de Git.
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    throw "Instala uv antes de continuar: https://docs.astral.sh/uv/getting-started/installation/"
}

$python = Join-Path $venv "Scripts/python.exe"
if (-not (Test-Path $python)) {
    # graspologic requiere Python <3.13; uv descarga 3.12 si no esta disponible.
    uv venv --python 3.12 $venv
    if ($LASTEXITCODE -ne 0) { throw "No se pudo crear el entorno Python 3.12." }
}

uv pip install --python $python -r (Join-Path $PSScriptRoot "requirements.txt")
if ($LASTEXITCODE -ne 0) { throw "No se pudo instalar Graphify." }

# Instala la skill solo en este repositorio, sin modificar ~/.claude.
$skillDirectory = Join-Path $root ".claude/skills/graphify"
New-Item -ItemType Directory -Force -Path $skillDirectory | Out-Null
& $python -c "import importlib.resources, pathlib, sys; text = importlib.resources.files('graphify').joinpath('skill.md').read_text(encoding='utf-8'); pathlib.Path(sys.argv[1]).write_text(text.replace('python3', 'python'), encoding='utf-8')" (Join-Path $skillDirectory "SKILL.md")
if ($LASTEXITCODE -ne 0) { throw "No se pudo registrar la skill local." }

Write-Host "Graphify instalado. Activa .venv-graphify-py312/Scripts/Activate.ps1 antes de abrir Claude Code."
Write-Host "Dentro de Claude Code usa /graphify ."
Write-Host "OpenCode: la skill y el comando /graphify estan incluidos en .opencode/."
Write-Host "Graphify no valida Luau ni publica cambios en Roblox."
