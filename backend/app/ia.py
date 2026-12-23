"""Gemini propone la rutina; el backend comprueba cada número antes de aceptarla."""

import json
import logging
import re
from typing import Protocol

from pydantic import BaseModel, Field, ValidationError

from app import motor
from app.modelos import EjercicioPautado, Perfil, Rutina, Sesion

log = logging.getLogger("fibra.ia")
INTENTOS = 2
MARGEN_MINUTOS = 5
MAX_EJERCICIOS = 10
# La IA no cita ciencia: las citas salen solo de estudios.json.
CITA = re.compile(r"estudio|et al|metaan|investigaci|\b(19|20)\d\d\b|https?:", re.IGNORECASE)


class EjercicioIA(BaseModel):
    id: str
    series: int = Field(ge=2, le=5)
    motivo: str = Field(max_length=160)


class SesionIA(BaseModel):
    ejercicios: list[EjercicioIA] = Field(min_length=1, max_length=MAX_EJERCICIOS)


class PropuestaIA(BaseModel):
    resumen: str = Field(max_length=400)
    sesiones: list[SesionIA]


class Generador(Protocol):
    async def __call__(self, instrucciones: str, peticion: str) -> str: ...


INSTRUCCIONES = """Eres un entrenador que personaliza rutinas de gimnasio en español de España.
Recibes un perfil, una rutina base ya válida y la lista de ejercicios permitidos.
Mejora la base para esta persona: elige ejercicios, orden y series.
Reglas:
- Usa solo los id de "permitidos". No repitas un ejercicio en la misma sesión.
- Mantén el número y el orden de las sesiones de la base, y los músculos de cada una.
- Entre 2 y 5 series por ejercicio. No superes "minutos_por_sesion".
- No bajes las series semanales de ningún músculo grande por debajo de "minimo_series".
- Los ejercicios con varios músculos van primero.
- "motivo": una frase corta, dirigida a la persona con tú, sobre por qué le conviene.
- "resumen": dos frases sencillas sobre el plan.
- No menciones estudios, autores, años ni consejos médicos."""


def _peticion(perfil: Perfil, base: list[Sesion]) -> str:
    """Solo salen los datos necesarios; la edad viaja como tramo."""
    return json.dumps(
        {
            "perfil": {
                "objetivo": perfil.objetivo,
                "nivel": {1: "principiante", 2: "intermedio", 3: "avanzado"}[perfil.nivel],
                "tramo_edad": "65 o más" if perfil.edad >= 65 else "menos de 65",
                "minutos_por_sesion": perfil.minutos,
            },
            "minimo_series": _minimos(perfil, base),
            "base": [
                {"nombre": s.nombre, "ejercicios": [{"id": e.ejercicio.id, "series": e.series} for e in s.ejercicios]}
                for s in base
            ],
            "permitidos": [
                {"id": e.id, "nombre": e.nombre, "patron": e.patron, "musculo": e.musculo, "secundarios": e.secundarios}
                for e in motor.candidatos(perfil)
            ],
        },
        ensure_ascii=False,
    )


def _minimos(perfil: Perfil, base: list[Sesion]) -> dict[str, float]:
    """Mínimo por músculo: la meta del objetivo, o lo que alcance la base si es menos."""
    cuenta, meta = motor.volumen(base), motor.objetivo_series(perfil)
    return {m: min(cuenta.get(m, 0), meta) for m in motor.MUSCULOS_GRANDES}


