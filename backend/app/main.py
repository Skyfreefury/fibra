"""API de Fibra. No guarda datos: la rutina y los registros viven en el móvil."""

from functools import lru_cache
from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

from app.datos import ESTUDIOS
from app.ia import Generador, crear_generador, rutina_con_ia
from app.modelos import Estudio, Perfil, Rutina
from app.motor import rutina_por_reglas


class Ajustes(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    gemini_api_key: SecretStr | None = None
    gemini_modelo: str = "gemini-3.8-flash"
    # Déjalo en false en una demo pública: la capa gratuita de Gemini no admite usuarios del EEE.
    fibra_ia: bool = True
    # Expresión para los orígenes web permitidos. Por defecto, solo el propio equipo.
    fibra_cors: str = r"http://(localhost|127\.0\.0\.1)(:\d+)?"


ajustes = Ajustes()


@lru_cache
def generador() -> Generador | None:
    if not ajustes.fibra_ia or ajustes.gemini_api_key is None or not ajustes.gemini_api_key.get_secret_value():
        return None
    return crear_generador(ajustes.gemini_api_key.get_secret_value(), ajustes.gemini_modelo)


app = FastAPI(title="Fibra")
app.add_middleware(
    CORSMiddleware, allow_origin_regex=ajustes.fibra_cors, allow_methods=["GET", "POST"], allow_headers=["content-type"]
)


@app.get("/salud")
def salud(ia: Annotated[Generador | None, Depends(generador)]) -> dict[str, bool]:
    return {"ok": True, "ia": ia is not None}


@app.get("/estudios")
def estudios() -> list[Estudio]:
    return list(ESTUDIOS.values())


@app.post("/rutinas")
async def crear_rutina(perfil: Perfil, ia: Annotated[Generador | None, Depends(generador)]) -> Rutina:
    if perfil.alerta_medica:
        raise HTTPException(409, "Antes de empezar, habla con tu médico. Fibra no puede adaptar la rutina a tu caso.")
    return rutina_por_reglas(perfil) if ia is None else await rutina_con_ia(perfil, ia)
