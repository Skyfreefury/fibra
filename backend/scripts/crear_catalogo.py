"""Genera el catálogo en español y copia los dibujos de Kinase a la app.

Uso: python scripts/crear_catalogo.py <ruta-al-clon-de-kinase>
Los dibujos son de Everkinetic (Greg Priday), licencia CC BY-SA 4.0.
"""

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]

# id | nombre | patrón | músculo | secundarios | material | nivel | evitar con molestias en | pasos
FILAS = """
0042|Press de banca con barra|empuje_h|pecho|triceps,hombro|barra,banco|1|hombro|Túmbate con los pies firmes y los omóplatos juntos.;Baja la barra con control hasta la mitad del pecho.;Empuja hasta estirar los brazos sin despegar la espalda.
0080|Press inclinado con mancuernas|empuje_h|pecho|triceps,hombro|mancuernas,banco|1||Inclina el banco y coloca las mancuernas a los lados del pecho.;Empuja hacia arriba hasta casi estirar los brazos.;Baja despacio hasta notar el pecho estirado.
0066|Press de pecho en máquina|empuje_h|pecho|triceps,hombro|maquinas|1||Ajusta el asiento para que los agarres queden a la altura del pecho.;Empuja hacia delante sin bloquear los codos.;Vuelve despacio sin dejar caer el peso.
0043|Press inclinado con barra|empuje_h|pecho|triceps,hombro|barra,banco|2|hombro|Túmbate en el banco inclinado y separa las manos algo más que los hombros.;Baja la barra a la parte alta del pecho.;Empuja hasta estirar los brazos.
0077|Flexiones|empuje_h|pecho|triceps,hombro,core||1|codo_muneca|Pon las manos algo más abiertas que los hombros.;Baja con el cuerpo en línea recta de cabeza a talones.;Empuja el suelo hasta estirar los brazos.
0075|Flexiones con pies elevados|empuje_h|pecho|triceps,hombro,core|banco|2|codo_muneca,hombro|Apoya los pies en un banco y las manos en el suelo.;Baja con el abdomen apretado y la cadera alineada.;Empuja hasta estirar los brazos.
0056|Aperturas con mancuernas|pecho_ais|pecho|hombro|mancuernas,banco|1|hombro|Sube las mancuernas sobre el pecho con los codos algo doblados.;Abre los brazos hasta notar el pecho estirado.;Cierra como si abrazaras un árbol.
0048|Cruce en poleas|pecho_ais|pecho|hombro|poleas|1||Coge un agarre en cada mano y da un paso al frente.;Junta las manos delante del cuerpo con los codos algo doblados.;Abre despacio sin que los hombros se vayan hacia atrás.
0004|Press militar sentado con barra|empuje_v|hombro|triceps|barra,banco|1|hombro,lumbar|Siéntate con la espalda recta y la barra a la altura de la barbilla.;Empuja por encima de la cabeza.;Baja con control hasta la posición inicial.
0038|Press de hombro a una mano|empuje_v|hombro|triceps,core|mancuernas|1|hombro|Lleva la mancuerna a la altura del hombro.;Empuja hacia arriba sin inclinar el cuerpo.;Baja despacio y cambia de brazo al acabar la serie.
0018|Elevaciones laterales|lateral|hombro||mancuernas|1||De pie, deja las mancuernas a los lados.;Sube los brazos hasta la altura de los hombros.;Baja despacio sin balancearte.
0017|Pájaro en polea|posterior|hombro|espalda|poleas|1||Inclina el tronco con la espalda recta y coge el agarre de la polea baja.;Abre el brazo hacia el lado hasta la altura del hombro.;Vuelve despacio y cambia de lado.
0023|Pájaro tumbado con mancuernas|posterior|hombro|espalda|mancuernas,banco|1||Túmbate boca abajo en el banco con una mancuerna en cada mano.;Abre los brazos hasta la altura de los hombros.;Baja con control.
0020|Apertura posterior con banda|posterior|hombro|espalda|bandas|1||Fija la banda delante de ti y cógela con el brazo estirado.;Lleva el brazo hacia atrás sin girar el tronco.;Vuelve frenando la banda.
0025|Remo sentado en polea|traccion_h|espalda|biceps|poleas|1||Siéntate con la espalda recta y las rodillas algo dobladas.;Lleva el agarre al abdomen juntando los omóplatos.;Estira los brazos sin encorvarte.
0024|Remo con mancuerna a una mano|traccion_h|espalda|biceps,hombro|mancuernas,banco|1||Apoya una mano y una rodilla en el banco.;Sube la mancuerna llevando el codo hacia atrás.;Baja hasta estirar el brazo.
0026|Remo con barra, agarre supino|traccion_h|espalda|biceps|barra|1|lumbar|Inclina el tronco con la espalda recta y las palmas hacia delante.;Lleva la barra al abdomen.;Baja sin perder la postura.
0029|Remo en T|traccion_h|espalda|biceps|maquinas|2|lumbar|Coloca los pies a los lados e inclina el tronco con la espalda recta.;Tira del agarre hacia el pecho.;Baja con control.
0086|Remo invertido en barra|traccion_h|espalda|biceps,core|barra|1||Coloca la barra en un soporte firme y cuélgate debajo con los talones en el suelo.;Sube el pecho hacia la barra con el cuerpo recto.;Baja despacio.
0093|Jalón al pecho, agarre supino|traccion_v|espalda|biceps|poleas|1||Siéntate y coge la barra con las palmas hacia ti.;Baja la barra hasta la parte alta del pecho.;Sube despacio hasta estirar los brazos.
0096|Jalón al pecho con agarre en V|traccion_v|espalda|biceps|poleas|1||Siéntate y coge el agarre con las palmas enfrentadas.;Tira hacia el pecho bajando los hombros.;Vuelve arriba con control.
0087|Dominadas|traccion_v|espalda|biceps|barra_dominadas|2|hombro|Cuélgate con las manos algo más abiertas que los hombros.;Sube hasta pasar la barbilla de la barra.;Baja hasta estirar los brazos.
0090|Dominadas con agarre estrecho|traccion_v|espalda|biceps|barra_dominadas|2|hombro|Cuélgate con las manos juntas.;Sube llevando los codos hacia abajo.;Baja sin balancearte.
0122|Sentadilla con barra|rodilla|cuadriceps|gluteo,core|barra|1|rodilla,lumbar|Apoya la barra en la parte alta de la espalda.;Baja doblando cadera y rodillas con la espalda recta.;Empuja el suelo hasta ponerte de pie.
0127|Prensa de piernas|rodilla|cuadriceps|gluteo|maquinas|1||Coloca los pies a la anchura de los hombros.;Baja la plataforma sin despegar la cadera del respaldo.;Empuja sin bloquear las rodillas.
0130|Sentadilla con mancuernas|rodilla|cuadriceps|gluteo|mancuernas|1|rodilla|Sujeta una mancuerna en cada mano a los lados.;Baja como si te sentaras en una silla.;Sube empujando con todo el pie.
0155|Sentadilla con banda|rodilla|cuadriceps|gluteo|bandas|1|rodilla|Pisa la banda y sujeta los extremos a la altura de los hombros.;Baja con el pecho alto.;Sube venciendo la banda.
0115|Zancada con mancuernas|rodilla|cuadriceps|gluteo|mancuernas|1|rodilla|Da un paso largo al frente.;Baja hasta que la rodilla de atrás casi toque el suelo.;Empuja con el pie de delante para volver.
0138|Sentadilla frontal con barra|rodilla|cuadriceps|gluteo,core|barra|3|rodilla,codo_muneca|Apoya la barra en la parte delantera de los hombros.;Baja con los codos altos y el tronco recto.;Sube sin dejar caer los codos.
0123|Sentadilla hack en máquina|rodilla|cuadriceps|gluteo|maquinas|2|rodilla|Apoya la espalda y los hombros en la máquina.;Baja con control doblando las rodillas.;Empuja hasta casi estirar las piernas.
0147|Sentadilla búlgara con barra|rodilla|cuadriceps|gluteo|barra,banco|3|rodilla|Apoya un pie atrás en el banco y la barra en la espalda.;Baja doblando la pierna de delante.;Sube y cambia de pierna al acabar la serie.
0137|Subida al banco con mancuernas|rodilla|cuadriceps|gluteo|mancuernas,banco|1|rodilla|Pon un pie entero sobre el banco.;Sube empujando con esa pierna.;Baja despacio y cambia de pierna.
0142|Extensión de piernas|cuadriceps_ais|cuadriceps||maquinas|1|rodilla|Ajusta el rodillo por encima de los tobillos.;Estira las piernas hasta arriba.;Baja despacio.
0118|Peso muerto rumano|cadera|isquios|gluteo,espalda|barra|1|lumbar|Sujeta la barra pegada a los muslos.;Lleva la cadera hacia atrás con la espalda recta y las rodillas algo dobladas.;Sube apretando los glúteos.
0099|Peso muerto con barra|cadera|gluteo|isquios,espalda,cuadriceps|barra|1|lumbar|Coloca la barra sobre la mitad del pie y agárrala con la espalda recta.;Empuja el suelo y sube la barra pegada al cuerpo.;Bájala por el mismo camino.
0107|Peso muerto con mancuernas|cadera|isquios|gluteo,espalda|mancuernas|1|lumbar|Sujeta las mancuernas delante de los muslos.;Baja llevando la cadera hacia atrás con la espalda recta.;Sube apretando los glúteos.
0103|Extensión lumbar en banco|cadera|gluteo|isquios,espalda|maquinas|1|lumbar|Apoya la cadera en el borde y fija los talones.;Baja el tronco con la espalda recta.;Sube hasta quedar en línea con las piernas.
0112|Patada de glúteo en polea|cadera|gluteo|isquios|poleas|1||Engancha la polea baja al tobillo y apóyate delante.;Lleva la pierna hacia atrás sin arquear la espalda.;Vuelve despacio y cambia de pierna.
0109|Puente de glúteos|cadera|gluteo|isquios,core||1||Túmbate boca arriba con las rodillas dobladas.;Sube la cadera hasta alinear hombros y rodillas.;Aprieta un segundo y baja.
0111|Flexión de pierna de pie|femoral|isquios|gluteo||1||Apóyate en una pared con las manos.;Lleva el talón hacia el glúteo.;Baja despacio y cambia de pierna.
0119|Curl femoral sentado|femoral|isquios||maquinas|1||Ajusta el rodillo por detrás de los tobillos.;Dobla las rodillas llevando los talones hacia abajo.;Vuelve frenando el peso.
0211|Curl de bíceps con barra|biceps|biceps||barra|1|codo_muneca|De pie, coge la barra con las palmas hacia delante.;Sube doblando los codos sin moverlos del costado.;Baja despacio.
0224|Curl de bíceps con mancuernas|biceps|biceps||mancuernas|1||De pie, deja las mancuernas a los lados.;Sube girando las palmas hacia ti.;Baja con control.
0227|Curl martillo|biceps|biceps||mancuernas|1||Sujeta las mancuernas con las palmas enfrentadas.;Sube sin mover los codos.;Baja despacio.
0212|Curl de bíceps en polea|biceps|biceps||poleas|1||Coge la barra de la polea baja con las palmas hacia arriba.;Sube hasta el pecho sin mover los codos.;Baja frenando el cable.
0214|Curl inclinado alterno|biceps|biceps||mancuernas,banco|2|hombro|Siéntate en el banco inclinado con los brazos colgando.;Sube una mancuerna cada vez.;Baja hasta estirar el brazo.
0261|Curl con banda alterno|biceps|biceps||bandas|1||Pisa la banda y coge un extremo con cada mano.;Sube un brazo mientras baja el otro.;Mantén los codos pegados al cuerpo.
0205|Extensión de tríceps en polea|triceps|triceps||poleas|1||Coge la barra con los codos pegados al cuerpo.;Empuja hacia abajo hasta estirar los brazos.;Sube hasta la altura del pecho.
0206|Extensión de tríceps con cuerda|triceps|triceps||poleas|1||Coge la cuerda con las palmas enfrentadas.;Baja separando un poco las manos al final.;Sube con control.
0194|Extensión por encima de la cabeza|triceps|triceps||mancuernas,banco|1|hombro,codo_muneca|Sujeta una mancuerna con las dos manos sobre la cabeza.;Bájala por detrás doblando los codos.;Estira los brazos hacia arriba.
0181|Extensión de tríceps tumbado|triceps|triceps||mancuernas,banco|1|codo_muneca|Túmbate con las mancuernas sobre el pecho.;Dobla los codos sin mover los hombros.;Estira los brazos.
0183|Press francés con barra|triceps|triceps||barra,banco|2|codo_muneca|Túmbate con la barra sobre el pecho.;Baja la barra hacia la frente doblando los codos.;Estira los brazos sin abrir los codos.
0188|Flexiones con manos juntas|triceps|triceps|pecho,hombro||1|codo_muneca|Coloca las manos juntas bajo el pecho.;Baja con los codos cerca del cuerpo.;Empuja hasta estirar los brazos.
0162|Fondos en banco|triceps|triceps|pecho,hombro|banco|1|hombro,codo_muneca|Apoya las manos en el banco y estira las piernas.;Baja doblando los codos hacia atrás.;Empuja hasta estirar los brazos.
0282|Elevación de talones en máquina|gemelo|gemelo||maquinas|1||Apoya la punta de los pies en el escalón.;Sube los talones todo lo que puedas.;Baja hasta notar el gemelo estirado.
0279|Elevación de talones sentado|gemelo|gemelo||maquinas|1||Coloca las rodillas bajo el soporte.;Sube los talones y aguanta un segundo.;Baja despacio.
0281|Elevación de talones con barra|gemelo|gemelo||barra|1||Apoya la barra en la espalda y las puntas en un disco.;Sube los talones sin doblar las rodillas.;Baja con control.
0276|Elevación de talón con mancuerna|gemelo|gemelo||mancuernas,banco|1||Siéntate con la mancuerna sobre el muslo y la punta en un escalón.;Sube el talón.;Baja despacio y cambia de pierna.
0274|Elevación de talones con banda|gemelo|gemelo||bandas|1||Pisa la banda y sujétala a la altura de los hombros.;Sube los talones.;Baja frenando la banda.
0113|Plancha lateral|core|core|||1|hombro|Apoya el antebrazo bajo el hombro.;Sube la cadera hasta alinear el cuerpo.;Aguanta respirando y cambia de lado.
0287|Elevación de cadera con rodillas dobladas|core|core|||1|lumbar|Túmbate boca arriba con las rodillas dobladas.;Lleva las rodillas hacia el pecho y despega la cadera.;Baja despacio.
0289|Encogimiento cruzado|core|core|||1|lumbar|Túmbate con una mano detrás de la cabeza.;Lleva el codo hacia la rodilla contraria.;Baja y cambia de lado.
0284|Bicicleta en el suelo|core|core|||1|lumbar|Túmbate con las manos detrás de la cabeza.;Acerca cada codo a la rodilla contraria alternando.;Muévete despacio y sin tirar del cuello.
0288|Encogimiento en polea sentado|core|core||poleas|1|lumbar|Siéntate de espaldas a la polea y sujeta el agarre junto a la cabeza.;Encoge el tronco hacia las rodillas.;Sube despacio.
0286|Rueda con barra de rodillas|core|core|espalda|barra|3|lumbar,hombro|Arrodíllate con las manos en una barra con discos redondos.;Rueda hacia delante sin arquear la espalda.;Vuelve tirando con el abdomen.
"""