def validar(perfil: Perfil, base: list[Sesion], propuesta: PropuestaIA) -> tuple[list[Sesion], list[str]]:
    """Devuelve las sesiones pautadas y la lista de errores (vacía si es válida)."""
    permitidos = {e.id: e for e in motor.candidatos(perfil)}
    if len(propuesta.sesiones) != len(base):
        return [], [f"Debe haber {len(base)} sesiones y hay {len(propuesta.sesiones)}."]
    errores: list[str] = []
    sesiones: list[Sesion] = []
    textos = [propuesta.resumen]
    for n, (ia, original) in enumerate(zip(propuesta.sesiones, base, strict=True), start=1):
        ids = [e.id for e in ia.ejercicios]
        if desconocidos := [i for i in ids if i not in permitidos]:
            errores.append(f"Sesión {n}: id no permitidos {desconocidos}.")
            continue
        if len(set(ids)) != len(ids):
            errores.append(f"Sesión {n}: hay ejercicios repetidos.")
        pautados: list[EjercicioPautado] = []
        compuestos = 0
        for e in ia.ejercicios:
            ejercicio = permitidos[e.id]
            # Repeticiones, esfuerzo y descanso salen siempre de las reglas citadas.
            p = motor.pauta(perfil, ejercicio, principal=compuestos < 2)
            compuestos += ejercicio.compuesto
            textos.append(e.motivo)
            pautados.append(
                EjercicioPautado(
                    ejercicio=ejercicio,
                    series=e.series,
                    motivo=e.motivo,
                    reps_min=p.reps_min,
                    reps_max=p.reps_max,
                    rir=p.rir,
                    descanso_s=p.descanso_s,
                )
            )
        duracion = motor.minutos(pautados)
        limite = max(perfil.minutos, original.minutos_estimados) + MARGEN_MINUTOS
        if duracion > limite:
            errores.append(f"Sesión {n}: dura {duracion} min y el máximo es {limite}.")
        sesiones.append(Sesion(nombre=original.nombre, minutos_estimados=duracion, ejercicios=pautados))
    if errores:
        return [], errores
    cuenta = motor.volumen(sesiones)
    for musculo, minimo in _minimos(perfil, base).items():
        if cuenta.get(musculo, 0) < minimo:
            errores.append(f"{musculo}: {cuenta.get(musculo, 0):g} series y el mínimo es {minimo:g}.")
    tope = max(motor.MAX_SERIES_MUSCULO, *motor.volumen(base).values())
    errores += [f"{m}: {s:g} series y el máximo es {tope:g}." for m, s in cuenta.items() if s > tope]
    if any(CITA.search(t) for t in textos):
        errores.append("Los textos no pueden mencionar estudios, autores ni años.")
    return sesiones, errores


async def rutina_con_ia(perfil: Perfil, generar: Generador) -> Rutina:
    """Pide la rutina, reintenta una vez con los errores y, si falla, usa las reglas."""
    base = motor.base(perfil)
    peticion = _peticion(perfil, base)
    extra = ""
    for intento in range(1, INTENTOS + 1):
        try:
            propuesta = PropuestaIA.model_validate_json(await generar(INSTRUCCIONES, peticion + extra))
        except ValidationError as error:
            errores = [f"{'.'.join(map(str, e['loc']))}: {e['msg']}" for e in error.errors()]
        except Exception as error:  # red, cuota o clave: la app sigue con las reglas
            log.warning("Gemini no disponible: %s", type(error).__name__)
            break
        else:
            sesiones, errores = validar(perfil, base, propuesta)
            if not errores:
                return motor.componer(perfil, sesiones, "ia", propuesta.resumen)
        log.info("Propuesta %d rechazada: %s", intento, errores)
        extra = "\nTu propuesta anterior falló. Corrige: " + " ".join(errores)
    return motor.rutina_por_reglas(perfil)


def crear_generador(clave: str, modelo: str) -> Generador:
    from google import genai
    from google.genai import types

    cliente = genai.Client(api_key=clave, http_options=types.HttpOptions(timeout=45_000))

    async def generar(instrucciones: str, peticion: str) -> str:
        respuesta = await cliente.aio.models.generate_content(
            model=modelo,
            contents=peticion,
            config=types.GenerateContentConfig(
                system_instruction=instrucciones,
                response_mime_type="application/json",
                response_json_schema=PropuestaIA.model_json_schema(),
            ),
        )
        return respuesta.text or ""

    return generar
