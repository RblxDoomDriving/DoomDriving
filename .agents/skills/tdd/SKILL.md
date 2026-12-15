---
name: tdd
description: Usar siempre al implementar una feature nueva o corregir un bug en src/ (Luau, TestEZ, Lune). Aplica rojo → verde → refactor y exige evidencia de cada fase.
---

# TDD en DoomDriving

Referencia: `tests/README.md` (comandos y plantilla de spec).

## Fase 1 — Rojo (no tocar `src/`)
1. Crea `tests/specs/<Modulo>.spec.luau` con casos de comportamiento observable.
2. Si el módulo puro es nuevo, añade su ruta a `ServerStorage.Source` en
   `tests/unit.project.json` (no lo dupliques).
3. Ejecuta `lune run tests/unit`. Comprueba que el caso nuevo **falla por el
   comportamiento que falta** (aserción), no por import, sintaxis o `require`.
4. Pega la salida del fallo. Prohibido `fit`, `xit`, `SKIP` para esquivarlo.

## Fase 2 — Verde
1. Escribe lo mínimo en `src/` para pasar. Nada de comportamiento sin prueba.
2. Ejecuta `lune run tests/unit` hasta que todo pase. Pega la salida.

## Fase 3 — Refactor
1. Mejora nombres y estructura sin cambiar comportamiento.
2. Ejecuta `lune run tests/unit`, `lune run tests/modules`,
   `lune run tests/integration`, `stylua --check src tests` y `selene src tests`.

## Entrega
Resumen con: spec añadido, salida roja, salida verde, comandos finales y qué
no se pudo probar (con nota de prueba manual en Studio).

## Reglas
- Un bug se reproduce primero con una prueba que falla.
- No debilites ni borres pruebas existentes para que pasen.
- Si algo no es probable con TestEZ, dilo explícitamente; no lo omitas en silencio.