AISLADOS = {"pecho_ais", "cuadriceps_ais", "lateral", "posterior", "femoral", "biceps", "triceps", "gemelo", "core"}

CON_CARGA = {"barra", "mancuernas", "poleas", "maquinas"}


def lista(texto: str, sep: str = ",") -> list[str]:
    return [t.strip() for t in texto.split(sep) if t.strip()]


def recortar(svgs: list[str]) -> list[str]:
    """Quita el margen vacío con el mismo encuadre en las dos posturas, para que no salten al alternar."""
    xs, ys = [], []
    for svg in svgs:
        for etiqueta in re.findall(r"<path[^>]*>", svg):
            if 'fill="#ffffff"' in etiqueta.lower():
                continue
            trazo = re.search(r' d="([^"]*)"', etiqueta)[1]
            if raros := set(re.findall(r"[A-Za-z]", trazo)) - set("MLCZ"):
                raise ValueError(f"Comando SVG sin soporte: {raros}")
            n = [float(v) for v in re.findall(r"-?\d+\.?\d*", trazo)]
            xs += n[::2]
            ys += n[1::2]
    x, y = min(xs) - 4, min(ys) - 4
    ancho, alto = max(xs) + 4 - x, max(ys) + 4 - y
    caja = f'width="{ancho:.0f}" height="{alto:.0f}" viewBox="{x:.1f} {y:.1f} {ancho:.1f} {alto:.1f}"'
    return [re.sub(r'width="[^"]*" height="[^"]*" viewBox="[^"]*"', caja, svg, count=1) for svg in svgs]


