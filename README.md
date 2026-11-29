# InventorCheck

Caja de herramientas compartida de **reglas iLogic para corregir trabajos de
Autodesk Inventor**.

Cada herramienta es un único archivo `.iLogicVb` autónomo. Se instala una vez
como *regla externa*, se ejecuta sobre la entrega de un alumno (o sobre una
carpeta entera) y devuelve un informe. No hay complemento que instalar, nada que
compilar y ninguna licencia adicional.

Para dibujos hechos en **AutoCAD** hay además una herramienta en AutoLISP, en
[`autocad/`](autocad/): vea [AutoCAD](#autocad).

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
| [`Comparar_Dibujos`](autocad/Comparar_Dibujos.lsp) · *AutoCAD* | `.dwg` (en AutoCAD) | ¿Qué dibujos de esta tanda parecen copias entre sí? Vea [AutoCAD](#autocad). **Sin probar todavía** |

Las tres reglas de **higiene** comparten el mismo funcionamiento: generan un
informe HTML, clasifican cada hallazgo en tres niveles y pueden trabajar por
lotes.

| Nivel | Significa |
|---|---|
| **Graves** | Impide dar el trabajo por bueno: sin restringir, operaciones enfermas, unidades equivocadas, cotas sobrescritas |
| **Descuidos** | Trabajo poco cuidado que rara vez invalida la entrega: bocetos vacíos, restricciones *Fijar*, material sin asignar, iProperties en blanco |
| **Avisos** | Datos para mirar, no faltas: nombres por defecto, cotas de referencia, parámetros que parecen no usarse |

**Cómo se usan las tres.** Abra el documento del alumno y haga doble clic en la
regla que le corresponda por tipo. Sale el informe en el navegador y un diálogo
con el recuento. Para revisar varios archivos de golpe tiene dos vías: poner
`USAR_DOCUMENTO_ACTIVO = False` en la regla, que entonces los pide con un
diálogo, o —mejor— usar `Revisar_Carpeta`, que hace eso mismo sobre una carpeta
entera y junta el resultado de los tres tipos en un solo informe.

Los archivos se abren de forma invisible y se cierran **siempre sin guardar**, y
los que usted ya tuviera abiertos se leen tal cual, sin tocarlos.

---

## Empezar aquí

Tres formas de usar esto, según lo que tenga delante.

**Corregir una entrega que tiene abierta.** Abra el archivo y doble clic en la
higiene de su tipo. Es lo más rápido cuando está mirando un trabajo concreto, con
el alumno delante.

**Corregir la entrega de toda la clase.** Doble clic en `Revisar_Carpeta`, elija
la carpeta que contiene las entregas y confirme el recuento. Al terminar se abre
un informe con el grupo entero ordenado de peor a mejor, y queda un CSV al lado
para la hoja de notas. No hace falta tener nada abierto.

**Cribar copias.** Doble clic en `Comparar_Documentos` y seleccione los archivos
de la tanda. Da una tabla de parejas ordenada por sospecha. Es una herramienta
aparte, y `Revisar_Carpeta` no la incluye: compara las entregas *entre sí* en vez
de revisar cada una por separado.

---

## Las herramientas en detalle

### Revisar una carpeta entera

**Cómo se usa.** No necesita ningún documento abierto. Doble clic en la regla →
elija la carpeta → confirme el recuento que le muestra. Cuente del orden de unos
segundos por archivo: una clase entera son varios minutos, y durante ese rato
Inventor está ocupado y no conviene tocarlo.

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

**Cómo se usa.** No necesita ningún documento abierto. Doble clic en la regla y
seleccione los archivos de la tanda en el diálogo (Ctrl o Mayús para marcar
varios). Con muchas entregas conviene ir por grupos: se comparan todas las
parejas posibles, así que el trabajo crece con el cuadrado del número de archivos.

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

### AutoCAD

La carpeta [`autocad/`](autocad/) lleva la misma criba de copias para
dibujos hechos en **AutoCAD**, no en Inventor. No es iLogic sino AutoLISP:
un archivo `.lsp` que se carga en AutoCAD.

> **Estado: escrito, sin probar.** Se escribió sin AutoCAD delante. Antes de
> usarlo para nada serio hay que pasar
> [`autocad/PRUEBAS.md`](autocad/PRUEBAS.md), que fabrica a mano una tanda de
> copias conocidas y anota qué indicio sobrevive a cada truco.

| Archivo | Comando | Para qué |
|---|---|---|
| [`Comparar_Dibujos.lsp`](autocad/Comparar_Dibujos.lsp) | `COMPARARDIBUJOS` | Criba de copias en una carpeta de `.dwg`: informe HTML + CSV |
| [`Diagnostico_Huella.lsp`](autocad/Diagnostico_Huella.lsp) | `DIAGHUELLA` · `DIAGHUELLAEXT` | Imprime lo que leería la huella del dibujo activo, y prueba las vías de lectura sobre otro dibujo. Lo primero que se corre en una instalación nueva |

**Requisitos:** AutoCAD completo 2025, 2026 o 2027 en Windows, en cualquier
idioma. No sirve en AutoCAD LT. `SDI` debe valer 0 (lo normal).

**Cómo se usa.** `APPLOAD` → cargue `Comparar_Dibujos.lsp` (o añádalo al
*Conjunto de inicio* para no repetirlo) → escriba `COMPARARDIBUJOS`. Le pide:

1. si repartió un **archivo base** (el DWG de partida de la práctica): si
   dice que sí, elíjalo, y todo lo que las entregas hereden de él —su GUID,
   su fecha de creación, sus entidades, sus capas— deja de puntuar;
2. **Carpeta** (con subcarpetas, normalmente una por alumno) o **Archivos**
   sueltos, elegidos uno a uno;
3. confirmación del número de dibujos y parejas.

Cada dibujo se abre **en solo lectura**, se le toma la huella y se cierra
**sin guardar**; los que ya tuviera abiertos se leen y se dejan abiertos.
Durante la tanda verá pasar los dibujos por la pantalla: es normal, AutoCAD
no abre documentos ocultos. Al terminar se abre el informe y queda un CSV al
lado, en `%TEMP%` (o en `cdib:CARPETA_SALIDA`).

Qué entra en la puntuación:

| Indicio | Puntos | Notas |
|---|---:|---|
| Mismo **VERSIONGUID** | 100 | Cambia cada vez que se guarda con cambios: si coincide, es el mismo archivo copiado o renombrado |
| Mismo **FINGERPRINTGUID** | 100 | Se graba al crear el dibujo y sobrevive a copiar, renombrar y Guardar como. El equivalente al ID interno de Inventor |
| Misma **fecha de creación** (`TDCREATE`) | 55 | Mismo origen; una plantilla `.dwg` repartida también lo produce (indíquela como base) |
| Entidades con el mismo **handle + tipo + medida** | hasta 70 | Proporcional a la fracción del dibujo más pequeño. Los handles se numeran en orden de creación y se pierden al copiar y pegar a un dibujo nuevo. Pesa 70 y no 100 porque dos dibujos de la misma plantilla `.dwt` arrancan del mismo número |
| Misma **secuencia de tipos** en orden de creación | 15 | Mínimo 4 tramos: doce líneas seguidas las dibuja cualquiera |
| **Medidas** coincidentes (longitudes, radios, cotas) | hasta 25 | Sin posición: aguanta mover y girar. Esperable si todos dibujan la misma pieza — débil por sí solo |
| **Proporciones** coincidentes | hasta 15 | Las medidas entre su mediana: delata una copia **escalada**. Se toma el mayor de este y el anterior, no la suma |
| **Capas, estilos y bloques** propios en común | hasta 12 | Sin los nombres por defecto ni los del archivo base |
| Mismo Autor / Guardado por | 12 / 6 | «Guardado por» es la cuenta de Windows: en un aula con cuenta común no dice nada |
| Mismo Título, Asunto, Palabras clave o Comentarios | 5 | |

Las filas se colorean **rojo a partir de 80** y **ámbar a partir de 45**.
Además, el informe lista los **GUID compartidos** por más de un dibujo y las
**anomalías de cada dibujo solo**: sobre todo, mucho contenido con muy poco
tiempo de edición (`TDINDWG`), que es lo que deja copiar y pegar en un dibujo
nuevo —borra GUID y handles, pero no el reloj—, y la entrega del archivo base
sin modificar.

> **La puntuación es un motivo para mirar, nunca un veredicto.** Medidas y
> proporciones idénticas son justo lo esperable cuando toda la clase dibuja la
> misma pieza del mismo plano. Un GUID compartido puede venir de un archivo de
> partida que usted repartió y olvidó indicar. Compruebe qué repartió antes de
> concluir nada.

**Ajustes.** Arriba del archivo, en el bloque `OPCIONES`: pesos, umbrales,
decimales, archivo base, carpeta de salida, separador del CSV y la vía de
lectura (`cdib:METODO`). Edite con el bloc de notas, guarde en UTF-8 y vuelva
a cargar con `APPLOAD`.

**Si algo no funciona.** Hay dos vías de lectura. La normal (`"ABRIR"`) abre
cada dibujo en el editor; la alternativa (`"DBX"`) lee el contenido con
ObjectDBX, sin abrir nada en pantalla, y las variables de cabecera (GUID,
fechas, tiempo de edición) lanzando `accoreconsole.exe` por cada archivo. La
cabecera de `Comparar_Dibujos.lsp` explica por qué hacen falta las dos. Si un
archivo no se deja abrir, ese archivo pasa solo a la vía DBX, y el informe dice
en la columna *Lectura* cómo se leyó cada uno. Si durante la tanda sale un
diálogo (fuentes que faltan, `SECURELOAD` porque hay un `.lsp` en la carpeta
del alumno), contéstelo y la tanda sigue; para no verlos, use la vía DBX.

### Verificar_Restricciones_Completas y Verificar_Restricciones_Boceto

**Cómo se usa.** Abra la pieza o el ensamblaje y doble clic en la regla. No
generan informe ni archivo: contestan en un cuadro de diálogo y ya está.

Respuesta rápida, sin informe, cuando solo interesa saber si los bocetos están
restringidos.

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

Actualice el repositorio de vez en cuando para recibir herramientas nuevas; no
hay que reinstalar nada, el directorio ya está registrado.

**Requisitos:** Autodesk Inventor 2020 o posterior (cualquier edición con
iLogic, es decir, todas). Nada más.

### Ejecutar una regla

Doble clic sobre su nombre en la pestaña **Reglas externas**. Lo que necesita
tener abierto depende de cuál sea:

| Regla | ¿Documento abierto? |
|---|---|
| `Revisar_Carpeta` | No: pide la carpeta |
| `Comparar_Documentos` | No: pide los archivos |
| `Higiene_Pieza` · `Higiene_Dibujo` · `Higiene_Ensamblaje` | Sí, el documento a revisar — salvo con `USAR_DOCUMENTO_ACTIVO = False`, que entonces los pide |
| `Verificar_Restricciones_Completas` · `Verificar_Restricciones_Boceto` | Sí |

Si Inventor no deja lanzar una regla sin nada abierto, abra cualquier documento
—una pieza en blanco vale— y vuelva a ejecutarla: ese documento no se toca.

### Dónde salen los informes

En la carpeta temporal de Windows (`%TEMP%`), con el nombre de la herramienta y
la fecha y hora, y se abren solos en el navegador. Windows la vacía cada cierto
tiempo: si quiere conservar un informe, guárdelo en otro sitio.
`Revisar_Carpeta` admite `CARPETA_SALIDA` para escribir directamente donde usted
diga, que es lo recomendable al corregir una clase entera.

El CSV de `Revisar_Carpeta` sale en UTF-8 con BOM y separado por `;`, para que
Excel en configuración regional española lo abra de doble clic con los acentos
bien. Si su Excel está en inglés, cambie `SEPARADOR_CSV` a `","`.

### Ajustar los criterios

Cada regla lleva arriba un bloque `OPCIONES` con todo lo ajustable y comentado:
unidades esperadas, norma, diedro, formatos admitidos, iProperties obligatorias,
qué comprobaciones activar. Se edita con el bloc de notas o desde el editor de
iLogic (clic derecho sobre la regla → *Editar*). **Guarde en UTF-8** para no
estropear los acentos.

Ojo con una cosa: si edita su copia del repositorio, el siguiente `git pull`
puede dar conflicto. Dos salidas limpias — mantenga sus ajustes en una rama
propia, o copie la regla con otro nombre (`Higiene_Dibujo_Practica3`) y deje
intacta la del repositorio.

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
├── rules/
│   ├── _Plantilla.iLogicVb    # punto de partida para una herramienta nueva
│   ├── Revisar_Carpeta.iLogicVb   # arnés: pasa las higienes sobre una carpeta
│   ├── Higiene_Pieza.iLogicVb
│   ├── Higiene_Dibujo.iLogicVb
│   ├── Higiene_Ensamblaje.iLogicVb
│   ├── Comparar_Documentos.iLogicVb
│   ├── Verificar_Restricciones_Completas.iLogicVb
│   └── Verificar_Restricciones_Boceto.iLogicVb
└── autocad/                   # lo mismo para AutoCAD, en AutoLISP
    ├── Comparar_Dibujos.lsp       # criba de copias entre .dwg
    ├── Diagnostico_Huella.lsp     # lo primero que se corre en una instalación nueva
    └── PRUEBAS.md                 # tanda de prueba a fabricar a mano
```

Los archivos de alumno (`.ipt`, `.iam`, `.idw`…) y los informes generados están
en `.gitignore` a propósito: **no suba trabajos de alumnos a este repositorio.**
