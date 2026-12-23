"""Motor de reglas: convierte un perfil en una rutina sin usar IA.

Los números que vienen de un estudio se citan en `decisiones()`. El resto
(orden de los ejercicios, tiempos por serie, contar 0,5 series para los músculos
secundarios) son criterios de diseño de la app y se dicen como tales.
"""

from collections import defaultdict
from dataclasses import dataclass

from app.datos import EJERCICIOS, ESTUDIOS
from app.modelos import Decision, Ejercicio, EjercicioPautado, Objetivo, Perfil, Rutina, Sesion

CALENTAMIENTO_MIN = 5
SEGUNDOS_POR_SERIE = 40
CAMBIO_DE_EJERCICIO_MIN = 1
MIN_EJERCICIOS = 3
MAX_SERIES_MUSCULO = 20
MUSCULOS_GRANDES = ("pecho", "espalda", "hombro", "cuadriceps", "gluteo", "isquios")

COMPLETO_A = "rodilla empuje_h traccion_h cadera lateral biceps triceps core gemelo".split()
COMPLETO_B = "cadera empuje_v traccion_v rodilla empuje_h femoral core biceps triceps".split()
COMPLETO_C = "rodilla traccion_h empuje_h femoral posterior triceps biceps gemelo core".split()
TORSO_A = "empuje_h traccion_h empuje_v traccion_v lateral biceps triceps pecho_ais".split()
TORSO_B = "traccion_v empuje_h traccion_h lateral pecho_ais posterior triceps biceps".split()
PIERNA_A = "rodilla cadera cuadriceps_ais femoral gemelo core rodilla".split()
PIERNA_B = "cadera rodilla femoral rodilla cadera gemelo core".split()
EMPUJE = "empuje_h empuje_v empuje_h lateral triceps pecho_ais triceps".split()
TRACCION = "traccion_v traccion_h posterior traccion_h biceps traccion_v biceps".split()

PLANTILLAS: dict[int, list[tuple[str, list[str]]]] = {
    2: [("Cuerpo completo A", COMPLETO_A), ("Cuerpo completo B", COMPLETO_B)],
    3: [("Cuerpo completo A", COMPLETO_A), ("Cuerpo completo B", COMPLETO_B), ("Cuerpo completo C", COMPLETO_C)],
    4: [("Torso A", TORSO_A), ("Pierna A", PIERNA_A), ("Torso B", TORSO_B), ("Pierna B", PIERNA_B)],
    5: [
        ("Torso", TORSO_A),
        ("Pierna A", PIERNA_A),
        ("Empuje", EMPUJE),
        ("Tracción", TRACCION),
        ("Pierna B", PIERNA_B),
    ],
    6: [
        ("Empuje A", EMPUJE),
        ("Tracción A", TRACCION),
        ("Pierna A", PIERNA_A),
        ("Empuje B", EMPUJE),
        ("Tracción B", TRACCION),
        ("Pierna B", PIERNA_B),
    ],
}


@dataclass(frozen=True)
class Pauta:
    """Prescripción de un ejercicio según objetivo, nivel y tipo."""

    reps_min: int
    reps_max: int
    rir: int
    descanso_s: int


def candidatos(perfil: Perfil, patron: str | None = None) -> list[Ejercicio]:
    """Ejercicios que la persona puede hacer con su material, nivel y molestias."""
    return [
        e
        for e in EJERCICIOS.values()
        if (patron is None or e.patron == patron)
        and set(e.material) <= perfil.material
        and e.nivel <= perfil.nivel
        and not set(e.evitar) & perfil.molestias
    ]


def pauta(perfil: Perfil, ejercicio: Ejercicio, principal: bool) -> Pauta:
    """`principal` marca los dos primeros compuestos de la sesión."""
    prudente = perfil.nivel == 1 or perfil.edad >= 65
    if ejercicio.por_tiempo:
        return Pauta(20, 40, 2, 60)
    if perfil.objetivo is Objetivo.FUERZA and principal and ejercicio.compuesto and ejercicio.con_carga:
        rangos = {1: (5, 8), 2: (4, 6), 3: (3, 5)}
        return Pauta(*rangos[perfil.nivel], 3 if prudente else 2, 120 if perfil.nivel == 1 else 180)
    if perfil.objetivo is Objetivo.HIPERTROFIA:
        rir = 2 if prudente else 1
        return Pauta(6, 12, rir, 120) if ejercicio.compuesto else Pauta(10, 15, rir, 90)
    rir = 3 if prudente else 2
    return Pauta(8, 12, rir, 90) if ejercicio.compuesto else Pauta(10, 15, rir, 60)


