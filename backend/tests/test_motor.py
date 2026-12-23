import itertools

import pytest

from app import motor
from app.datos import EJERCICIOS, ESTUDIOS
from app.modelos import Perfil

GIMNASIO = {"barra", "mancuernas", "banco", "poleas", "maquinas", "barra_dominadas", "bandas"}


def perfil(**cambios) -> Perfil:
    datos = dict(objetivo="hipertrofia", nivel=2, dias=4, minutos=60, edad=25, material=GIMNASIO, alerta_medica=False)
    return Perfil(**datos | cambios)


COMBINACIONES = list(
    itertools.product(
        ["hipertrofia", "fuerza", "perder_grasa", "salud"],
        [1, 2, 3],
        [2, 3, 4, 5, 6],
        [30, 60, 90],
        [GIMNASIO, {"mancuernas"}, {"bandas"}, set()],
        [set(), {"rodilla"}, {"hombro", "lumbar", "rodilla", "codo_muneca"}],
    )
)


def test_todas_las_combinaciones_dan_una_rutina_valida():
    for objetivo, nivel, dias, minutos, material, molestias in COMBINACIONES:
        p = perfil(objetivo=objetivo, nivel=nivel, dias=dias, minutos=minutos, material=material, molestias=molestias)
        r = motor.rutina_por_reglas(p)
        assert len(r.sesiones) == dias
        for s in r.sesiones:
            ids = [e.ejercicio.id for e in s.ejercicios]
            assert ids, p
            assert len(ids) == len(set(ids))
            assert len(ids) <= motor.MIN_EJERCICIOS or s.minutos_estimados <= minutos + 1, p
            for e in s.ejercicios:
                assert set(e.ejercicio.material) <= material
                assert e.ejercicio.nivel <= nivel
                assert not set(e.ejercicio.evitar) & molestias
        excesos = {m: v for m, v in r.series_semanales.items() if v > motor.MAX_SERIES_MUSCULO}
        assert not excesos or all(
            len(s.ejercicios) <= motor.MIN_EJERCICIOS
            for s in r.sesiones
            if any(e.ejercicio.musculo in excesos for e in s.ejercicios)
        ), (p, excesos)
        assert all(i in ESTUDIOS for d in r.decisiones for i in d.estudios)


def test_hipertrofia_con_tiempo_llega_a_diez_series():
    r = motor.rutina_por_reglas(perfil(dias=4, minutos=90))
    assert all(r.series_semanales[m] >= 10 for m in motor.MUSCULOS_GRANDES), r.series_semanales


def test_fuerza_pone_carga_alta_y_descanso_largo_al_principio():
    r = motor.rutina_por_reglas(perfil(objetivo="fuerza"))
    for s in r.sesiones:
        assert s.ejercicios[0].reps_max <= 6
        assert s.ejercicios[0].descanso_s >= 180


def test_avisa_cuando_falta_material():
    r = motor.rutina_por_reglas(perfil(material=set()))
    assert any("espalda" in a or "cuádriceps" in a for a in r.avisos)


def test_cada_ejercicio_tiene_sus_dos_dibujos():
    from pathlib import Path

    carpeta = Path(__file__).resolve().parents[2] / "app" / "assets" / "ejercicios"
    for id_ in EJERCICIOS:
        assert (carpeta / f"{id_}_0.svg").exists() and (carpeta / f"{id_}_1.svg").exists()


@pytest.mark.parametrize("cambio", [{"edad": 17}, {"dias": 7}, {"minutos": 50}, {"material": {"cohete"}}])
def test_perfil_rechaza_valores_fuera_de_rango(cambio):
    with pytest.raises(ValueError):
        perfil(**cambio)


def test_principiante_con_barra_recibe_los_basicos():
    r = motor.rutina_por_reglas(perfil(objetivo="fuerza", nivel=1, dias=3, material={"barra", "banco"}))
    nombres = {e.ejercicio.nombre for s in r.sesiones for e in s.ejercicios}
    assert {"Sentadilla con barra", "Press de banca con barra"} <= nombres
    assert not r.avisos


def test_en_un_gimnasio_no_salen_bandas():
    r = motor.rutina_por_reglas(perfil(dias=6, minutos=60))
    assert not any("bandas" in e.ejercicio.material for s in r.sesiones for e in s.ejercicios)


def test_fuerza_sin_peso_lo_avisa():
    r = motor.rutina_por_reglas(perfil(objetivo="fuerza", material=set()))
    assert any("peso alto" in a for a in r.avisos)
    assert not any("peso alto" in d.valor for d in r.decisiones)
