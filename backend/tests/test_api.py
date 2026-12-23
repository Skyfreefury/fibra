import asyncio
import json

import pytest
from fastapi.testclient import TestClient

from app import motor
from app.ia import rutina_con_ia
from app.main import app, generador
from tests.test_motor import perfil

CUERPO = perfil().model_dump(mode="json")


def propuesta(p, resumen="Plan de cuatro días. Sube el peso poco a poco.", motivo="Te da una base firme."):
    return {
        "resumen": resumen,
        "sesiones": [
            {"ejercicios": [{"id": e.ejercicio.id, "series": e.series, "motivo": motivo} for e in s.ejercicios]}
            for s in motor.base(p)
        ],
    }


def falso(*respuestas):
    """Gemini simulado: devuelve cada respuesta en orden y guarda las peticiones."""
    cola, peticiones = list(respuestas), []

    async def generar(_, peticion):
        peticiones.append(peticion)
        r = cola.pop(0)
        if isinstance(r, Exception):
            raise r
        return r if isinstance(r, str) else json.dumps(r)

    generar.peticiones = peticiones
    return generar


def ejecutar(p, g):
    return asyncio.run(rutina_con_ia(p, g))


def test_acepta_una_propuesta_valida():
    p = perfil()
    r = ejecutar(p, falso(propuesta(p)))
    assert r.origen == "ia"
    assert r.sesiones[0].ejercicios[0].motivo == "Te da una base firme."


def test_corrige_en_el_segundo_intento():
    p = perfil()
    mala = propuesta(p)
    mala["sesiones"][0]["ejercicios"][0]["id"] = "9999"
    g = falso(mala, propuesta(p))
    assert ejecutar(p, g).origen == "ia"
    assert "9999" in g.peticiones[1]


def _sin_series(d):
    for s in d["sesiones"]:
        for e in s["ejercicios"]:
            e["series"] = 2


def _repetido(d):
    d["sesiones"][0]["ejercicios"][1] = d["sesiones"][0]["ejercicios"][0]


def _cita(d):
    d["sesiones"][0]["ejercicios"][0]["motivo"] = "Según García et al. 2019, es el mejor."


def _faltan_sesiones(d):
    d["sesiones"].pop()


@pytest.mark.parametrize("romper", [_sin_series, _repetido, _cita, _faltan_sesiones])
def test_rechaza_propuestas_malas_y_usa_las_reglas(romper):
    p = perfil()
    mala = propuesta(p)
    romper(mala)
    assert ejecutar(p, falso(mala, mala)).origen == "reglas"


def test_rechaza_ejercicio_que_carga_una_zona_con_molestias():
    p = perfil(molestias={"rodilla"})
    mala = propuesta(p)
    mala["sesiones"][1]["ejercicios"][0]["id"] = "0122"
    assert ejecutar(p, falso(mala, mala)).origen == "reglas"


@pytest.mark.parametrize("fallo", [["no es json", "tampoco"], [TimeoutError()]])
def test_si_gemini_falla_responde_con_las_reglas(fallo):
    assert ejecutar(perfil(), falso(*fallo)).origen == "reglas"


def test_la_ia_no_recibe_edad_exacta_ni_molestias():
    p = perfil(edad=43, molestias={"rodilla"})
    g = falso(propuesta(p))
    ejecutar(p, g)
    assert "43" not in json.loads(g.peticiones[0])["perfil"].values()
    assert "molestias" not in g.peticiones[0]


@pytest.fixture
def cliente():
    app.dependency_overrides[generador] = lambda: None
    yield TestClient(app)
    app.dependency_overrides.clear()


def test_api_devuelve_rutina(cliente):
    r = cliente.post("/rutinas", json=CUERPO)
    assert r.status_code == 200
    assert r.json()["origen"] == "reglas"


def test_api_frena_con_alerta_medica(cliente):
    assert cliente.post("/rutinas", json=CUERPO | {"alerta_medica": True}).status_code == 409


def test_api_rechaza_campos_desconocidos(cliente):
    assert cliente.post("/rutinas", json=CUERPO | {"peso": 70}).status_code == 422
