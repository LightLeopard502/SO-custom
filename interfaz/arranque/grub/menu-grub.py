#!/usr/bin/env python3
"""Deja el menú de arranque (grub.cfg) con nombres claros, en español:

    Aurora                  (antes «Kubuntu GNU/Linux»)
    Windows                 (antes «Windows Boot Manager (on /dev/sda1)»)
    Opciones avanzadas      (modo seguro, núcleos anteriores y ahora también las pruebas de memoria)
    Ajustes de la BIOS      (antes «UEFI Firmware Settings»)

Solo cambia los NOMBRES y el orden en pantalla: lo que hace cada entrada (cómo arranca Windows,
Aurora...) se queda exactamente igual. Si algo saliera raro, se queda el menú original.

    menu-grub.py ENTRADA SALIDA
"""
import re
import sys

CABECERA = re.compile(r"^(menuentry|submenu)\s+(['\"])(.*?)\2(.*)$")


def bloques(lineas):
    """Corta grub.cfg en trozos: texto suelto y entradas de primer nivel (con sus llaves)."""
    i, trozos = 0, []
    while i < len(lineas):
        ln = lineas[i]
        if CABECERA.match(ln):
            nivel, j = 0, i
            while j < len(lineas):
                nivel += lineas[j].count("{") - lineas[j].count("}")
                if nivel <= 0 and "{" in "".join(lineas[i:j + 1]):
                    break
                j += 1
            trozos.append(("entrada", lineas[i:j + 1]))
            i = j + 1
        else:
            trozos.append(("texto", [ln]))
            i += 1
    return trozos


def titulo(entrada):
    return CABECERA.match(entrada[0]).group(3)


def renombrar(entrada, nuevo, clase=None):
    m = CABECERA.match(entrada[0])
    tipo, comilla, viejo, resto = m.groups()
    nuevo = nuevo.replace("'", "")
    if clase and f"--class {clase}" not in resto:
        resto = f" --class {clase}{resto}"
    return [f"{tipo} '{nuevo}'{resto}"] + entrada[1:]


def con_clase(entrada, clase):
    return f"--class {clase}" in entrada[0]


def procesar(texto):
    lineas = texto.split("\n")
    trozos = bloques(lineas)
    entradas = [t for t in trozos if t[0] == "entrada"]
    nombre_viejo = None
    linux_hecho = False
    memorias = []
    for k, (tipo, ent) in enumerate(trozos):
        if tipo != "entrada":
            continue
        tit = titulo(ent)
        cab = ent[0]
        if cab.startswith("menuentry") and not linux_hecho and ("gnulinux-simple" in cab or con_clase(ent, "gnu-linux")):
            nombre_viejo = tit
            trozos[k] = (tipo, renombrar(ent, "Aurora", "aurora"))
            linux_hecho = True
        elif cab.startswith("submenu") and "gnulinux-advanced" in cab:
            nuevo = renombrar(ent, "Opciones avanzadas", "avanzadas")
            # dentro: «Kubuntu GNU/Linux, with Linux 6.17» -> «Aurora, con Linux 6.17»
            interior = []
            for ln in nuevo[1:]:
                m = CABECERA.match(ln.lstrip())
                if m and nombre_viejo:
                    sangria = ln[:len(ln) - len(ln.lstrip())]
                    t2 = m.group(3).replace(nombre_viejo, "Aurora").replace(", with Linux", ", con Linux")
                    t2 = t2.replace("(recovery mode)", "(modo de recuperación)")
                    clase = "recuperacion" if "recovery" in ln or "recuperación" in t2 else None
                    ln = sangria + renombrar([ln.lstrip()], t2, clase)[0]
                interior.append(ln)
            trozos[k] = (tipo, [nuevo[0]] + interior)
        elif cab.startswith("menuentry") and ("memtest" in cab.lower() or "memory test" in tit.lower()):
            serie = "serial" in tit.lower()
            memorias.append(renombrar(ent, "Prueba de memoria" + (" (consola serie)" if serie else ""), "memtest"))
            trozos[k] = ("quitado", [])
        elif cab.startswith("menuentry") and con_clase(ent, "windows"):
            ventanas = [e for t, e in entradas if t == "entrada" and con_clase(e, "windows")]
            if len(ventanas) == 1:
                trozos[k] = (tipo, renombrar(ent, "Windows"))
            else:      # varios Windows: se deja el disco para distinguirlos
                trozos[k] = (tipo, renombrar(ent, re.sub(r"^Windows Boot Manager", "Windows", tit)))
        elif cab.startswith("menuentry") and ("uefi-firmware" in cab or "UEFI Firmware Settings" in tit):
            trozos[k] = (tipo, renombrar(ent, "Ajustes de la BIOS", "bios"))

    # las pruebas de memoria pasan a «Opciones avanzadas» (si no hay ese submenú, se quedan donde estaban)
    if memorias:
        sub = next((k for k, (t, e) in enumerate(trozos) if t == "entrada" and e[0].startswith("submenu")
                    and "gnulinux-advanced" in e[0]), None)
        if sub is None:
            vuelta, mem = [], iter(memorias)
            for t, e in trozos:
                vuelta.append((("entrada", next(mem)) if t == "quitado" else (t, e)))
            trozos = vuelta
        else:
            t, e = trozos[sub]
            cierre = len(e) - 1
            while cierre > 0 and e[cierre].strip() != "}":
                cierre -= 1
            extra = []
            for m in memorias:
                extra += ["\t" + ln for ln in m]
            trozos[sub] = (t, e[:cierre] + extra + e[cierre:])
    # orden en pantalla: Aurora, Windows, Opciones avanzadas, BIOS (Windows sube encima del submenú)
    sub = next((k for k, (t, e) in enumerate(trozos) if t == "entrada" and e[0].startswith("submenu")
                and "gnulinux-advanced" in e[0]), None)
    if sub is not None:
        ventanas = [k for k, (t, e) in enumerate(trozos) if k > sub and t == "entrada" and con_clase(e, "windows")]
        if ventanas:
            movidas = [trozos[k] for k in ventanas]
            trozos = [x for k, x in enumerate(trozos) if k not in ventanas]
            trozos = trozos[:sub] + movidas + trozos[sub:]
    salida = []
    for t, e in trozos:
        if t != "quitado":
            salida += e
    # «UEFI Firmware Settings» va dentro de un «if», no en el primer nivel
    for i, ln in enumerate(salida):
        m = CABECERA.match(ln.lstrip())
        if m and m.group(1) == "menuentry" and ("'uefi-firmware'" in ln or m.group(3) == "UEFI Firmware Settings"):
            sangria = ln[:len(ln) - len(ln.lstrip())]
            salida[i] = sangria + renombrar([ln.lstrip()], "Ajustes de la BIOS", "bios")[0]
    return "\n".join(salida)


def main():
    entrada, salida = sys.argv[1], sys.argv[2]
    with open(entrada, encoding="utf-8", errors="surrogateescape") as f:
        texto = f.read()
    nuevo = procesar(texto)
    with open(salida, "w", encoding="utf-8", errors="surrogateescape") as f:
        f.write(nuevo)


if __name__ == "__main__":
    main()
