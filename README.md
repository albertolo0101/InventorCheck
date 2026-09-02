# InventorCheck

Caja de herramientas compartida de **reglas iLogic para corregir trabajos de
Autodesk Inventor**.

Cada herramienta es un único archivo `.iLogicVb` autónomo. Se instala una vez
como *regla externa*, se ejecuta sobre la entrega de un alumno (o sobre una
carpeta entera) y devuelve un informe. No hay complemento que instalar, nada que
compilar y ninguna licencia adicional.

El repositorio está pensado para crecer: profesores y auxiliares añaden las
comprobaciones que acaban haciendo a mano. Vea [Añadir una herramienta](#añadir-una-herramienta).

---

## Herramientas

| Regla | Se ejecuta sobre | Qué responde |
|---|---|---|
| [`Revisar_Carpeta`](rules/Revisar_Carpeta.iLogicVb) | una **carpeta** | Pasa las tres higienes sobre toda la clase y deja un informe y un CSV |
| [`Higiene_Pieza`](rules/Higiene_Pieza.iLogicVb) | `.ipt` | ¿Está la pieza bien hecha? Bocetos, operaciones, material, unidades, parámetros |
| [`Higiene_Dibujo`](rules/Higiene_Dibujo.iLogicVb) | `.idw` `.dwg` | ¿Cumple el plano la norma de clase? Diedro, formato, vistas, cotas sobrescritas |
| [`Higiene_Ensamblaje`](rules/Higiene_Ensamblaje.iLogicVb) | `.iam` | ¿Está el conjunto realmente montado? Fijaciones, grados de libertad, restricciones |
| [`Comparar_Documentos`](rules/Comparar_Documentos.iLogicVb) | `.ipt` `.iam` | ¿Qué entregas de esta tanda parecen copias entre sí? |
| [`Verificar_Restricciones_Completas`](rules/Verificar_Restricciones_Completas.iLogicVb) | `.ipt` `.iam` | ¿Qué bocetos no están totalmente restringidos? (respuesta rápida, sin informe) |
| [`Verificar_Restricciones_Boceto`](rules/Verificar_Restricciones_Boceto.iLogicVb) | `.ipt` | Lo mismo, versión mínima: buen punto de partida para escribir la suya |

Las tres reglas de **higiene** comparten el mismo funcionamiento: generan un
informe HTML, clasifican cada hallazgo en tres niveles y pueden trabajar por
lotes.

| Nivel | Significa |
|---|---|
| **Graves** | Impide dar el trabajo por bueno: sin restringir, operaciones enfermas, unidades equivocadas, cotas sobrescritas |
| **Descuidos** | Trabajo poco cuidado que rara vez invalida la entrega: bocetos vacíos, restricciones *Fijar*, material sin asignar, iProperties en blanco |
| **Avisos** | Datos para mirar, no faltas: nombres por defecto, cotas de referencia, parámetros que parecen no usarse |

> **Modo lote.** Las tres traen la opción `USAR_DOCUMENTO_ACTIVO`. En `True`
> revisan el documento abierto; en `False` piden los archivos con un diálogo y
> los abren de forma invisible, con lo que se corrige una carpeta entera de una
> pasada. Los archivos se cierran **siempre sin guardar**, y los que ya estuvieran
> abiertos se leen tal cual sin tocarlos.

---

### Revisar una carpeta entera

`Revisar_Carpeta` es el multiplicador: convierte cualquier herramienta de
higiene en una corrección de clase entera. Pide una carpeta, la recorre (con
subcarpetas, que suele ser una por alumno), y por cada archivo llama a la regla
que le toca por tipo — `.ipt` a `Higiene_Pieza`, `.iam` a `Higiene_Ensamblaje`,
`.idw` y `.dwg` a `Higiene_Dibujo`. Al terminar deja dos archivos:

- **un informe HTML** con los totales de la clase, una tabla resumen **ordenada
  de peor a mejor** (con enlace al detalle de cada archivo) y el detalle
  completo de cada entrega;
- **un CSV**, una fila por archivo, con las cuentas de graves / descuidos /
  avisos, los datos característicos de cada tipo y una columna con el detalle de
  las incidencias graves. Va en UTF-8 con BOM y separado por `;`, así que se
  abre en Excel con doble clic y con los acentos correctos.

Los criterios (unidades, norma, diedro, formatos, iProperties obligatorias) se
ajustan en el bloque `OPCIONES` **de cada regla de higiene**, no en el arnés: él
solo las orquesta. Sus propias opciones son las del recorrido —
`INCLUIR_SUBCARPETAS`, qué tipos revisar, `MAX_ARCHIVOS` (400 por defecto, para
no tragarse un disco entero por error), `CARPETA_SALIDA`, `SEPARADOR_CSV` y
`EXCLUIR`, que deja fuera el Centro de contenido, `OldVersions` y las carpetas
de biblioteca.

Antes de empezar dice cuántos archivos ha encontrado y pide confirmación: una
clase entera tarda varios minutos. Como siempre, cada archivo se abre invisible
y se cierra **sin guardar**.

> **Es la única regla del repositorio con dependencias.** Necesita
> `Higiene_Pieza`, `Higiene_Dibujo` y `Higiene_Ensamblaje` instaladas en el
> mismo directorio de reglas externas. Si falta alguna, los archivos de ese tipo
> salen en el informe con una incidencia grave que lo dice, y el resto se revisa
> igual.

**Cómo hablan entre ellas.** El arnés usa las variables compartidas de iLogic.
Si añade una herramienta de higiene nueva y quiere que entre en el recorrido,
respete este contrato y añada su extensión al `If` que reparte por tipo:

| Variable | Sentido | Contenido |
|---|---|---|
| `IC_Lote_Ruta` | arnés → regla | Ruta del archivo a revisar. Si existe, la regla revisa **ese** archivo, sin diálogos ni informe propio |
| `IC_Lote_Hallazgos` | regla → arnés | `List(Of String)` de `"SEVERIDAD` \| `CATEGORÍA` \| `DETALLE"` |
| `IC_Lote_Datos` | regla → arnés | `Dictionary(Of String, String)` con los datos del resumen |

En las reglas de higiene esto son unas quince líneas al principio y al final de
`Main`; búsquelas por `modoLote` para ver el patrón.

### Higiene_Pieza

Todo lo que normalmente se mira a ojo en una pieza, en una sola pasada:

- **Bocetos**: vacíos, sin restringir o restringidos en exceso, con cuántas
  entidades siguen libres.
- **Restricciones *Fijar*** (`GroundConstraint`): cuántas hay y sobre qué
  entidad. Fijar es el atajo clásico para que un boceto *parezca* resuelto.
- **Bocetos sueltos**: los que no consume ninguna operación.
- **Geometría de trabajo visible**, separando los elementos del origen de los
  creados por el alumno, porque el descuido no es el mismo.
- **Operaciones**: enfermas, desactualizadas, con advertencia o suprimidas — pilla
  archivos que en la miniatura se ven perfectos y están rotos.
- **Nombres por defecto** (`Extrusión1`, `Empalme3`): señal de disciplina.
- **Material genérico** y anulaciones de apariencia.
- **iProperties obligatorias vacías**, **unidades del documento**,
  **adaptatividad olvidada** y **parámetros de usuario sin usar**.

Opciones más útiles: `UNIDAD_LONGITUD_ESPERADA`, `IPROPERTIES_OBLIGATORIAS`,
`PREFIJOS_DEFECTO` (los prefijos de nombre por defecto de su idioma de Inventor;
vienen los de español e inglés) y `REV_APARIENCIA_CARAS`, que revisa cara por
cara y por eso está desactivada por defecto.

### Higiene_Dibujo

Los planos son lo más objetivo de corregir y lo más lento de mirar en pantalla,
así que es donde más tiempo ahorra.

**Norma y plantilla**

- **Sistema de proyección**: primer o tercer diedro, leído de la norma activa.
- **Nombre de la norma activa** (ISO, ANSI, DIN, JIS…): es la respuesta práctica
  a *¿qué plantilla han usado?*, porque el nombre de la plantilla no se guarda de
  forma fiable en el archivo.
- **Unidades** del documento.
- **Tamaño de hoja, orientación, marco y cajetín**: segunda huella, muy fiable,
  de la plantilla.
- **Estilos de cota y de texto en uso**: acotar con más de un estilo es como se
  cuela una plantilla ajena.

**Contenido**

- Número de hojas, vistas por hoja, escalas y estilo de vista (con aviso si hay
  vistas sombreadas en un plano acotado).
- Reparto de vistas: base, proyectadas, cortes, detalles, auxiliares.
- Recuento de cotas, separando las **recuperadas del modelo** de las **creadas en
  el plano**.
- **Cotas con el valor sobrescrito a mano** — la comprobación estrella, explicada
  abajo.
- Cajetín ausente, vistas suprimidas, referencias al modelo rotas, plano sin
  actualizar.
- Lista de piezas, globos y tabla de revisiones en planos de ensamblaje.

> **Cotas sobrescritas.** Inventor guarda en el texto de cada cota un token que
> significa *usa el valor real del modelo*. Si ese token no está, alguien ha
> tecleado el número encima: el plano dice una cosa y el modelo otra. Es
> imposible de ver a ojo y trivial de detectar automáticamente.

Criterios configurables: `PROYECCION_ESPERADA`, `NORMA_ESPERADA`,
`UNIDAD_ESPERADA`, `TAMANOS_ADMITIDOS`, `ESCALAS_ADMITIDAS`, `EXIGIR_CAJETIN`,
`EXIGIR_LISTA_PIEZAS`. Vienen puestos a los de la asignatura (ISO, primer
diedro, mm, A4/A3): ajústelos a lo que pida cada práctica.

### Higiene_Ensamblaje

- **Componentes fijados** y **grados de libertad** que le quedan a cada uno. Lo
  normal es exactamente un fijado y ninguno suelto; fijar de más es el atajo
  para que el conjunto parezca montado sin poner restricciones, así que se avisa
  aunque no quede nada libre.
- **Restricciones y uniones**: enfermas, suprimidas o con advertencia (que
  normalmente significa redundante).
- **Referencias rotas**, componentes suprimidos y **piezas adaptativas**.
- **Estructura de lista de materiales**: componentes marcados como *fantasma* o
  *referencia*, que desaparecen de la lista de piezas.
- **Bocetos y geometría de trabajo del propio ensamblaje**, con las mismas
  comprobaciones que la regla de pieza.

Criterios: `FIJADOS_ESPERADOS` (1 por defecto, `-1` para no comprobarlo) y
`MAX_COMPONENTES_LISTADOS`.

### Comparar_Documentos

Cribado de copias en una tanda de entregas. Se eligen dos o más archivos en el
diálogo; cada uno se abre de forma invisible, se le toma la huella y se cierra
sin guardar. Después puntúa **cada pareja** de 0 a 100 y escribe un informe HTML
en la carpeta temporal, que se abre solo.

Qué entra en la puntuación:

| Indicio | Puntos | Notas |
|---|---:|---|
| Mismo **ID interno de documento** | 100 | El GUID que Inventor graba al crear el archivo. Sobrevive a copias, cambios de nombre y Guardar como. No es casualidad |
| Misma **fecha de creación** | 55 | Mismo archivo de origen — pero una plantilla repartida a toda la clase también lo produce |
| Mismo Autor / Diseñador | 12 / 10 | |
| Misma **secuencia de tipos de operación** | 15 | Dos personas rara vez llegan a la misma pieza por el mismo orden de operaciones |
| Mismos **valores de parámetros** | 10 | |
| **Huellas de boceto** coincidentes | hasta 35 | Proporcional a la fracción que coincide; no depende de nombres ni del orden |
| Misma Empresa / Nº de pieza | 3 / 3 | |
| Mismo volumen | 8 | Esperable si todos modelan la misma pieza — débil por sí solo |

Las filas se colorean **rojo a partir de 80** y **ámbar a partir de 45**. El
informe lista además las huellas de boceto presentes en más de un documento.

> **La puntuación es un motivo para mirar, nunca un veredicto.** Volumen,
> dimensiones y huellas idénticas son justo lo esperable cuando toda la clase
> modela la misma pieza del mismo plano. Solo son indicio cuando coinciden con
> los metadatos, o cuando las huellas incluyen cosas que el enunciado no imponía:
> la misma geometría suelta sin restringir, las mismas líneas de construcción
> raras. Compruebe qué archivo de partida y qué plantilla repartió antes de
> concluir nada.

### Verificar_Restricciones_Completas y Verificar_Restricciones_Boceto

Respuesta rápida en un cuadro de diálogo, sin generar informe, cuando solo
interesa saber si los bocetos están restringidos.

La versión **completa** cubre piezas y ensamblajes, bocetos 2D y 3D, omite los
bocetos vacíos, dice por qué falla cada uno y ofrece **seleccionarlos en el
navegador del modelo** para enseñárselos al alumno. Con
`REVISAR_REFERENCIADOS = True` entra además en cada pieza y subensamblaje.

La versión **boceto** es deliberadamente mínima: solo piezas, solo bocetos 2D,
sin opciones, unas 90 líneas seguidas. Consérvela como **ejemplo docente**: es la
regla iLogic más corta y legible del repositorio y el mejor punto de partida
antes de escribir la suya. Para corregir, use la completa.

---

## Instalación

Una vez por equipo. Inventor las llama **reglas externas**.

1. Clone o descargue este repositorio en un sitio estable, p. ej. `D:\InventorCheck`.
2. En Inventor: pestaña **Administrar** → panel **iLogic** → **Navegador de iLogic**.
3. En el navegador de iLogic, abra la pestaña **Reglas externas**.
4. Haga clic derecho en la zona vacía → **Añadir directorio de reglas externas**
   (u *Opciones* → *Directorio de reglas*) y apunte a la carpeta `rules` de su
   copia.
5. Todos los `.iLogicVb` de esa carpeta aparecen ya en la pestaña.

Para ejecutar una herramienta: abra la entrega y **haga doble clic en la regla**.
`Comparar_Documentos` no necesita ningún documento abierto: pide ella misma los
archivos, y las tres reglas de higiene tampoco si trabaja en modo lote.

Actualice el repositorio de vez en cuando para recibir herramientas nuevas; no
hay que reinstalar nada, el directorio ya está registrado.

**Requisitos:** Autodesk Inventor 2020 o posterior (cualquier edición con
iLogic, es decir, todas). Nada más.

### Si algo no funciona

Las propiedades de la API de Inventor cambian algo entre versiones. Las reglas
están escritas para degradarse con elegancia: todo lo dudoso va dentro de
`Try / Catch` y las enumeraciones se leen **por su nombre**, no por su valor, así
que una propiedad que su versión no tenga deja el dato en blanco en el informe en
lugar de romper la regla.

Antes de usar una herramienta para poner notas, pásela una vez por un archivo
cuyo resultado ya conozca. Conviene comprobar a mano estas tres, que son las
más dependientes de la versión o heurísticas por naturaleza:

- el **sistema de proyección** de `Higiene_Dibujo`,
- los **bocetos sueltos** de `Higiene_Pieza`, que se deducen del nodo padre en el
  navegador,
- los **parámetros sin usar**, que se buscan en las expresiones de los demás
  parámetros: uno usado solo desde una regla iLogic aparecerá como no usado.

---

## Añadir una herramienta

La gracia del repositorio es que crezca. Si se sorprende comprobando algo a mano
por tercera vez, ese algo va aquí.

1. Copie [`rules/_Plantilla.iLogicVb`](rules/_Plantilla.iLogicVb) a
   `rules/Nombre_De_Su_Regla.iLogicVb`.
2. Rellene la cabecera: qué comprueba, sobre qué tipos de documento, quién la
   escribe y cuándo.
3. Ponga todo valor ajustable en el bloque `OPCIONES` de arriba, con su
   comentario. Otra persona querrá otros criterios que usted.
4. Añada una fila a la tabla de [Herramientas](#herramientas) y una sección corta.
5. Haga commit en una rama y abra un *pull request*, para que alguien pueda
   probarla con sus propios archivos antes de que llegue a todos.

Convenciones que conviene mantener:

- **Un archivo, sin dependencias.** Una herramienta debe funcionar copiada suelta
  en una carpeta, sin nada más al lado. La única excepción es `Revisar_Carpeta`,
  que por definición orquesta a las demás.
- **Nunca modificar ni guardar el trabajo del alumno.** Son comprobaciones de
  solo lectura. Si la regla abre archivos, los cierra sin guardar; vea
  `BuscarDocAbierto` para no tocar los que el usuario ya tenía abiertos.
- **Envuelva las llamadas a la API en `Try` / `Catch`.** Una entrega defectuosa no
  puede tumbar la revisión de una clase entera.
- **Lea las enumeraciones por su nombre** (`oFeat.HealthStatus.ToString()`), no
  por su miembro. Un miembro que no exista en la versión del compañero impide
  compilar la regla entera; una comparación de texto simplemente no encuentra
  nada.
- **Informe de lo revisado, no solo de lo que falla.** «0 problemas en 14 bocetos»
  y «0 problemas en 0 bocetos» no pueden verse igual.
- **Limite la salida.** Un diálogo con 300 líneas no ayuda a nadie: liste los
  primeros N y diga cuántos más hay.
- **El nombre del archivo es el nombre que Inventor muestra.** Use
  `Guiones_Bajos_Así`, sin espacios ni acentos en el nombre del archivo (dentro
  del código, acentos los que hagan falta).

## Estructura del repositorio

```
InventorCheck/
├── README.md
├── .gitignore                 # deja fuera las entregas y los informes generados
└── rules/
    ├── _Plantilla.iLogicVb    # punto de partida para una herramienta nueva
    ├── Revisar_Carpeta.iLogicVb   # arnés: pasa las higienes sobre una carpeta
    ├── Higiene_Pieza.iLogicVb
    ├── Higiene_Dibujo.iLogicVb
    ├── Higiene_Ensamblaje.iLogicVb
    ├── Comparar_Documentos.iLogicVb
    ├── Verificar_Restricciones_Completas.iLogicVb
    └── Verificar_Restricciones_Boceto.iLogicVb
```

Los archivos de alumno (`.ipt`, `.iam`, `.idw`…) y los informes generados están
en `.gitignore` a propósito: **no suba trabajos de alumnos a este repositorio.**