def main(kinase: Path) -> None:
    destino = RAIZ / "app" / "assets" / "ejercicios"
    destino.mkdir(parents=True, exist_ok=True)
    catalogo = []
    for fila in FILAS.strip().splitlines():
        id_, nombre, patron, musculo, sec, material, nivel, evitar, pasos = fila.split("|")
        origen = kinase / "data" / id_
        poses = [(origen / f"{pose}.svg").read_text(encoding="utf-8") for pose in ("relaxation", "tension")]
        for n, svg in enumerate(recortar(poses)):
            (destino / f"{id_}_{n}.svg").write_text(svg, encoding="utf-8")
        catalogo.append(
            {
                "id": id_,
                "nombre": nombre,
                "patron": patron,
                "musculo": musculo,
                "secundarios": lista(sec),
                "material": lista(material),
                "nivel": int(nivel),
                "evitar": lista(evitar),
                "compuesto": patron not in AISLADOS,
                "por_tiempo": id_ == "0113",
                # El remo invertido usa la barra como apoyo: el peso es el del cuerpo.
                "con_carga": id_ != "0086" and bool(CON_CARGA & set(lista(material))),
                "pasos": lista(pasos, ";"),
            }
        )
    for carpeta in (RAIZ / "backend" / "app" / "datos", RAIZ / "app" / "assets" / "datos"):
        (carpeta / "ejercicios.json").write_text(json.dumps(catalogo, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(catalogo)} ejercicios")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
