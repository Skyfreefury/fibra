"""Contratos de la API."""

from enum import StrEnum
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class Objetivo(StrEnum):
    HIPERTROFIA = "hipertrofia"
    FUERZA = "fuerza"
    PERDER_GRASA = "perder_grasa"
    SALUD = "salud"


Material = Literal["barra", "mancuernas", "banco", "poleas", "maquinas", "barra_dominadas", "bandas"]
Molestia = Literal["hombro", "lumbar", "rodilla", "codo_muneca"]


class Perfil(BaseModel):
    model_config = ConfigDict(extra="forbid")

    objetivo: Objetivo
    nivel: int = Field(ge=1, le=3, description="1 principiante, 2 intermedio, 3 avanzado")
    dias: int = Field(ge=2, le=6)
    minutos: Literal[30, 45, 60, 75, 90]
    edad: int = Field(ge=18, le=100)
    material: set[Material] = Field(default_factory=set)
    molestias: set[Molestia] = Field(default_factory=set)
    alerta_medica: bool = Field(description="Dolor en el pecho, enfermedad, embarazo o cirugía reciente")


class Ejercicio(BaseModel):
    id: str
    nombre: str
    patron: str
    musculo: str
    secundarios: list[str]
    material: list[Material]
    nivel: int
    evitar: list[Molestia]
    compuesto: bool
    por_tiempo: bool
    con_carga: bool
    pasos: list[str]


class Estudio(BaseModel):
    id: str
    cita: str
    titulo: str
    revista: str
    anio: int
    doi: str
    pmid: str
    tipo: str
    hallazgo: str
    limite: str


class EjercicioPautado(BaseModel):
    ejercicio: Ejercicio
    series: int
    reps_min: int
    reps_max: int
    rir: int
    descanso_s: int
    motivo: str


class Sesion(BaseModel):
    nombre: str
    minutos_estimados: int
    ejercicios: list[EjercicioPautado]


class Decision(BaseModel):
    titulo: str
    valor: str
    explicacion: str
    estudios: list[str]


class Rutina(BaseModel):
    origen: Literal["ia", "reglas"]
    objetivo: Objetivo
    resumen: str
    sesiones: list[Sesion]
    series_semanales: dict[str, float]
    decisiones: list[Decision]
    avisos: list[str]
    estudios: list[Estudio]
