"""Guarda rutinas del motor de Python para comparar con ellas el motor de la app.

Uso, desde backend/: python -m scripts.crear_muestras [salto] [salida]
"""

import itertools
import json
import sys
from pathlib import Path

from app import motor
from app.modelos import Perfil

GIMNASIO = ["barra", "mancuernas", "banco", "poleas", "maquinas", "barra_dominadas", "bandas"]
CAMPOS = ("objetivo", "nivel", "dias", "minutos", "edad", "material", "molestias")
PERFILES = itertools.product(
    ["hipertrofia", "fuerza", "perder_grasa", "salud"],
    [1, 2, 3],
    [2, 3, 4, 5, 6],
    [30, 45, 60, 75, 90],
    [25, 70],
    [GIMNASIO, ["mancuernas"], ["barra", "banco"], ["bandas"], []],
    [[], ["rodilla"], ["hombro", "lumbar", "rodilla", "codo_muneca"]],
)


def main(salto: int, salida: Path) -> None:
    lineas = []
    for valores in itertools.islice(PERFILES, 0, None, salto):
        perfil = dict(zip(CAMPOS, valores, strict=True))
        rutina = motor.rutina_por_reglas(Perfil(**perfil, alerta_medica=False)).model_dump(mode="json")
        for e in (e for s in rutina["sesiones"] for e in s["ejercicios"]):
            e["ejercicio"] = e["ejercicio"]["id"]
        rutina["estudios"] = [e["id"] for e in rutina["estudios"]]
        lineas.append(json.dumps({"perfil": perfil, "rutina": rutina}, ensure_ascii=False))
    salida.write_text("\n".join(lineas), encoding="utf-8")
    print(f"{len(lineas)} rutinas en {salida}")


if __name__ == "__main__":
    raiz = Path(__file__).resolve().parents[2]
    main(
        int(sys.argv[1]) if len(sys.argv) > 1 else 97,
        Path(sys.argv[2]) if len(sys.argv) > 2 else raiz / "app" / "test" / "datos" / "muestras.jsonl",
    )