def minutos(ejercicios: list[EjercicioPautado]) -> int:
    total = CALENTAMIENTO_MIN + sum(
        CAMBIO_DE_EJERCICIO_MIN + e.series * (SEGUNDOS_POR_SERIE + e.descanso_s) / 60 for e in ejercicios
    )
    return round(total)


def volumen(sesiones: list[Sesion]) -> dict[str, float]:
    """Series semanales: 1 por músculo principal y 0,5 por secundario."""
    cuenta: dict[str, float] = defaultdict(float)
    for sesion in sesiones:
        for e in sesion.ejercicios:
            cuenta[e.ejercicio.musculo] += e.series
            for musculo in e.ejercicio.secundarios:
                cuenta[musculo] += e.series / 2
    return dict(sorted(cuenta.items(), key=lambda par: -par[1]))


def objetivo_series(perfil: Perfil) -> int:
    return 10 if perfil.objetivo in (Objetivo.HIPERTROFIA, Objetivo.PERDER_GRASA) else 6


def _pautar(perfil: Perfil, ejercicio: Ejercicio, principal: bool) -> EjercicioPautado:
    p = pauta(perfil, ejercicio, principal)
    motivo = (
        "Ejercicio principal del día: va al inicio, cuando estás más fresco."
        if principal and ejercicio.compuesto
        else f"Suma trabajo para {NOMBRES[ejercicio.musculo]}."
    )
    return EjercicioPautado(
        ejercicio=ejercicio,
        series=3 if perfil.objetivo is not Objetivo.SALUD else 2,
        motivo=motivo,
        reps_min=p.reps_min,
        reps_max=p.reps_max,
        rir=p.rir,
        descanso_s=p.descanso_s,
    )


NOMBRES = {
    "pecho": "pecho",
    "hombro": "hombro",
    "espalda": "espalda",
    "cuadriceps": "cuádriceps",
    "gluteo": "glúteo",
    "isquios": "isquios",
    "biceps": "bíceps",
    "triceps": "tríceps",
    "gemelo": "gemelo",
    "core": "abdomen",
}


def _preferencia(perfil: Perfil, ejercicio: Ejercicio, principal: bool, usos: dict[str, int]) -> tuple[int, int]:
    """Menor es mejor; a igualdad manda el orden del catálogo."""
    if perfil.objetivo is Objetivo.FUERZA and principal and ejercicio.compuesto:
        # Fuerza: se repiten los levantamientos con barra para practicarlos cada semana.
        return (0 if "barra" in ejercicio.material and ejercicio.con_carga else 1, usos[ejercicio.id])
    if ejercicio.patron == "core":
        return (0, usos[ejercicio.id])
    if not ejercicio.con_carga:
        return (2, usos[ejercicio.id])
    # Criterio prudente: en salud y a partir de 65 años, máquinas, poleas o mancuernas antes que barra.
    prudente = perfil.objetivo is Objetivo.SALUD or perfil.edad >= 65
    return (1 if prudente and "barra" in ejercicio.material else 0, usos[ejercicio.id])


def _rango(valores: list[float]) -> str:
    bajo, alto = min(valores), max(valores)
    texto = f"{bajo:g}" if bajo == alto else f"{bajo:g} a {alto:g}"
    return texto.replace(".", ",")


def _es_carga_alta(perfil: Perfil, e: EjercicioPautado) -> bool:
    return perfil.objetivo is Objetivo.FUERZA and e.reps_max <= 8


def _montar_sesion(perfil: Perfil, nombre: str, patrones: list[str], usos: dict[str, int]) -> Sesion:
    elegidos: list[EjercicioPautado] = []
    en_sesion: set[str] = set()

    def anadir(opciones: list[Ejercicio]) -> None:
        libres = [e for e in opciones if e.id not in en_sesion]
        if not libres:
            return
        principal = sum(1 for x in elegidos if x.ejercicio.compuesto) < 2
        ejercicio = min(libres, key=lambda e: _preferencia(perfil, e, principal, usos))
        nuevo = _pautar(perfil, ejercicio, principal)
        if len(elegidos) >= MIN_EJERCICIOS and minutos([*elegidos, nuevo]) > perfil.minutos:
            return
        elegidos.append(nuevo)
        en_sesion.add(ejercicio.id)
        usos[ejercicio.id] += 1

    for patron in patrones:
        anadir(candidatos(perfil, patron))
    while len(elegidos) < MIN_EJERCICIOS:
        antes = len(elegidos)
        anadir(candidatos(perfil))
        if len(elegidos) == antes:
            break
    return Sesion(nombre=nombre, minutos_estimados=minutos(elegidos), ejercicios=elegidos)


