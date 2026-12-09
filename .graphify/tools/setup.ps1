$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path
$venv = Join-Path $root ".graphify/.venv"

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
& $python (Join-Path $PSScriptRoot "adapt_skill.py") (Join-Path $skillDirectory "SKILL.md")
if ($LASTEXITCODE -ne 0) { throw "No se pudo registrar la skill local." }

Write-Host "Graphify instalado en .graphify/.venv. No reutilices un entorno virtual movido."
Write-Host "Claude Code: activa .graphify/.venv/Scripts/Activate.ps1 y usa /graphify .graphify/corpus."
Write-Host "OpenCode: la skill y el comando /graphify estan incluidos en .opencode/."
Write-Host "Graphify no valida Luau ni publica cambios en Roblox."
