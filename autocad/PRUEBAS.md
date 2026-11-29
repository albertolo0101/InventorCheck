# Pruebas de `Comparar_Dibujos` en AutoCAD

`Comparar_Dibujos.lsp` y `Diagnostico_Huella.lsp` se escribieron **sin AutoCAD
delante**. Ninguna línea se ha ejecutado todavía. Esta receta sirve para
fabricar a mano una tanda de dibujos cuyo origen se conoce, pasarles la
herramienta y anotar qué indicio sobrevive a cada truco.

Todo lo que dice «se espera» en esta página es una **HIPÓTESIS**. Cuando
el resultado real la contradiga, se corrige el código **y** esta página.

Tiempo estimado: una hora y media, contando la media hora de dibujo del
original.

---

## 0. Antes de nada: diagnóstico

1. AutoCAD 2025 en Windows. Anote el idioma de la interfaz: ______
2. Compruebe que `SDI` vale `0` (escriba `SDI` en la línea de comandos).
3. `APPLOAD` → cargue `autocad/Diagnostico_Huella.lsp` y
   `autocad/Comparar_Dibujos.lsp`. Deben salir los mensajes «cargado» de
   los dos, sin errores.
   - [ ] Cargan sin error
4. Dibujo nuevo con `acadiso.dwt`, dibuje tres líneas y un círculo,
   guárdelo como `C:\PruebaCopias\diag.dwg` y ejecute **`DIAGHUELLA`**.
   Pulse F2 para ver toda la salida y cópiela a un archivo de texto.

   | Comprobación | Esperado (hipótesis) | Real |
   |---|---|---|
   | `FINGERPRINTGUID` tiene valor `{…}` | sí | ☐ |
   | `VERSIONGUID` tiene valor | sí | ☐ |
   | `getvar` y `vla-getvariable` coinciden en todas (no sale `DISTINTO`) | sí | ☐ |
   | `LASTSAVEDBY` | `nil` (no es variable; el dato está en `SummaryInfo.LastSavedBy`) | ☐ |
   | La fecha de `DATE` convertida coincide con su reloj (hora local) | sí — confirma que la fracción juliana cuenta desde medianoche | ☐ |
   | `TDCREATE` convertida = hora a la que creó el dibujo | sí | ☐ |
   | `TDINDWG` en minutos ≈ el tiempo que lleva abierto | sí | ☐ |
   | Primeros handles salen en el orden en que dibujó (líneas, luego círculo) | sí | ☐ |
   | `SummaryInfo.Author` / `LastSavedBy` legibles | sí | ☐ |

5. Vuelva a ejecutar `DIAGHUELLA` dos minutos después: `TDINDWG` debe haber
   crecido; `VERSIONGUID` no debe cambiar hasta que guarde.
   - [ ] `TDINDWG` crece
   - [ ] `VERSIONGUID` cambia al guardar con cambios, y no antes
6. Abra otro dibujo cualquiera (que **no** sea copia de `diag.dwg`), cierre
   ese otro, quédese en `diag.dwg` y ejecute **`DIAGHUELLAEXT`** eligiendo
   el otro archivo. Es la prueba de la duda de diseño:

   | Vía | Pregunta | Esperado (hipótesis) | Real |
   |---|---|---|---|
   | 1 · abrir | ¿Abre en solo lectura sin diálogos? | sí | ☐ |
   | 1 · abrir | ¿El FINGERPRINTGUID leído es **distinto** del activo? | sí (si sale «ATENCION», la vía 1 no sirve) | ☐ |
   | 1 · abrir | ¿Se cierra sin guardar y vuelve al dibujo activo? | sí | ☐ |
   | 1 · abrir | ¿El documento abierto pasa a ser el activo mientras tanto? | no se sabe | ______ |
   | 2 · DBX | ¿Qué ProgID funciona? | `ObjectDBX.AxDbDocument.25` | ______ |
   | 2 · DBX | `GetVariable disponible` | `nil` | ☐ |
   | 2 · DBX | ¿Lee SummaryInfo y entidades? | sí | ☐ |
   | 3 · consola | ¿Encuentra `accoreconsole.exe`? | sí, junto a `acad.exe` | ☐ |