def _completar_volumen(perfil: Perfil, sesiones: list[Sesion]) -> None:
    """Añade series al músculo grande con menos trabajo mientras quepan en el tiempo."""
    meta = objetivo_series(perfil)
    tope = 5 if perfil.nivel == 3 else 4
    while True:
        cuenta = volumen(sesiones)
        opciones = [
            (cuenta.get(e.ejercicio.musculo, 0), s, e)
            for s in sesiones
            for e in s.ejercicios
            if e.ejercicio.musculo in MUSCULOS_GRANDES
            and cuenta.get(e.ejercicio.musculo, 0) < meta
            and e.series < tope
            and s.minutos_estimados + (SEGUNDOS_POR_SERIE + e.descanso_s) / 60 <= perfil.minutos
        ]
        if not opciones:
            return
        _, sesion, elegido = min(opciones, key=lambda o: (o[0], o[2].series))
        elegido.series += 1
        sesion.minutos_estimados = minutos(sesion.ejercicios)


def _recortar_exceso(sesiones: list[Sesion]) -> None:
    """Quita los últimos ejercicios de un músculo que pasa del tope semanal."""
    while True:
        cuenta = volumen(sesiones)
        opciones = [
            (cuenta[e.ejercicio.musculo], len(s.ejercicios), n, s)
            for s in sesiones
            for n, e in enumerate(s.ejercicios)
            if cuenta[e.ejercicio.musculo] > MAX_SERIES_MUSCULO and len(s.ejercicios) > MIN_EJERCICIOS
        ]
        if not opciones:
            return
        _, _, posicion, sesion = max(opciones, key=lambda o: o[:3])
        del sesion.ejercicios[posicion]
        sesion.minutos_estimados = minutos(sesion.ejercicios)


def base(perfil: Perfil) -> list[Sesion]:
    usos: dict[str, int] = defaultdict(int)
    sesiones = [_montar_sesion(perfil, n, p, usos) for n, p in PLANTILLAS[perfil.dias]]
    _recortar_exceso(sesiones)
    _completar_volumen(perfil, sesiones)
    return sesiones


