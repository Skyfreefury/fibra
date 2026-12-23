"""Catálogo de ejercicios y estudios, cargados una vez al arrancar."""

import json
from pathlib import Path

from app.modelos import Ejercicio, Estudio

_CARPETA = Path(__file__).parent


def _leer(nombre: str) -> list[dict]:
    return json.loads((_CARPETA / nombre).read_text(encoding="utf-8"))


EJERCICIOS: dict[str, Ejercicio] = {e["id"]: Ejercicio(**e) for e in _leer("ejercicios.json")}
ESTUDIOS: dict[str, Estudio] = {e["id"]: Estudio(**e) for e in _leer("estudios.json")}