Si la vía 1 falla, ponga `(setq cdib:METODO "DBX")` en el bloque OPCIONES
de `Comparar_Dibujos.lsp`, vuelva a cargarlo y haga el resto de pruebas
así, anotándolo.

---

## 1. Fabricar la tanda

Trabaje en `C:\PruebaCopias\`. Use **la misma cuenta de Windows** para
todo, salvo donde se diga. Apunte la hora de cada paso.

Los comandos se nombran en español. Si duda del nombre local, escriba el
inglés con guion bajo, que vale en cualquier idioma: `_PLINE`, `_CIRCLE`,
`_ARC`, `_LINE`, `_SAVEAS`, `_PASTEORIG`, `_MOVE`, `_ROTATE`, `_SCALE`,
`_WBLOCK`, `_DWGPROPS`, `_RENAME`.

### El original

**`A_original.dwg`** — Dibujo nuevo con `acadiso.dwt`. Dibuje durante al
menos **20 minutos** (el tiempo de edición importa) una pieza parecida a un
ejercicio de clase:

- un contorno de unos 100 × 60 con `POLILINEA`, con dos chaflanes;
- 4 agujeros con `CIRCULO` (2 de R5, 2 de R8) y un arco de R20;
- una ranura con `LINEA` y `ARCO`;
- 8–10 cotas lineales, 2 radiales y 1 angular;
- capas con nombres propios: `contorno_mio`, `ejes_bis`, `cotas2`;
- un texto con su nombre y un bloque propio (`tornillo_x`) insertado 2 veces;
- en `DWGPROPS`, Autor = «Prueba A».

Guarde. Ejecute `DIAGHUELLA` y guarde la salida como `A_original.txt`.

### Las copias (cada una sale de `A_original.dwg`)

| Archivo | Cómo se hace |
|---|---|
| `B1_renombrado.dwg` | En el Explorador de Windows: copiar `A_original.dwg` y renombrar la copia. Sin abrirla |
| `B2_guardarcomo.dwg` | Abrir A → `GUARDARCOMO` con este nombre. Cerrar sin tocar nada más |
| `B3_pegado.dwg` | Abrir A → seleccionar todo → `Ctrl+C` → dibujo nuevo con `acadiso.dwt` → `_PASTEORIG` (pegar en las coordenadas originales) → guardar. Todo en menos de 2 minutos |
| `B4_movido_girado.dwg` | `GUARDARCOMO` desde A → `DESPLAZA` todo 500,300 → `GIRA` todo 37° → guardar |
| `B5_escalado.dwg` | `GUARDARCOMO` desde A → `ESCALA` todo ×2 → guardar |
| `B6_capas_colores.dwg` | `GUARDARCOMO` desde A → renombrar las tres capas propias (`capa1`, `capa2`, `capa3`) y cambiar todos los colores → guardar |
| `B7_redibujado.dwg` | `GUARDARCOMO` desde A → borrar los 4 agujeros y la ranura y redibujarlos en el mismo sitio → guardar |
| `B8_wblock_objetos.dwg` | Abrir A → `_WBLOCK` → «Objetos» → seleccionar todo → este archivo |
| `B9_wblock_dibujo.dwg` | Abrir A → `_WBLOCK` → «Dibujo completo» → este archivo |
| `B10_dxf.dwg` | Abrir A → `GUARDARCOMO` tipo DXF (`B10.dxf`) → cerrar → abrir `B10.dxf` → `GUARDARCOMO` DWG con este nombre |
| `B11_otra_cuenta.dwg` | Como B2, pero con otra cuenta de Windows (o en otro PC): `GUARDARCOMO` y guardar |

### Los independientes (no salen de A)

| Archivo | Cómo se hace |
|---|---|
| `I1_independiente.dwg` | Otra persona (o usted, sin mirar A) dibuja **la misma pieza** desde `acadiso.dwt`, en el orden que le salga, con capas a su gusto |
| `I2_independiente.dwg` | Igual que I1, otra vez, empezando por las cotas y acabando por el contorno |
| `I3_mismo_orden.dwg` | Desde `acadiso.dwt`, dibuje la pieza **en el mismo orden que A** a propósito, pero a mano (es el peor caso para los handles: mismo contador de partida, mismo orden) |

### Con archivo base (segunda pasada)

| Archivo | Cómo se hace |
|---|---|
| `P_base.dwg` | Dibujo nuevo con marco, cajetín, capas de la asignatura y un texto «PRÁCTICA 3». Es el «archivo de partida» del docente |
| `P1_alumno.dwg` | Abrir `P_base.dwg`, `GUARDARCOMO`, dibujar la pieza encima (10 min) |
| `P2_alumno.dwg` | Igual, otra persona o en otro orden |
| `P3_copia_de_P1.dwg` | Copia de `P1_alumno.dwg` con `GUARDARCOMO` y un par de cambios |
| `P4_sin_tocar.dwg` | Copia de `P_base.dwg` sin cambios (entrega en blanco) |

**Antes de comparar**, anote la fecha de modificación de todos los archivos:
`dir C:\PruebaCopias /T:W > antes.txt`.

---

## 2. Correr la comparación

1. Desde un dibujo en blanco: `COMPARARDIBUJOS` → «No» al archivo base →
   `Carpeta` → `C:\PruebaCopias` (sin los `P*`: póngalos en una subcarpeta
   `con_base\` y ponga `cdib:INCLUIR_SUBCARPETAS` a `nil`, o muévalos fuera).
2. Segunda pasada: `COMPARARDIBUJOS` → «Si» → `P_base.dwg` → carpeta
   `con_base\`.
3. Después: `dir C:\PruebaCopias /T:W > despues.txt` y compare con
   `antes.txt`. **Ninguna fecha debe cambiar.**

---

## 3. Qué se espera que sobreviva (HIPÓTESIS)

Pareja siempre contra `A_original.dwg`. **Sí** = el indicio coincide;
**No** = no coincide; **?** = no se sabe, es lo que se quiere averiguar.

«Handles» = entidades con el mismo handle + tipo + medida. «Medidas» =
longitudes, radios y cotas sin posición. «Proporc.» = las medidas entre su
mediana. «Nombres» = capas, estilos y bloques propios.

| Truco | FINGERPRINT GUID | VERSION GUID | TDCREATE | Handles | Secuencia | Medidas | Proporc. | Nombres | Autor | Anomalía TDINDWG | Puntuación esperada |
|---|---|---|---|---|---|---|---|---|---|---|---|
| B1 renombrar | Sí | Sí | Sí | Sí (100 %) | Sí | Sí | Sí | Sí | Sí | No | 100 |
| B2 Guardar como | Sí | ? (creemos que cambia) | Sí | Sí | Sí | Sí | Sí | Sí | Sí | No | 100 |
| B3 copiar y pegar | No | No | No | ? (mismo contador de plantilla: puede coincidir una parte) | ? (según el orden de pegado) | Sí | Sí | Sí (las capas viajan con lo pegado) | No | **Sí** | 30–60 |
| B4 mover y girar | Sí | No | Sí | Sí (la medida no depende de posición ni giro) | Sí | Sí | Sí | Sí | Sí | No | 100 |
| B5 escalar ×2 | Sí | No | Sí | No (cambia la medida de la clave) | Sí | No | Sí | Sí | Sí | No | 100 (por el GUID) |
| B6 capas y colores | Sí | No | Sí | Sí | Sí | Sí | Sí | No | Sí | No | 100 |
| B7 borrar y redibujar | Sí | No | Sí | Parcial (lo no borrado) | No | Sí | Sí | Sí | Sí | No | 100 |
| B8 WBLOCK objetos | No | No | No | No (handles nuevos) | ? | Sí | Sí | Sí | No | **Sí** | 30–60 |
| B9 WBLOCK dibujo completo | ? | No | ? | ? (puede conservarlos) | ? | Sí | Sí | Sí | ? | ? | ? |
| B10 DXF ida y vuelta | Sí ($FINGERPRINTGUID está en el DXF) | ? | Sí | Sí (los handles van en el DXF) | Sí | Sí | Sí | Sí | Sí | No | 100 |
| B11 otra cuenta | Sí | No | Sí | Sí | Sí | Sí | Sí | Sí | Sí | No | 100 («Guardado por» distinto) |
| I1 independiente | No | No | No | No (alguna suelta como mucho) | No | Sí (parcial) | Sí (parcial) | No | No | No | 5–25 |
| I2 independiente, otro orden | No | No | No | No | No | Sí (parcial) | Sí (parcial) | No | No | No | 5–25 |
| I3 independiente, mismo orden | No | No | No | ? (peor caso) | ? | Sí | Sí | No | No | No | < 45 |

Con archivo base (`P*`):

| Pareja | Se espera | Real |
|---|---|---|
| P1 – P2 | GUID y TDCREATE iguales **no puntúan** (son del base); handles del base descontados; < 45 | ☐ |
| P1 – P3 | Handles propios de P1 coinciden → ámbar o rojo, aunque el GUID no cuente | ☐ |
| P4 | Anomalía «es el archivo base sin modificar» y «ninguna entidad propia» | ☐ |
| Sección 3 del informe | El GUID compartido aparece marcado «(el del archivo base)» | ☐ |

---

## 4. Resultados reales

Rellene una fila por pareja con lo que dice el informe (sección 2).
Marque con ✗ cada casilla que contradiga la tabla anterior.

| Pareja | Puntuación | FP | VG | TDCREATE | Handles (%) | Secuencia | Medidas (%) | Proporc. (%) | Nombres (%) | Autor | Anomalía | ¿Como se esperaba? |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A – B1 | | | | | | | | | | | | ☐ |
| A – B2 | | | | | | | | | | | | ☐ |
| A – B3 | | | | | | | | | | | | ☐ |
| A – B4 | | | | | | | | | | | | ☐ |
| A – B5 | | | | | | | | | | | | ☐ |
| A – B6 | | | | | | | | | | | | ☐ |
| A – B7 | | | | | | | | | | | | ☐ |
| A – B8 | | | | | | | | | | | | ☐ |
| A – B9 | | | | | | | | | | | | ☐ |
| A – B10 | | | | | | | | | | | | ☐ |
| A – B11 | | | | | | | | | | | | ☐ |
| A – I1 | | | | | | | | | | | | ☐ |
| A – I2 | | | | | | | | | | | | ☐ |
| A – I3 | | | | | | | | | | | | ☐ |
| I1 – I2 | | | | | | | | | | | | ☐ |

---

## 5. Comprobaciones de la herramienta

| Comprobación | Real |
|---|---|
| Ninguna fecha de modificación cambió (`antes.txt` = `despues.txt`) | ☐ |
| Al terminar no queda ningún dibujo de la tanda abierto | ☐ |
| No salió ningún diálogo durante la tanda (si salió, anote cuál: ______) | ☐ |
| El informe HTML se abrió solo y los acentos se ven bien | ☐ |
| El CSV se abre en Excel con doble clic, en columnas y con acentos | ☐ |
| Pulsar `Esc` a mitad de tanda no deja dibujos abiertos ni `PROXYNOTICE` cambiado | ☐ |
| Tiempo total para los 15 dibujos: ______ s (≈ ______ s por dibujo) | |
| Con `cdib:METODO "DBX"`: la columna Lectura dice «dbx + consola» y salen GUID y fechas | ☐ |
| Con `cdib:METODO "DBX"`: tiempo total ______ s | |
| Con `SDI` = 1: avisa y lee por DBX sin cerrar el dibujo activo | ☐ |
| Un archivo dañado o que no es DWG en la carpeta: sale con ERROR y el resto sigue | ☐ |
| Un dibujo de la tanda ya abierto en el editor: se lee y **no** se cierra | ☐ |
| En AutoCAD en inglés (si hay uno a mano): mismo resultado | ☐ |

---

## 6. Al terminar

- Corrija pesos, umbrales o claves en el bloque OPCIONES según lo que haya
  salido, y anote aquí el porqué.
- Pase la tabla de la sección 3 a «confirmado» casilla por casilla.
- **No suba los `.dwg`, `.dxf` ni los informes al repositorio** (`.gitignore`
  ya los deja fuera).

Notas de la prueba:

```
Fecha:
Máquina / versión de AutoCAD:
Vía de lectura usada:
Observaciones:
```