def decisiones(perfil: Perfil, sesiones: list[Sesion]) -> list[Decision]:
    cuenta = volumen(sesiones)
    grandes = [cuenta[m] for m in MUSCULOS_GRANDES if cuenta.get(m)] or [0]
    todas = [e for s in sesiones for e in s.ejercicios if not e.ejercicio.por_tiempo]
    pesados = [e for e in todas if _es_carga_alta(perfil, e)]
    lista = [
        Decision(
            titulo="Volumen semanal",
            valor=f"{_rango(grandes)} series por músculo grande",
            explicacion="Más series semanales suelen dar más músculo. La referencia para crecer es llegar a 10. "
            "Los músculos que ayudan en un ejercicio cuentan media serie, que es un criterio de la app.",
            estudios=["acsm2026", "schoenfeld2017"],
        ),
        Decision(
            titulo="Días de entreno",
            valor=f"{perfil.dias} por semana",
            explicacion="Se recomiendan al menos 2 sesiones semanales. Con el mismo volumen, "
            "repartirlo en más días apenas cambia el crecimiento, así que manda tu agenda.",
            estudios=["acsm2026", "schoenfeld2019"],
        ),
    ]
    if pesados:
        lista += [
            Decision(
                titulo="Peso en los ejercicios principales",
                valor=f"{_rango([n for e in pesados for n in (e.reps_min, e.reps_max)])} repeticiones con peso alto",
                explicacion="Las cargas de al menos el 80 % de tu máximo dan más fuerza, y conviene hacerlas al inicio.",
                estudios=["acsm2026", "currier2023"],
            ),
            Decision(
                titulo="Descanso",
                valor=f"{_rango([e.descanso_s for e in pesados])} s en los principales",
                explicacion="Quien ya entrena parece necesitar más de 2 minutos. A quien empieza le bastan de 1 a 2.",
                estudios=["grgic2018"],
            ),
        ]
    else:
        lista += [
            Decision(
                titulo="Repeticiones",
                valor=_rango([n for e in todas for n in (e.reps_min, e.reps_max)]),
                explicacion="El músculo crece con un rango amplio de repeticiones. Este rango resulta cómodo y seguro.",
                estudios=["schoenfeld2021", "currier2023"],
            ),
            Decision(
                titulo="Descanso",
                valor=f"{_rango([e.descanso_s for e in todas])} s",
                explicacion="Descansar más de 60 s da una pequeña ventaja. A partir de 90 s no se aprecia más mejora; "
                "los ejercicios grandes llevan algo más por comodidad.",
                estudios=["singer2024"],
            ),
        ]
    lista.append(
        Decision(
            titulo="Esfuerzo",
            valor=f"Para con {_rango([e.rir for e in todas])} en reserva",
            explicacion="En reserva son las repeticiones que aún podrías hacer. Acercarte al fallo ayuda a ganar músculo, pero no hace falta llegar a él.",
            estudios=["robinson2024", "refalo2023"],
        )
    )
    if perfil.objetivo in (Objetivo.PERDER_GRASA, Objetivo.SALUD):
        lista.append(
            Decision(
                titulo="Cardio",
                valor="150 a 300 min semanales a ritmo moderado",
                explicacion="Es la recomendación general para adultos. Caminar rápido cuenta. "
                "Puedes repartirlo en los días que quieras.",
                estudios=["oms2020"],
            )
        )
    if perfil.objetivo is Objetivo.HIPERTROFIA:
        lista.append(
            Decision(
                titulo="Si haces cardio",
                valor="Mejor bici que correr",
                explicacion="El cardio puede frenar un poco el crecimiento. La evidencia preliminar ve menos efecto en bici.",
                estudios=["lundberg2022"],
            )
        )
    if perfil.objetivo is Objetivo.PERDER_GRASA:
        lista.append(
            Decision(
                titulo="Conservar músculo",
                valor="Déficit de hasta unas 500 kcal al día",
                explicacion="Con déficits mayores se pierde la ganancia de masa magra. "
                "Consulta a un dietista para una pauta personal.",
                estudios=["murphy2022"],
            )
        )
    if perfil.edad >= 65:
        lista.append(
            Decision(
                titulo="Edad",
                valor="Más margen antes del fallo",
                explicacion="La fuerza ayuda a conservar músculo y función. El margen extra es un criterio prudente de la app.",
                estudios=["fragala2019"],
            )
        )
    return lista


def avisos(perfil: Perfil, sesiones: list[Sesion]) -> list[str]:
    cuenta = volumen(sesiones)
    faltan = [NOMBRES[m] for m in MUSCULOS_GRANDES if not cuenta.get(m)]
    textos = []
    if faltan:
        textos.append(f"Con tu material y molestias no hay ejercicios en el catálogo para: {', '.join(faltan)}.")
    meta = objetivo_series(perfil)
    bajos = [NOMBRES[m] for m in MUSCULOS_GRANDES if 0 < cuenta.get(m, 0) < meta]
    if bajos and perfil.objetivo is Objetivo.HIPERTROFIA:
        textos.append(f"No llegan a {meta} series semanales: {', '.join(bajos)}. Añade días o minutos para subirlas.")
    if perfil.objetivo is Objetivo.FUERZA and not any(
        _es_carga_alta(perfil, e) for s in sesiones for e in s.ejercicios
    ):
        textos.append(
            "Para ganar fuerza máxima hace falta peso alto. Con tu material la rutina mejora tu base general."
        )
    if perfil.molestias:
        textos.append(
            "Se han quitado ejercicios que suelen cargar tus zonas con molestias. "
            "Es un filtro general: si hay dolor, consulta a un fisioterapeuta."
        )
    return textos


def componer(perfil: Perfil, sesiones: list[Sesion], origen: str, resumen: str) -> Rutina:
    decididas = decisiones(perfil, sesiones)
    citados = dict.fromkeys(i for d in decididas for i in d.estudios)
    return Rutina(
        origen=origen,
        objetivo=perfil.objetivo,
        resumen=resumen,
        sesiones=sesiones,
        series_semanales=volumen(sesiones),
        decisiones=decididas,
        avisos=avisos(perfil, sesiones),
        estudios=[ESTUDIOS[i] for i in citados],
    )


def rutina_por_reglas(perfil: Perfil) -> Rutina:
    sesiones = base(perfil)
    resumen = (
        f"{perfil.dias} sesiones por semana de hasta {perfil.minutos} minutos. "
        "Cuando completes todas las series en el tope de repeticiones, sube un poco el peso."
    )
    return componer(perfil, sesiones, "reglas", resumen)
