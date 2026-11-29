;;;=====================================================================
;;; Herramienta: Comparar_Dibujos
;;; Objetivo:    Comparar varias entregas de AutoCAD (.dwg) entre sí y
;;;              ordenar cada pareja por la probabilidad de que una sea
;;;              copia de la otra. Hermana de rules/Comparar_Documentos
;;;              (Inventor): mismo planteamiento, mismo informe.
;;;
;;; Aplica a:    .dwg (AutoCAD completo 2025, 2026 y 2027, Windows;
;;;              interfaz en español o en inglés). NO sirve en AutoCAD LT
;;;              (no tiene ActiveX desde AutoLISP).
;;; Autor:       Alberto López
;;; Añadida:     2026-11
;;;
;;; Uso:  APPLOAD -> Comparar_Dibujos.lsp -> comando COMPARARDIBUJOS.
;;;       Pide una carpeta (o archivos sueltos), opcionalmente el DWG de
;;;       partida que repartió el docente, toma la huella de cada dibujo
;;;       SIN modificarlo ni guardarlo, puntúa cada pareja de 0 a 100 y
;;;       escribe un informe HTML y un CSV que se abren solos.
;;;
;;; La puntuación es un motivo para mirar, nunca un veredicto.
;;;
;;;---------------------------------------------------------------------
;;; ESTADO: escrito sin AutoCAD delante. Antes de usarlo para nada serio
;;; pase autocad/Diagnostico_Huella.lsp y la tanda de autocad/PRUEBAS.md.
;;;---------------------------------------------------------------------
;;;
;;; CÓMO SE LEE UN DIBUJO QUE NO ES EL ACTIVO (la decisión que manda)
;;;
;;; La huella necesita dos clases de datos y no hay una sola vía que dé
;;; las dos sin pegas:
;;;
;;;   a) Variables de cabecera: FINGERPRINTGUID, VERSIONGUID, TDCREATE,
;;;      TDUCREATE, TDUPDATE, TDINDWG, HANDSEED. Están grabadas en el
;;;      DWG (son las $FINGERPRINTGUID, $TDINDWG... de la sección HEADER
;;;      del DXF), pero en ActiveX solo se leen con Document.GetVariable.
;;;   b) Contenido: entidades con su handle, capas, estilos, bloques y
;;;      SummaryInfo (Autor, Guardado por...).
;;;
;;; Vías estudiadas:
;;;
;;;   1. Documents.Open en solo lectura (vla-open docs ruta :vlax-true)
;;;      y luego vla-getvariable sobre ESE documento, sin activarlo.
;;;      Da (a) y (b). Pegas: necesita SDI = 0; es más lento (carga el
;;;      dibujo entero en el editor, ejecuta acaddoc.lsp); puede sacar
;;;      diálogos (fuentes SHX que faltan, objetos proxy, SECURELOAD si
;;;      hay .lsp en la carpeta del alumno). Es la vía que se usa para
;;;      este fin en la comunidad, pero la documentación de GetVariable
;;;      no dice expresamente que devuelva los valores de un documento
;;;      no activo: hay que confirmarlo (Diagnostico_Huella, DIAGHUELLAEXT).
;;;   2. ObjectDBX (ObjectDBX.AxDbDocument.<versión mayor>). Rápido, sin
;;;      diálogos, sin tocar el editor. Da (b), pero NO (a): AxDbDocument
;;;      no tiene GetVariable (las variables viven en el Document, no en
;;;      la base de datos que expone ObjectDBX).
;;;   3. accoreconsole.exe /i <dwg> /s <guion> /readonly. La consola sin
;;;      interfaz de AutoCAD sí tiene getvar, así que da (a) sin diálogos
;;;      ni SDI; pero no tiene ActiveX, así que (b) sería a mano con
;;;      entget. Tarda unos segundos por archivo en arrancar.
;;;   4. DXF / entget: entget solo ve la base de datos del dibujo actual,
;;;      y obligar a la persona docente a exportar DXF no es razonable.
;;;      Descartado como vía principal.
;;;
;;; Elección: METODO = "ABRIR" (vía 1), porque es la única que da todo
;;; de una vez y con la misma API para todo. Alternativa preparada y
;;; probada en el mismo código, por si la 1 falla en la laptop:
;;; METODO = "DBX" -> contenido por ObjectDBX (vía 2) + cabecera por la
;;; consola (vía 3) si CABECERA_POR_CONSOLA = T. Además, si con "ABRIR"
;;; un archivo concreto no se deja abrir, ese archivo pasa solo por la
;;; vía DBX + consola. El informe dice qué vía leyó cada dibujo.
;;;
;;; Los ProgID de ObjectDBX no llevan un número fijo: se deriva de
;;; ACADVER (25.0 = 2025, 25.1 = 2026...) y se prueban mayor, mayor+1,
;;; mayor-1 y el ProgID sin versión.
;;;
;;; Nada aquí llama a (command ...): no hay nombres de comando que
;;; dependan del idioma. Las palabras clave de los avisos (Carpeta,
;;; Archivos, Si, No) son propias y valen en cualquier idioma.
;;;
;;; Los textos que ve la persona se escriben con entidades HTML
;;; (&oacute;...) y se convierten al vuelo: así este archivo funciona
;;; igual tanto si AutoCAD lo lee como UTF-8 como si lo lee como ANSI
;;; (LISPSYS). Los acentos de los comentarios no importan.
;;;=====================================================================

(vl-load-com)

;;;------------------------------ OPCIONES -----------------------------
;;; Todo lo ajustable está aquí. Edite con el bloc de notas, guarde en
;;; UTF-8 y vuelva a cargar con APPLOAD.

;; Vía de lectura: "ABRIR" (recomendada, da todo) o "DBX" (sin diálogos,
;; ver cabecera). Con "ABRIR" y SDI=1 se usa "DBX" automáticamente.
(setq cdib:METODO "ABRIR")

;; Con la vía DBX, leer las variables de cabecera lanzando
;; accoreconsole.exe por cada archivo. Sin esto, en DBX no hay GUID ni
;; fechas ni tiempo de edición.
(setq cdib:CABECERA_POR_CONSOLA T)
(setq cdib:CONSOLA_ESPERA_MS 90000)   ; tiempo máximo por archivo en la consola

;; Archivo base: el DWG de partida que repartió el docente. nil = no hay
;; (o preguntar, ver PREGUNTAR_BASE). Ruta con barras dobles o normales:
;; "D:/Practicas/P3/Plantilla_P3.dwg"
(setq cdib:ARCHIVO_BASE nil)
(setq cdib:PREGUNTAR_BASE T)          ; preguntar por el base al empezar

;; Redondeo. Las medidas se comparan como texto redondeado: con muy
;; pocos decimales dos medidas distintas se confunden; con muchos, el
;; ruido numérico de un GIRO (cos/sen) separa medidas iguales. 4 en mm
;; es una diezmilésima de milímetro: de sobra para planos de clase.
(setq cdib:DECIMALES 4)
(setq cdib:DECIMALES_PROP 3)          ; para proporciones (medida / mediana)

;; Umbrales de color del informe (los mismos que en Inventor).
(setq cdib:UMBRAL_ROJO 80)
(setq cdib:UMBRAL_AMBAR 45)
(setq cdib:PUNTUACION_MIN 1)          ; solo listar parejas desde esta puntuación

;; PESOS. Puntos que suma cada indicio (el total se corta en 100).
;; El porqué de cada uno está en cdib:puntuar y en el informe.
(setq cdib:P_FINGERPRINT 100) ; mismo FINGERPRINTGUID: mismo dibujo de origen
(setq cdib:P_VERSION     100) ; mismo VERSIONGUID: el mismo archivo, guardado igual
(setq cdib:P_CREACION     55) ; misma TDCREATE al segundo
(setq cdib:P_HANDLES      70) ; x fracción de entidades con mismo handle+tipo+medida
(setq cdib:P_SECUENCIA    15) ; misma secuencia de tipos en orden de creación
(setq cdib:P_GEOMETRIA    25) ; x similitud de medidas (independiente de posición)
(setq cdib:P_PROPORCIONES 15) ; x similitud de proporciones (aguanta ESCALA)
(setq cdib:P_NOMBRES      12) ; x similitud de capas/estilos/bloques propios
(setq cdib:P_AUTOR        12) ; mismo Autor (DWGPROPS)
(setq cdib:P_GUARDADO      6) ; mismo "Guardado por" (cuenta de Windows)
(setq cdib:P_RESUMEN       5) ; mismo Título/Asunto/Palabras clave/Comentarios

;; Mínimos para que un indicio cuente (evitan falsos positivos con
;; dibujos casi vacíos).
(setq cdib:MIN_ENT_HANDLES 15)   ; entidades propias mínimas en ambos dibujos
(setq cdib:MIN_COMUNES 3)        ; coincidencias mínimas de handle
(setq cdib:SEQ_MIN_TRAMOS 4)     ; tramos mínimos de la secuencia de tipos
(setq cdib:GEOM_MIN_MEDIDAS 8)   ; medidas mínimas en ambos dibujos

;; Anomalía individual: mucho contenido con muy poco tiempo de edición
;; (TDINDWG) es lo que deja pegar en un dibujo nuevo lo copiado de otro.
(setq cdib:ANOM_MIN_ENT 40)          ; solo dibujos con al menos estas entidades
(setq cdib:ANOM_ENT_POR_MIN 30.0)    ; entidades por minuto de edición a partir de las que se avisa

;; Recorrido.
(setq cdib:INCLUIR_SUBCARPETAS T)
(setq cdib:MAX_ARCHIVOS 200)
(setq cdib:MAX_ENTIDADES 20000)      ; por dibujo; el resto no se lee (se avisa)
(setq cdib:EXCLUIR_CARPETAS '("OLDVERSIONS" "PLOT" "PLOTS"))

;; Salida.
(setq cdib:CARPETA_SALIDA nil)       ; nil = %TEMP%
(setq cdib:SEPARADOR_CSV ";")        ; "," si su Excel está en inglés
(setq cdib:ABRIR_INFORME T)

;; Objetos proxy: el aviso de proxy es un diálogo que detendría la
;; tanda. Con T se pone PROXYNOTICE a 0 durante la tanda y se restaura.
(setq cdib:SILENCIAR_PROXY T)

;; Nombres que traen todas las plantillas y por eso no dicen nada.
(setq cdib:NOMBRES_DEFECTO
  '("0" "DEFPOINTS" "STANDARD" "ANNOTATIVE" "ISO-25" "LEGACY"
    "ESTANDAR" "ANOTATIVO"))
;;;---------------------------------------------------------------------


;;;=====================================================================
;;; Utilidades generales
;;;=====================================================================

;; Valor de una clave en una lista de asociación.
(defun cdib:g (rec clave) (cdr (assoc clave rec)))

;; Ejecuta una función sin argumentos atrapando cualquier error.
;; Devuelve su resultado o un objeto de error (vl-catch-all-error-p).
;; El parámetro tiene un nombre raro a propósito: AutoLISP tiene ámbito
;; dinámico, y la lambda que se ejecuta aquí dentro ve las variables de
;; quien la llamó; un nombre corriente («f») las taparía.
(defun cdib:intentar (cdib-fn$) (vl-catch-all-apply cdib-fn$ nil))

;; Lee una propiedad ActiveX; nil si no existe o falla. Nunca rompe.
(defun cdib:prop (obj nombre / r)
  (if (and obj
           (not (vl-catch-all-error-p
                  (setq r (vl-catch-all-apply 'vlax-property-available-p
                                              (list obj nombre)))))
           r)
    (progn
      (setq r (vl-catch-all-apply 'vlax-get-property (list obj nombre)))
      (cond ((vl-catch-all-error-p r) nil)
            ((= (type r) 'VARIANT) (vlax-variant-value r))
            (T r)))
    nil))

;; Lee una variable de sistema de un Document concreto (no del activo).
(defun cdib:var (doc nombre / r)
  (setq r (vl-catch-all-apply 'vla-getvariable (list doc nombre)))
  (cond ((vl-catch-all-error-p r) nil)
        ((= (type r) 'VARIANT) (vlax-variant-value r))
        (T r)))

;; Reemplaza TODAS las apariciones (vl-string-subst solo cambia la primera).
(defun cdib:repl (s de a / p)
  (setq p 0)
  (while (setq p (vl-string-search de s p))
    (setq s (strcat (substr s 1 p) a (substr s (+ p (strlen de) 1)))
          p (+ p (strlen a))))
  s)

;; Texto con entidades HTML -> texto con sus caracteres (para la línea
;; de comandos y el CSV). chr devuelve el carácter correcto tanto en
;; AutoLISP Unicode (LISPSYS 1/2) como en el antiguo (cp1252).
(defun cdib:txt (s)
  (foreach par (list '("&aacute;" . 225) '("&eacute;" . 233) '("&iacute;" . 237)
                     '("&oacute;" . 243) '("&uacute;" . 250) '("&ntilde;" . 241)
                     '("&Aacute;" . 193) '("&Eacute;" . 201) '("&Iacute;" . 205)
                     '("&Oacute;" . 211) '("&Uacute;" . 218) '("&Ntilde;" . 209)
                     '("&uuml;" . 252) '("&iquest;" . 191) '("&iexcl;" . 161)
                     '("&middot;" . 183) '("&laquo;" . 171) '("&raquo;" . 187))
    (setq s (cdib:repl s (car par) (chr (cdr par)))))
  (setq s (cdib:repl s "&mdash;" "-"))
  (setq s (cdib:repl s "<br>" " / "))
  (setq s (cdib:repl s "<b>" ""))
  (setq s (cdib:repl s "</b>" ""))
  (setq s (cdib:repl s "&lt;" "<"))
  (setq s (cdib:repl s "&gt;" ">"))
  (setq s (cdib:repl s "&quot;" "\""))
  (cdib:repl s "&amp;" "&"))

(defun cdib:msg (s) (princ (strcat "\n" (cdib:txt s))))

;; Escapa datos del dibujo (nombres de archivo, autores) para el HTML.
(defun cdib:esc (s)
  (if (/= (type s) 'STR) (setq s (if s (vl-princ-to-string s) "")))
  (setq s (cdib:repl s "&" "&amp;"))
  (setq s (cdib:repl s "<" "&lt;"))
  (setq s (cdib:repl s ">" "&gt;"))
  (cdib:repl s "\"" "&quot;"))

;; Número -> texto con n decimales. OJO: rtos respeta DIMZIN del dibujo
;; activo (puede quitar ceros). Da igual: todas las cadenas de una tanda
;; se forman con el mismo DIMZIN, y solo se comparan entre sí.
(defun cdib:num (x n) (if (numberp x) (rtos x 2 n) ""))

(defun cdib:2d (n) (if (< n 10) (strcat "0" (itoa n)) (itoa n)))

(defun cdib:redondear (x) (fix (+ 0.5 x)))

(defun cdib:pct (x) (strcat (itoa (cdib:redondear (* 100.0 x))) " %"))

;; Fecha juliana de AutoCAD (TDCREATE, TDUPDATE...) -> "AAAA-MM-DD hh:mm".
;; Parte entera = número de día juliano; fracción = hora desde la
;; medianoche (HIPÓTESIS: Diagnostico_Huella imprime ambas para
;; confirmarlo contra el reloj). Algoritmo de Fliegel y Van Flandern,
;; todo en enteros de 32 bits sin desbordar.
(defun cdib:fecha (jd / jdn fr l n i j d m a mins)
  (if (and (numberp jd) (> jd 2000000))
    (progn
      (setq jdn (fix jd)
            fr  (- jd jdn)
            l   (+ jdn 68569)
            n   (/ (* 4 l) 146097)
            l   (- l (/ (+ (* 146097 n) 3) 4))
            i   (/ (* 4000 (1+ l)) 1461001)
            l   (+ (- l (/ (* 1461 i) 4)) 31)
            j   (/ (* 80 l) 2447)
            d   (- l (/ (* 2447 j) 80))
            l   (/ j 11)
            m   (- (+ j 2) (* 12 l))
            a   (+ (* 100 (- n 49)) i l)
            mins (fix (+ 0.5 (* fr 1440.0))))
      (if (> mins 1439) (setq mins 1439))
      (strcat (itoa a) "-" (cdib:2d m) "-" (cdib:2d d) " "
              (cdib:2d (/ mins 60)) ":" (cdib:2d (rem mins 60))))
    ""))

;; TDINDWG (días) -> "3 h 05 min".
(defun cdib:duracion (dias / mins)
  (if (numberp dias)
    (progn
      (setq mins (cdib:redondear (* dias 1440.0)))
      (if (>= mins 60)
        (strcat (itoa (/ mins 60)) " h " (cdib:2d (rem mins 60)) " min")
        (strcat (itoa mins) " min")))
    ""))

;; Ordena cadenas CONSERVANDO duplicados. vl-sort puede eliminar
;; elementos repetidos, y aquí los repetidos importan (diez líneas de
;; 50 mm no son una). Se añade un sufijo único, se ordena y se quita.
;; '#' es menor que cualquier cifra o letra, así que el orden de los
;; valores sin sufijo es el mismo que el de las cadenas con sufijo.
(defun cdib:ordenar (lst / i)
  (setq i 0)
  (mapcar '(lambda (s) (substr s 1 (vl-string-position 35 s nil T)))
          (vl-sort (mapcar '(lambda (s) (strcat s "#" (itoa (setq i (1+ i))))) lst)
                   '<)))

;; Cuántos elementos comparten dos listas ORDENADAS (multiconjunto).
(defun cdib:comunes (a b / n)
  (setq n 0)
  (while (and a b)
    (cond ((= (car a) (car b)) (setq n (1+ n) a (cdr a) b (cdr b)))
          ((< (car a) (car b)) (setq a (cdr a)))
          (T (setq b (cdr b)))))
  n)

;; a menos b, ambas ORDENADAS (multiconjunto: quita una vez cada una).
(defun cdib:restar (a b / r)
  (while a
    (cond ((or (null b) (< (car a) (car b))) (setq r (cons (car a) r) a (cdr a)))
          ((= (car a) (car b)) (setq a (cdr a) b (cdr b)))
          (T (setq b (cdr b)))))
  (reverse r))

;; Similitud de Jaccard de dos multiconjuntos ordenados: 0..1.
(defun cdib:jaccard (a b / c u)
  (setq c (cdib:comunes a b)
        u (- (+ (length a) (length b)) c))
  (if (> u 0) (/ (float c) u) 0.0))

(defun cdib:mediana (nums)
  (if nums (nth (nth (/ (length nums) 2) (vl-sort-i nums '<)) nums)))

;; Handle hexadecimal con ceros a la izquierda: así el orden de texto es
;; el orden numérico, que es el orden en que se crearon las entidades.
(defun cdib:pad (h)
  (while (< (strlen h) 16) (setq h (strcat "0" h)))
  h)

(defun cdib:mismo-archivo-p (a b)
  (and (= (type a) 'STR) (= (type b) 'STR) (= (strcase a) (strcase b))))

(defun cdib:carpeta-temp (/ t1)
  (setq t1 (getenv "TEMP"))
  (if (not t1) (setq t1 (getvar "TEMPPREFIX")))
  (vl-string-right-trim "\\/" t1))

;; ¿Se puede escribir en UTF-8? (AutoCAD 2021+ con LISPSYS 1/2).
(defun cdib:utf8-disponible-p (/ ruta f)
  (setq ruta (strcat (cdib:carpeta-temp) "\\cdib_prueba_utf8.txt"))
  (setq f (vl-catch-all-apply 'open (list ruta "w" "utf8-bom")))
  (if (and f (not (vl-catch-all-error-p f)))
    (progn (close f) (vl-file-delete ruta) T)
    nil))

(defun cdib:escribir (ruta lineas utf8 / f)
  (setq f (if utf8
            (vl-catch-all-apply 'open (list ruta "w" "utf8-bom"))
            (open ruta "w")))
  (if (and f (not (vl-catch-all-error-p f)))
    (progn (foreach l lineas (write-line l f)) (close f) T)
    nil))

(defun cdib:abrir-externo (ruta / sh r)
  (setq r (cdib:intentar
            '(lambda ()
               (setq sh (vlax-create-object "Shell.Application"))
               (vlax-invoke-method sh 'ShellExecute ruta)
               (vlax-release-object sh))))
  (if (vl-catch-all-error-p r)
    (vl-catch-all-apply 'startapp (list "explorer" (strcat "\"" ruta "\"")))))


;;;=====================================================================
;;; Elegir los archivos
;;;=====================================================================

(defun cdib:elegir-carpeta (/ sh f r)
  ;; Diálogo de carpetas de Windows (Shell.Application). hwnd = 0: el
  ;; diálogo puede salir detrás de AutoCAD; mire la barra de tareas.
  (setq r (cdib:intentar
            '(lambda ()
               (setq sh (vlax-create-object "Shell.Application"))
               (setq f (vlax-invoke-method sh 'BrowseForFolder 0
                         (cdib:txt "Carpeta con las entregas (.dwg)") 1))
               (if f (vlax-get-property (vlax-get-property f 'Self) 'Path)))))
  (if sh (vl-catch-all-apply 'vlax-release-object (list sh)))
  (cond ((vl-catch-all-error-p r)
         ;; Respaldo: elegir un DWG cualquiera de la carpeta.
         (setq f (getfiled (cdib:txt "Elija cualquier dibujo de la carpeta") "" "dwg" 0))
         (if f (vl-filename-directory f)))
        ((= (type r) 'STR) r)
        (T nil)))

(defun cdib:listar-dwg (carpeta sub / r)
  (foreach f (vl-directory-files carpeta "*.dwg" 1)
    (if (not (wcmatch f "~*"))
      (setq r (cons (strcat carpeta "\\" f) r))))
  (if sub
    (foreach d (vl-directory-files carpeta nil -1)
      (if (and (not (member d '("." "..")))
               (not (member (strcase d) cdib:EXCLUIR_CARPETAS)))
        (setq r (append (reverse (cdib:listar-dwg (strcat carpeta "\\" d) sub)) r)))))
  (reverse r))

(defun cdib:elegir-archivos (/ modo carpeta l f)
  (initget "Carpeta Archivos")
  (setq modo (getkword "\nComparar [Carpeta/Archivos] <Carpeta>: "))
  (if (= modo "Archivos")
    (progn
      (cdib:msg "Elija los dibujos uno a uno; Cancelar para terminar.")
      (while (setq f (getfiled (strcat "Dibujo " (itoa (1+ (length l)))
                                       (cdib:txt " (Cancelar = terminar)"))
                               (if f (strcat (vl-filename-directory f) "\\") "") "dwg" 0))
        (if (not (vl-some '(lambda (x) (cdib:mismo-archivo-p x f)) l))
          (setq l (cons f l))))
      (reverse l))
    (progn
      (setq carpeta (cdib:elegir-carpeta))
      (if carpeta (cdib:listar-dwg (vl-string-right-trim "\\/" carpeta)
                                   cdib:INCLUIR_SUBCARPETAS)))))


;;;=====================================================================
;;; Abrir y cerrar sin tocar nada
;;;=====================================================================

;; Documento ya abierto en el editor con esa ruta (no se cierra nunca).
(defun cdib:doc-abierto (ruta / r)
  (vlax-for d (vla-get-Documents (vlax-get-acad-object))
    (if (cdib:mismo-archivo-p (cdib:prop d 'FullName) ruta) (setq r d)))
  r)

(defun cdib:abrir-solo-lectura (ruta / r)
  (setq r (vl-catch-all-apply 'vla-open
            (list (vla-get-Documents (vlax-get-acad-object)) ruta :vlax-true)))
  (if (or (null r) (vl-catch-all-error-p r)) nil
    (progn (setq *cdib-abiertos* (cons r *cdib-abiertos*)) r)))

(defun cdib:cerrar-sin-guardar (doc)
  (vl-catch-all-apply 'vla-close (list doc :vlax-false))
  (setq *cdib-abiertos* (vl-remove doc *cdib-abiertos*)))

;; Crea un AxDbDocument. El número de versión del ProgID sale de ACADVER
;; ("25.0s (LMS Tech)" -> 25); si falla se prueban vecinos y el ProgID
;; sin versión. El primero que funciona se recuerda para la tanda.
(defun cdib:crear-dbx (/ v cands o r)
  (setq v (atoi (getvar "ACADVER")))
  (setq cands (if *cdib-progid* (list *cdib-progid*)
                (list (strcat "ObjectDBX.AxDbDocument." (itoa v))
                      (strcat "ObjectDBX.AxDbDocument." (itoa (1+ v)))
                      (strcat "ObjectDBX.AxDbDocument." (itoa (1- v)))
                      "ObjectDBX.AxDbDocument")))
  (foreach c cands
    (if (not o)
      (progn
        (setq r (vl-catch-all-apply 'vla-getinterfaceobject
                                    (list (vlax-get-acad-object) c)))
        (if (and r (not (vl-catch-all-error-p r)))
          (setq o r *cdib-progid* c)))))
  o)

(defun cdib:soltar (o)
  (if (and o (= (type o) 'VLA-OBJECT) (not (vlax-object-released-p o)))
    (vl-catch-all-apply 'vlax-release-object (list o))))


;;;=====================================================================
;;; La huella
;;;=====================================================================

;; Variables de cabecera que se leen. Todas están en la sección HEADER
;; del formato DWG/DXF y viajan dentro del archivo.
(setq cdib:VARIABLES
  '("FINGERPRINTGUID"  ; se graba al CREAR el dibujo y no cambia: el ADN
    "VERSIONGUID"      ; cambia cada vez que se guarda modificado: la versión
    "TDCREATE"         ; fecha/hora local de creación (juliana)
    "TDUCREATE"        ; la misma en UTC
    "TDUPDATE"         ; último guardado, local
    "TDUUPDATE"        ; último guardado, UTC
    "TDINDWG"          ; tiempo total de edición, en días
    "HANDSEED"))       ; siguiente handle libre: cuánto se ha creado (y borrado)

(defun cdib:poner (rec clave valor) (cons (cons clave valor) rec))

;; Cabecera leída de un Document (vía ABRIR o dibujo ya abierto).
(defun cdib:cabecera-doc (doc rec)
  (foreach v cdib:VARIABLES
    (setq rec (cdib:poner rec v (cdib:var doc v))))
  rec)

;; Cabecera leída con accoreconsole (vía DBX). La consola no tiene
;; ActiveX pero sí getvar: el guion escribe NOMBRE=valor en un archivo
;; de texto y una línea FIN al acabar, que es lo que se espera aquí.
;; Se lanza con cmd /c y la salida a un registro, oculta y sin esperar
;; (un Run con espera dejaría AutoCAD colgado si la consola se queda
;; esperando una respuesta); se espera a la línea FIN con un límite.
(defun cdib:cabecera-consola (ruta rec n / exe tmp scr out rutaReg f lin p t0 ok sh)
  ;; Está junto a acad.exe (Application.Path) en AutoCAD completo.
  (setq exe (findfile (strcat (vl-string-right-trim "\\"
                                (cond ((cdib:prop (vlax-get-acad-object) 'Path)) ("")))
                              "\\accoreconsole.exe")))
  (if (not exe)
    (cdib:poner rec "AVISO_CAB" "no se encontr&oacute; accoreconsole.exe")
    (progn
      (setq tmp (cdib:carpeta-temp)
            scr (strcat tmp "\\cdib_cab_" (itoa n) ".scr")
            out (strcat tmp "\\cdib_cab_" (itoa n) ".txt")
            rutaReg (strcat tmp "\\cdib_cab_" (itoa n) ".log"))
      (if (findfile out) (vl-file-delete out))
      (cdib:escribir scr
        (list
          (strcat "(progn (setq cdibf (open \"" (vl-string-translate "\\" "/" out) "\" \"w\"))"
                  " (foreach cdibv (quote ("
                  (apply 'strcat (mapcar '(lambda (v) (strcat "\"" v "\" ")) cdib:VARIABLES))
                  "))"
                  " (write-line (strcat cdibv \"=\" ((lambda (x) (cond ((= (type x) (quote STR)) x)"
                  " ((= (type x) (quote REAL)) (rtos x 2 12)) ((= (type x) (quote INT)) (itoa x)) (T \"\")))"
                  " (getvar cdibv))) cdibf))"
                  " (write-line \"FIN\" cdibf) (close cdibf) (princ))")
          "_.QUIT"
          "_Y")
        nil)
      (setq ok (cdib:intentar
                 '(lambda ()
                    (setq sh (vlax-create-object "WScript.Shell"))
                    (vlax-invoke-method sh 'Run
                      (strcat "cmd /c \"\"" exe "\" /i \"" ruta "\" /s \"" scr
                              "\" /readonly > \"" rutaReg "\" 2>&1\"")
                      0 :vlax-false))))
      (cdib:soltar sh)
      (if (vl-catch-all-error-p ok)
        (cdib:poner rec "AVISO_CAB" "no se pudo lanzar accoreconsole")
        (progn
          ;; Espera activa a la línea FIN (AutoLISP no tiene sleep).
          (setq t0 (getvar "MILLISECS") ok nil)
          (while (and (not ok) (< (- (getvar "MILLISECS") t0) cdib:CONSOLA_ESPERA_MS))
            (if (and (findfile out) (setq f (open out "r")))
              (progn
                (while (setq lin (read-line f)) (if (= lin "FIN") (setq ok T)))
                (close f))))
          (if (not ok)
            (cdib:poner rec "AVISO_CAB" "la consola no termin&oacute; a tiempo")
            (progn
              (setq f (open out "r"))
              (while (setq lin (read-line f))
                (if (setq p (vl-string-search "=" lin))
                  (setq rec (cdib:poner rec (substr lin 1 p)
                              ((lambda (nombre valor)
                                 (cond ((= valor "") nil)
                                       ((wcmatch nombre "TD*") (atof valor))
                                       (T valor)))
                               (substr lin 1 p) (substr lin (+ p 2)))))))
              (close f)
              (vl-file-delete out)
              (vl-file-delete scr)
              (vl-file-delete rutaReg)
              rec)))))))

;; SummaryInfo (DWGPROPS). Document la tiene; en AxDbDocument se prueba
;; también a través de su Database.
(defun cdib:resumen (obj rec / si)
  (setq si (cdib:prop obj 'SummaryInfo))
  (if (not si) (setq si (cdib:prop (cdib:prop obj 'Database) 'SummaryInfo)))
  (foreach par '(("AUTOR" . Author) ("GUARDADOPOR" . LastSavedBy)
                 ("TITULO" . Title) ("ASUNTO" . Subject)
                 ("CLAVES" . Keywords) ("COMENTARIOS" . Comments))
    (setq rec (cdib:poner rec (car par)
                (if si ((lambda (v) (if (= (type v) 'STR) (vl-string-trim " " v) ""))
                        (cdib:prop si (cdr par)))
                    ""))))
  rec)

;; Nombres propios: capas, estilos de cota, estilos de texto y bloques.
;; Son "proceso": cada persona bautiza sus capas a su manera; dos
;; entregas con las mismas capas raras («cotas2», «ejes_bis») salieron
;; probablemente del mismo archivo. Se quitan los nombres por defecto,
;; los bloques anónimos (*U, *D...) y los internos que empiezan por _.
(defun cdib:nombres (obj / l n)
  (foreach par '(("C:" . Layers) ("D:" . DimStyles) ("T:" . TextStyles))
    (cdib:intentar
      '(lambda ()
         (vlax-for it (vlax-get-property obj (cdr par))
           (setq n (cdib:prop it 'Name))
           (if (and (= (type n) 'STR)
                    (not (member (strcase n) cdib:NOMBRES_DEFECTO)))
             (setq l (cons (strcat (car par) (strcase n)) l)))))))
  (cdib:intentar
    '(lambda ()
       (vlax-for b (vlax-get-property obj 'Blocks)
         (setq n (cdib:prop b 'Name))
         (if (and (= (type n) 'STR)
                  (/= (cdib:prop b 'IsLayout) :vlax-true)
                  (not (wcmatch n "`**,_*")))
           (setq l (cons (strcat "B:" (strcase n)) l))))))
  (vl-sort l '<))   ; conjunto: aquí sí sobran los repetidos

;; Medida intrínseca de una entidad: lo que no cambia al MOVER ni al
;; GIRAR (longitud, radio, valor de cota, texto). Devuelve
;; (clave . medidas), donde medidas es una lista de (código . valor):
;;   L longitud, R radio, E semiejes de elipse, D cota lineal/radial,
;;   A cota angular (en radianes; no cambia al escalar).
(defun cdib:medida (e on / d v v2 tx)
  (setq d cdib:DECIMALES)
  (cond
    ((member on '("AcDbLine" "AcDbPolyline" "AcDb2dPolyline" "AcDb3dPolyline"))
     (setq v (cdib:prop e 'Length))
     (if (numberp v) (cons (cdib:num v d) (list (cons "L" v))) (cons "" nil)))
    ((= on "AcDbCircle")
     (setq v (cdib:prop e 'Radius))
     (if (numberp v) (cons (cdib:num v d) (list (cons "R" v))) (cons "" nil)))
    ((= on "AcDbArc")
     (setq v (cdib:prop e 'Radius) v2 (cdib:prop e 'ArcLength))
     (cons (strcat (cdib:num v d) "/" (cdib:num v2 d))
           (append (if (numberp v) (list (cons "R" v)))
                   (if (numberp v2) (list (cons "L" v2))))))
    ((= on "AcDbEllipse")
     (setq v (cdib:prop e 'MajorRadius) v2 (cdib:prop e 'MinorRadius))
     (cons (strcat (cdib:num v d) "/" (cdib:num v2 d))
           (append (if (numberp v) (list (cons "E" v)))
                   (if (numberp v2) (list (cons "E" v2))))))
    ((wcmatch on "AcDb*Dimension*")
     ;; Una cota cuyo texto se ha tecleado encima (TextOverride) es una
     ;; rareza que dos personas no repiten por casualidad: va a la clave.
     (setq v (cdib:prop e 'Measurement) tx (cdib:prop e 'TextOverride))
     (cons (strcat (cdib:num v d) (if (and (= (type tx) 'STR) (/= tx "")) (strcat "/" tx) ""))
           (if (numberp v) (list (cons (if (wcmatch on "*Angular*") "A" "D") v)))))
    ((member on '("AcDbText" "AcDbMText" "AcDbAttributeDefinition"))
     ;; El texto entra en la clave de handle pero no en la bolsa de
     ;; medidas: el cajetín lo escribe igual toda la clase.
     (setq tx (cdib:prop e 'TextString) v (cdib:prop e 'Height))
     (cons (strcat (if (= (type tx) 'STR) tx "") "/" (cdib:num v d)) nil))
    ((= on "AcDbBlockReference")
     (setq tx (cdib:prop e 'EffectiveName) v (cdib:prop e 'XScaleFactor))
     (if (/= (type tx) 'STR) (setq tx (cdib:prop e 'Name)))
     (cons (strcat (if (= (type tx) 'STR) tx "") "/" (cdib:num v d)) nil))
    ((= on "AcDbHatch")
     (setq tx (cdib:prop e 'PatternName) v (cdib:prop e 'Area))
     (cons (strcat (if (= (type tx) 'STR) tx "") "/" (cdib:num v d)) nil))
    (T (cons "" nil))))

;; Recorre todas las presentaciones (Modelo y cada layout) y devuelve los
;; registros (clave tipo medidas) de cada entidad, más el recuento.
;; clave = handle|tipo|medida. Los handles se asignan en orden de
;; creación y SE CONSERVAN al guardar, Guardar como, copiar el archivo,
;; renombrarlo y (hipótesis) exportar a DXF y reabrir; NO se conservan
;; al copiar y pegar a un dibujo nuevo ni con WBLOCK. Por eso una
;; entidad con el mismo handle, el mismo tipo y la misma medida en dos
;; entregas es un indicio muy fuerte: salió del mismo archivo.
;; Se excluyen las ventanas gráficas (AcDbViewport): las trae la
;; plantilla con el mismo handle en todos los dibujos.
(defun cdib:entidades (obj rec / regs n trunc on h med)
  (setq n 0)
  (cdib:intentar
    '(lambda ()
       (vlax-for blk (vlax-get-property obj 'Blocks)
         (if (= (cdib:prop blk 'IsLayout) :vlax-true)
           (vlax-for e blk
             (if (>= n cdib:MAX_ENTIDADES)
               (setq trunc T)
               (cdib:intentar
                 '(lambda ()
                    (setq on (cdib:prop e 'ObjectName)
                          h  (cdib:prop e 'Handle))
                    (if (and (= (type on) 'STR) (= (type h) 'STR)
                             (/= on "AcDbViewport"))
                      (progn
                        (setq med (cdib:medida e on)
                              n (1+ n))
                        (setq regs
                          (cons (list (strcat (cdib:pad h) "|" (cdib:tipo-corto on) "|" (car med))
                                      (cdib:tipo-corto on)
                                      (cdr med))
                                regs))))))))))))
  (setq rec (cdib:poner rec "N" n))
  (setq rec (cdib:poner rec "TRUNCADO" trunc))
  (cdib:poner rec "REG" (vl-sort regs '(lambda (a b) (< (car a) (car b))))))

(defun cdib:tipo-corto (on)
  (if (wcmatch on "AcDb*") (substr on 5) on))

;; Todo lo que se lee de un objeto con contenido (Document o AxDbDocument).
(defun cdib:contenido (obj rec)
  (setq rec (cdib:resumen obj rec))
  (setq rec (cdib:poner rec "NOMBRES" (cdib:nombres obj)))
  (cdib:entidades obj rec))

;; Huella de un archivo. Devuelve una lista de asociación.
(defun cdib:huella (ruta n / rec doc dbx r)
  (setq rec (list (cons "ARCHIVO" ruta)
                  (cons "NOMBRE" (strcat (vl-filename-base ruta) (vl-filename-extension ruta)))
                  (cons "TAMANO" (vl-file-size ruta))))
  (cond
    ;; 1. Ya abierto en el editor: se lee tal cual y no se cierra.
    ((setq doc (cdib:doc-abierto ruta))
     (setq rec (cdib:poner rec "METODO" "ya abierto"))
     (setq rec (cdib:cabecera-doc doc rec))
     (cdib:contenido doc rec))
    ;; 2. Vía ABRIR: solo lectura, invisible no se puede (AutoCAD no
    ;;    abre documentos ocultos), se cierra sin guardar.
    ((and (= cdib:METODO "ABRIR") (= (getvar "SDI") 0)
          (setq doc (cdib:abrir-solo-lectura ruta)))
     (setq rec (cdib:poner rec "METODO" "abrir"))
     (setq rec (cdib:cabecera-doc doc rec))     ; primero: TDINDWG corre mientras está abierto
     (setq r (vl-catch-all-apply 'cdib:contenido (list doc rec)))
     (cdib:cerrar-sin-guardar doc)
     (if (vl-catch-all-error-p r)
       (cdib:poner rec "ERROR" (vl-catch-all-error-message r))
       r))
    ;; 3. Vía DBX (o respaldo de la 2).
    (T
     (setq dbx (cdib:crear-dbx))
     (cond
       ((not dbx)
        (cdib:poner rec "ERROR" "no se pudo crear ObjectDBX ni abrir el dibujo"))
       ((vl-catch-all-error-p (setq r (vl-catch-all-apply 'vla-open (list dbx ruta))))
        (cdib:soltar dbx)
        (cdib:poner rec "ERROR" (strcat "no se pudo abrir: " (vl-catch-all-error-message r))))
       (T
        (setq r (vl-catch-all-apply 'cdib:contenido (list dbx rec)))
        (cdib:soltar dbx)
        (if (vl-catch-all-error-p r)
          (cdib:poner rec "ERROR" (vl-catch-all-error-message r))
          (progn
            (setq rec r)
            (if cdib:CABECERA_POR_CONSOLA
              (progn
                (setq rec (cdib:poner rec "METODO" "dbx + consola"))
                (cdib:cabecera-consola ruta rec n))
              (cdib:poner rec "METODO" "dbx (sin cabecera)")))))))))

;; Prepara una huella para comparar: descuenta el archivo base y deja
;; listas ordenadas. Libera los registros crudos (memoria).
;;   KEYS  claves handle|tipo|medida propias (sin las del base)
;;   NP    número de entidades propias
;;   SEQ   secuencia comprimida de tipos en orden de handle
;;   BOLSA medidas redondeadas (sin las del base), con repetidos
;;   PROP  las mismas divididas por la mediana de longitudes
;;   NOMS  nombres propios (sin los del base)
(defun cdib:preparar (rec base / regs bolsa ref prev k seq tramos codigos lon)
  (setq regs (cdib:g rec "REG"))
  ;; quitar las entidades que vienen tal cual del archivo base
  (if base (setq regs (cdib:filtrar-regs regs (cdib:g base "KEYS"))))
  (setq rec (cdib:poner rec "KEYS" (mapcar 'car regs)))
  (setq rec (cdib:poner rec "NP" (length regs)))
  ;; secuencia de tipos: LINE*12 CIRCLE*2 ... en orden de creación
  (setq k 0)
  (foreach r regs
    (if (= (cadr r) prev) (setq k (1+ k))
      (progn
        (if prev (setq seq (cons (strcat prev "*" (itoa k)) seq)))
        (setq prev (cadr r) k 1))))
  (if prev (setq seq (cons (strcat prev "*" (itoa k)) seq)))
  (setq rec (cdib:poner rec "SEQ" (reverse seq)))
  ;; bolsa de medidas de TODAS las entidades (también las del base que
  ;; el alumno movió o redibujó), menos la bolsa del base
  (foreach r (cdib:g rec "REG")
    (foreach m (caddr r)
      (setq bolsa (cons (strcat (car m) ":" (cdib:num (cdr m) cdib:DECIMALES)) bolsa))))
  (setq bolsa (cdib:ordenar bolsa))
  (if base (setq bolsa (cdib:restar bolsa (cdib:g base "BOLSA"))))
  (setq rec (cdib:poner rec "BOLSA" bolsa))
  ;; proporciones: cada medida entre la mediana de las longitudes (o de
  ;; los radios, o de las cotas). Sobrevive a ESCALAR el dibujo entero.
  ;; Se usa la mediana y no la máxima porque una línea larga añadida o
  ;; borrada cambia la máxima pero apenas mueve la mediana.
  (foreach c '("L" "R" "D" "E")
    (if (not ref)
      (progn
        (setq lon nil)
        (foreach s bolsa (if (= (substr s 1 1) c) (setq lon (cons (atof (substr s 3)) lon))))
        (setq ref (cdib:mediana lon))
        (if (and ref (<= ref 1e-9)) (setq ref nil)))))
  (setq rec (cdib:poner rec "PROP"
              (if ref
                (cdib:ordenar
                  (mapcar '(lambda (s)
                             (if (= (substr s 1 1) "A")
                               (strcat "A:" (cdib:num (atof (substr s 3)) cdib:DECIMALES_PROP))
                               (strcat "P:" (cdib:num (/ (atof (substr s 3)) ref) cdib:DECIMALES_PROP))))
                          bolsa)))))
  ;; nombres propios
  (setq rec (cdib:poner rec "NOMS"
              (if base (cdib:restar (cdib:g rec "NOMBRES") (cdib:g base "NOMBRES"))
                (cdib:g rec "NOMBRES"))))
  ;; los registros crudos ya no hacen falta
  (subst (cons "REG" nil) (assoc "REG" rec) rec))

(defun cdib:filtrar-regs (regs bk / r)
  (while regs
    (cond ((or (null bk) (< (caar regs) (car bk))) (setq r (cons (car regs) r) regs (cdr regs)))
          ((= (caar regs) (car bk)) (setq regs (cdr regs) bk (cdr bk)))
          (T (setq bk (cdr bk)))))
  (reverse r))


;;;=====================================================================
;;; Puntuar una pareja
;;;=====================================================================

;; ¿Mismo texto no vacío en las dos, y distinto del archivo base?
;; Lo que comparten con el base no cuenta: viene del docente.
(defun cdib:coinciden (a b clave / va vb vz)
  (setq va (cdib:g a clave) vb (cdib:g b clave))
  ;; Fechas julianas con 6 decimales: una millonésima de día son 0,09 s.
  ;; Más decimales harían depender la igualdad de cómo se leyó el valor
  ;; (ActiveX o consola, que lo devuelve como texto).
  (if (numberp va) (setq va (cdib:num va 6)))
  (if (numberp vb) (setq vb (cdib:num vb 6)))
  (and (= (type va) 'STR) (= (type vb) 'STR) (/= va "")
       (= (strcase va) (strcase vb))
       (not (and *cdib-base*
                 (setq vz (cdib:g *cdib-base* clave))
                 (progn (if (numberp vz) (setq vz (cdib:num vz 6))) T)
                 (= (type vz) 'STR)
                 (= (strcase vz) (strcase va))))))

;; Devuelve (puntos . motivos). Los motivos van en HTML.
(defun cdib:puntuar (a b / p m na nb c f j jg jp pg pp)
  (setq p 0)

  ;; ---- identidad: lo que el archivo arrastra de su origen ----
  ;; VERSIONGUID igual: no solo el mismo origen, el mismo archivo tal
  ;; cual (copiado o renombrado sin volver a guardarlo con cambios).
  (if (cdib:coinciden a b "VERSIONGUID")
    (setq p (+ p cdib:P_VERSION)
          m (cons "<b>MISMO VERSIONGUID</b> &mdash; es el mismo archivo, copiado o renombrado sin cambios" m)))
  ;; FINGERPRINTGUID igual: se grabó al crear el dibujo y sobrevive a
  ;; copiar, renombrar y Guardar como. Equivale al ID interno de
  ;; Inventor: dos dibujos creados por separado no lo comparten.
  (if (cdib:coinciden a b "FINGERPRINTGUID")
    (setq p (+ p cdib:P_FINGERPRINT)
          m (cons "<b>MISMO FINGERPRINTGUID</b> &mdash; un dibujo sali&oacute; del otro (o de un mismo archivo)" m)))
  ;; Misma fecha de creación al segundo. Mismo origen; pero ojo: una
  ;; plantilla .dwg repartida (no .dwt) también la produce.
  (if (cdib:coinciden a b "TDCREATE")
    (setq p (+ p cdib:P_CREACION)
          m (cons (strcat "misma fecha de creaci&oacute;n (" (cdib:fecha (cdib:g a "TDCREATE")) ")") m)))

  ;; ---- handles: la prueba fuerte del contenido ----
  ;; Fracción sobre el dibujo MÁS PEQUEÑO: si B copió A entero y añadió
  ;; cosas, «casi todo A está en B» es lo que importa. Dos dibujos
  ;; independientes que empiezan de la misma plantilla .dwt arrancan con
  ;; el mismo HANDSEED y pueden coincidir en las primeras entidades si
  ;; dibujan lo mismo en el mismo orden; en cuanto uno deshace, borra o
  ;; dibuja algo de más, los handles se desplazan y dejan de coincidir.
  ;; Por eso pesa 70 y no 100: un 100 % llega a ámbar, no a rojo solo.
  (setq na (cdib:g a "NP") nb (cdib:g b "NP"))
  (if (and na nb (>= (min na nb) cdib:MIN_ENT_HANDLES))
    (progn
      (setq c (cdib:comunes (cdib:g a "KEYS") (cdib:g b "KEYS")))
      (if (>= c cdib:MIN_COMUNES)
        (setq f (/ (float c) (min na nb))
              p (+ p (cdib:redondear (* f cdib:P_HANDLES)))
              m (cons (strcat "<b>" (itoa c) " de " (itoa (min na nb))
                              " entidades</b> con el mismo handle, tipo y medida ("
                              (cdib:pct f) ")") m)))))

  ;; ---- proceso: el orden en que se dibujó ----
  ;; Dos personas que dibujan el mismo plano por su cuenta rara vez lo
  ;; hacen en el mismo orden de tipos. Se exige un mínimo de tramos: doce
  ;; líneas seguidas («Line*12») las dibuja cualquiera.
  (if (and (>= (length (cdib:g a "SEQ")) cdib:SEQ_MIN_TRAMOS)
           (equal (cdib:g a "SEQ") (cdib:g b "SEQ")))
    (setq p (+ p cdib:P_SECUENCIA)
          m (cons (strcat "misma secuencia de tipos de entidad en orden de creaci&oacute;n ("
                          (itoa (length (cdib:g a "SEQ"))) " tramos)") m)))

  ;; ---- geometría: lo que el enunciado ya impone ----
  ;; Medidas iguales son LO ESPERABLE si toda la clase dibuja la misma
  ;; pieza. Por eso pesan poco. Se toma la mayor de las dos lecturas
  ;; (tal cual / en proporción) para no contar dos veces lo mismo.
  (if (and (>= (length (cdib:g a "BOLSA")) cdib:GEOM_MIN_MEDIDAS)
           (>= (length (cdib:g b "BOLSA")) cdib:GEOM_MIN_MEDIDAS))
    (progn
      (setq jg (cdib:jaccard (cdib:g a "BOLSA") (cdib:g b "BOLSA"))
            jp (cdib:jaccard (cdib:g a "PROP") (cdib:g b "PROP"))
            pg (cdib:redondear (* jg cdib:P_GEOMETRIA))
            pp (cdib:redondear (* jp cdib:P_PROPORCIONES)))
      (cond ((and (>= pg pp) (> pg 0))
             (setq p (+ p pg)
                   m (cons (strcat "medidas coincidentes: " (cdib:pct jg)
                                   " (esperable si dibujan la misma pieza)") m)))
            ((> pp 0)
             (setq p (+ p pp)
                   m (cons (strcat "mismas proporciones: " (cdib:pct jp)
                                   " frente a " (cdib:pct jg)
                                   " de medidas &mdash; posible copia ESCALADA") m))))))

  ;; ---- nombres propios ----
  (if (>= (+ (length (cdib:g a "NOMS")) (length (cdib:g b "NOMS"))) 2)
    (progn
      (setq j (cdib:jaccard (cdib:g a "NOMS") (cdib:g b "NOMS")))
      (if (> (cdib:redondear (* j cdib:P_NOMBRES)) 0)
        (setq p (+ p (cdib:redondear (* j cdib:P_NOMBRES)))
              m (cons (strcat "capas, estilos y bloques propios en com&uacute;n: " (cdib:pct j)
                              " (" (itoa (cdib:comunes (cdib:g a "NOMS") (cdib:g b "NOMS"))) ")") m)))))

  ;; ---- metadatos de DWGPROPS ----
  (if (cdib:coinciden a b "AUTOR")
    (setq p (+ p cdib:P_AUTOR)
          m (cons (strcat "mismo Autor (" (cdib:esc (cdib:g a "AUTOR")) ")") m)))
  ;; "Guardado por" es la cuenta de Windows (LOGINNAME): en un aula con
  ;; cuenta común lo comparte todo el mundo. Pesa poco por eso.
  (if (cdib:coinciden a b "GUARDADOPOR")
    (setq p (+ p cdib:P_GUARDADO)
          m (cons (strcat "mismo &laquo;Guardado por&raquo; (" (cdib:esc (cdib:g a "GUARDADOPOR"))
                          ") &mdash; d&eacute;bil si el aula usa una cuenta com&uacute;n") m)))
  (if (or (cdib:coinciden a b "TITULO") (cdib:coinciden a b "ASUNTO")
          (cdib:coinciden a b "CLAVES") (cdib:coinciden a b "COMENTARIOS"))
    (setq p (+ p cdib:P_RESUMEN)
          m (cons "mismo T&iacute;tulo, Asunto, Palabras clave o Comentarios" m)))

  (cons (min p 100) (reverse m)))


;;;=====================================================================
;;; Anomalías de un dibujo solo
;;;=====================================================================

(defun cdib:anomalias (rec / l mins n)
  (setq n (cdib:g rec "N") mins (cdib:g rec "TDINDWG"))
  (if (numberp mins) (setq mins (* mins 1440.0)))
  ;; Pegar en un dibujo nuevo lo copiado de otro deja mucho contenido y
  ;; muy poco tiempo de edición (TDINDWG empieza en cero al crear).
  (if (and (numberp mins) n (>= n cdib:ANOM_MIN_ENT)
           (>= (/ n (max mins 1.0)) cdib:ANOM_ENT_POR_MIN))
    (setq l (cons (strcat (itoa n) " entidades en " (cdib:duracion (cdib:g rec "TDINDWG"))
                          " de edici&oacute;n (" (itoa (cdib:redondear (/ n (max mins 1.0))))
                          " por minuto) &mdash; posible copiar y pegar") l)))
  (if (and *cdib-base* (cdib:g rec "VERSIONGUID")
           (equal (cdib:g rec "VERSIONGUID") (cdib:g *cdib-base* "VERSIONGUID")))
    (setq l (cons "es el archivo base <b>sin modificar</b>" l)))
  (if (and *cdib-base* (= (cdib:g rec "NP") 0) (cdib:g rec "N"))
    (setq l (cons "no tiene ninguna entidad propia (todo viene del base)" l)))
  (if (and (numberp (cdib:g rec "TDCREATE")) (numberp (cdib:g rec "TDUPDATE"))
           (< (cdib:g rec "TDUPDATE") (cdib:g rec "TDCREATE")))
    (setq l (cons "&uacute;ltimo guardado anterior a la creaci&oacute;n (reloj cambiado o fechas manipuladas)" l)))
  (if (cdib:g rec "TRUNCADO")
    (setq l (cons (strcat "solo se leyeron las primeras " (itoa cdib:MAX_ENTIDADES) " entidades") l)))
  (if (cdib:g rec "AVISO_CAB")
    (setq l (cons (strcat "cabecera no le&iacute;da: " (cdib:g rec "AVISO_CAB")) l)))
  (reverse l))


;;;=====================================================================
;;; Informe
;;;=====================================================================

(defun cdib:unir (l sep / r)
  (foreach s l (setq r (if r (strcat r sep s) s)))
  (if r r ""))

(defun cdib:csv (s)
  (strcat "\"" (cdib:repl (cdib:txt (if (= (type s) 'STR) s (vl-princ-to-string s))) "\"" "\"\"") "\""))

(defun cdib:nivel (pt)
  (cond ((>= pt cdib:UMBRAL_ROJO) "rojo") ((>= pt cdib:UMBRAL_AMBAR) "ambar") (T "ok")))

(defun cdib:informe (recs parejas base rutaHtml rutaCsv utf8 avisos / h i fps grupos anom csv)
  (setq h (list
    "<!DOCTYPE html><html><head>"
    (if utf8 "<meta charset='utf-8'>" "<meta charset='windows-1252'>")
    "<title>Comparaci&oacute;n de dibujos de AutoCAD</title><style>"
    "body{font-family:Segoe UI,Arial,sans-serif;font-size:13px;margin:24px;color:#222}"
    "h1{font-size:20px} h2{font-size:16px;margin-top:28px;border-bottom:1px solid #ccc;padding-bottom:4px}"
    "table{border-collapse:collapse;width:100%;margin-top:8px}"
    "th,td{border:1px solid #ccc;padding:5px 7px;text-align:left;vertical-align:top}"
    "th{background:#eee}"
    "tr.rojo td{background:#ffd6d6} tr.ambar td{background:#fff0cc} tr.ok td{background:#f4f4f4}"
    ".mono{font-family:Consolas,monospace;font-size:11px}"
    ".nota{background:#f0f4ff;border-left:4px solid #4a6fd0;padding:10px 14px;margin-top:18px}"
    ".aviso{background:#fff4e0;border-left:4px solid #d08a1a;padding:10px 14px;margin-top:12px}"
    "</style></head><body>"
    "<h1>Comparaci&oacute;n de dibujos de AutoCAD</h1>"
    (strcat "<p>" (itoa (length recs)) " dibujos &middot; " (itoa (length parejas))
            " parejas listadas &middot; generado el " (cdib:fecha (getvar "DATE"))
            " &middot; AutoCAD " (cdib:esc (getvar "ACADVER")) "</p>")))
  (if base
    (setq h (append h (list (strcat "<p>Archivo base descontado: <b>" (cdib:esc (cdib:g base "NOMBRE"))
                                    "</b> (" (itoa (cdib:g base "N")) " entidades). Lo que viene de &eacute;l no punt&uacute;a.</p>")))))
  (foreach a avisos
    (setq h (append h (list (strcat "<div class='aviso'>" a "</div>")))))

  ;; ---- 1. dibujos ----
  (setq h (append h (list
    "<h2>1. Dibujos</h2><table><tr><th>#</th><th>Archivo</th><th>Lectura</th><th>FINGERPRINTGUID</th>"
    "<th>Creado</th><th>&Uacute;ltimo guardado</th><th>Tiempo de edici&oacute;n</th><th>Entidades (propias)</th>"
    "<th>Autor</th><th>Guardado por</th></tr>")))
  (setq i 0)
  (foreach r recs
    (setq i (1+ i))
    (setq h (append h (list (strcat
      "<tr><td>" (itoa i) "</td><td>" (cdib:esc (cdib:g r "NOMBRE"))
      (if (cdib:g r "ERROR") (strcat "<br><b>ERROR:</b> " (cdib:esc (cdib:g r "ERROR"))) "")
      "</td><td>" (cdib:esc (cdib:g r "METODO"))
      "</td><td class='mono'>" (cdib:esc (cdib:g r "FINGERPRINTGUID"))
      "</td><td>" (cdib:fecha (cdib:g r "TDCREATE"))
      "</td><td>" (cdib:fecha (cdib:g r "TDUPDATE"))
      "</td><td>" (cdib:duracion (cdib:g r "TDINDWG"))
      "</td><td>" (if (cdib:g r "N") (itoa (cdib:g r "N")) "")
      (if (and base (cdib:g r "NP")) (strcat " (" (itoa (cdib:g r "NP")) ")") "")
      "</td><td>" (cdib:esc (cdib:g r "AUTOR"))
      "</td><td>" (cdib:esc (cdib:g r "GUARDADOPOR")) "</td></tr>")))))
  (setq h (append h (list "</table>")))

  ;; ---- 2. parejas ----
  (setq h (append h (list "<h2>2. Parejas, de m&aacute;s a menos sospechosa</h2>")))
  (if (null parejas)
    (setq h (append h (list "<p>Ninguna pareja comparte nada que merezca informarse.</p>")))
    (progn
      (setq h (append h (list "<table><tr><th>Puntuaci&oacute;n</th><th>Dibujo A</th><th>Dibujo B</th><th>Indicios</th></tr>")))
      (foreach pr parejas
        (setq h (append h (list (strcat
          "<tr class='" (cdib:nivel (car pr)) "'><td><b>" (itoa (car pr)) "</b></td><td>"
          (cdib:esc (cdib:g (nth (cadr pr) recs) "NOMBRE")) "</td><td>"
          (cdib:esc (cdib:g (nth (caddr pr) recs) "NOMBRE")) "</td><td>"
          (cdib:unir (cadddr pr) "<br>") "</td></tr>")))))
      (setq h (append h (list "</table>")))))

  ;; ---- 3. GUID compartidos ----
  (setq h (append h (list "<h2>3. FINGERPRINTGUID presentes en m&aacute;s de un dibujo</h2>")))
  (foreach r recs
    (if (= (type (cdib:g r "FINGERPRINTGUID")) 'STR)
      (if (setq fps (assoc (cdib:g r "FINGERPRINTGUID") grupos))
        (setq grupos (subst (cons (car fps) (append (cdr fps) (list (cdib:g r "NOMBRE")))) fps grupos))
        (setq grupos (cons (list (cdib:g r "FINGERPRINTGUID") (cdib:g r "NOMBRE")) grupos)))))
  (setq fps nil)
  (foreach g (reverse grupos)
    (if (cddr g)
      (setq fps (cons (strcat "<tr><td class='mono'>" (cdib:esc (car g))
                              (if (and base (equal (car g) (cdib:g base "FINGERPRINTGUID"))) "<br>(el del archivo base)" "")
                              "</td><td>" (cdib:unir (mapcar 'cdib:esc (cdr g)) ", ") "</td></tr>") fps))))
  (setq h (append h (if fps
                      (append (list "<table><tr><th>FINGERPRINTGUID</th><th>Dibujos</th></tr>") (reverse fps) (list "</table>"))
                      (list "<p>Ninguno.</p>"))))

  ;; ---- 4. anomalías individuales ----
  (setq h (append h (list "<h2>4. Anomal&iacute;as de un dibujo solo</h2>")))
  (foreach r recs
    (if (setq i (cdib:anomalias r))
      (setq anom (cons (strcat "<tr><td>" (cdib:esc (cdib:g r "NOMBRE")) "</td><td>" (cdib:unir i "<br>") "</td></tr>") anom))))
  (setq h (append h (if anom
                      (append (list "<table><tr><th>Dibujo</th><th>Qu&eacute; llama la atenci&oacute;n</th></tr>") (reverse anom) (list "</table>"))
                      (list "<p>Ninguna.</p>"))))

  ;; ---- 5. cómo leer esto ----
  (setq h (append h (list
    "<div class='nota'><b>C&oacute;mo leer esto</b><br><br>"
    "<b>La puntuaci&oacute;n es un motivo para mirar, nunca un veredicto.</b> Compruebe qu&eacute; archivo de partida y qu&eacute; plantilla reparti&oacute; antes de concluir nada.<br><br>"
    "El <b>FINGERPRINTGUID</b> es el identificador que AutoCAD graba en el dibujo al crearlo. Sobrevive a copiar el archivo, "
    "renombrarlo y Guardar como. Que dos entregas lo compartan significa que salieron del mismo archivo; si ese archivo es una "
    "plantilla .dwg repartida por el docente, ind&iacute;quela como archivo base y deja de contar. El <b>VERSIONGUID</b> cambia "
    "cada vez que se guarda con cambios: si coincide, es literalmente el mismo archivo.<br><br>"
    "Los <b>handles</b> son el n&uacute;mero de serie que AutoCAD da a cada entidad en orden de creaci&oacute;n. Se conservan al "
    "guardar, copiar y renombrar, y se pierden al copiar y pegar a un dibujo nuevo. Muchas entidades con el mismo handle, el mismo "
    "tipo y la misma medida en dos entregas es un indicio fuerte. Pocas no: dos dibujos que empiezan de la misma plantilla .dwt "
    "comparten el contador de partida.<br><br>"
    "<b>Medidas y proporciones iguales</b> son justo lo esperable cuando toda la clase dibuja la misma pieza. Por s&iacute; solas "
    "no significan nada; importan cuando acompa&ntilde;an a los indicios de arriba. Las <b>proporciones</b> sirven para ver "
    "una copia escalada.<br><br>"
    "Un dibujo con <b>mucho contenido y muy poco tiempo de edici&oacute;n</b> (TDINDWG) suele ser un copiar y pegar a un dibujo "
    "nuevo, que borra GUID y handles. No dice de d&oacute;nde se copi&oacute;: compare sus medidas con las de los dem&aacute;s.<br><br>"
    "La lectura de cada dibujo no lo modifica: se abre en solo lectura y se cierra sin guardar."
    "</div></body></html>")))
  (cdib:escribir rutaHtml h utf8)

  ;; ---- CSV: una fila por pareja ----
  (setq csv (list (cdib:unir (mapcar 'cdib:csv
                    (list "Puntuacion" "Nivel" "Dibujo A" "Dibujo B" "FINGERPRINTGUID A" "FINGERPRINTGUID B" "Indicios"))
                  cdib:SEPARADOR_CSV)))
  (foreach pr parejas
    (setq csv (cons (cdib:unir
                      (list (itoa (car pr)) (cdib:nivel (car pr))
                            (cdib:csv (cdib:g (nth (cadr pr) recs) "NOMBRE"))
                            (cdib:csv (cdib:g (nth (caddr pr) recs) "NOMBRE"))
                            (cdib:csv (cdib:g (nth (cadr pr) recs) "FINGERPRINTGUID"))
                            (cdib:csv (cdib:g (nth (caddr pr) recs) "FINGERPRINTGUID"))
                            (cdib:csv (cdib:unir (cadddr pr) " / ")))
                      cdib:SEPARADOR_CSV)
                    csv)))
  (cdib:escribir rutaCsv (reverse csv) utf8))   ; reverse: cabecera primero


;;;=====================================================================
;;; Limpieza (también si se pulsa Esc a mitad)
;;;=====================================================================

(defun cdib:limpiar ()
  (foreach d *cdib-abiertos* (vl-catch-all-apply 'vla-close (list d :vlax-false)))
  (setq *cdib-abiertos* nil)
  (if *cdib-proxy* (vl-catch-all-apply 'setvar (list "PROXYNOTICE" *cdib-proxy*)))
  (setq *cdib-proxy* nil)
  (if *cdib-doc0* (vl-catch-all-apply 'vla-activate (list *cdib-doc0*)))
  (grtext -1 ""))


;;;=====================================================================
;;; Comando
;;;=====================================================================

(defun c:COMPARARDIBUJOS (/ *error* archivos rutaBase base recs r i j n pr parejas
                           fp0 nLeidos nActivo avisos sello rutaHtml rutaCsv utf8 sal)
  (defun *error* (msg)
    (cdib:limpiar)
    (if (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*EXIT*"))
      (princ (strcat "\nError: " msg)))
    (princ))

  (setq *cdib-abiertos* nil *cdib-base* nil *cdib-progid* nil
        *cdib-doc0* (vla-get-ActiveDocument (vlax-get-acad-object)))

  (if (and (= cdib:METODO "ABRIR") (/= (getvar "SDI") 0))
    (progn
      (cdib:msg "SDI=1: no se pueden abrir otros dibujos sin cerrar este. Se usa la v&iacute;a DBX.")
      (setq avisos (cons "SDI=1: se ley&oacute; por ObjectDBX + consola en lugar de abrir cada dibujo." avisos))))

  ;; ---- archivo base ----
  (setq rutaBase cdib:ARCHIVO_BASE)
  (if (and (not rutaBase) cdib:PREGUNTAR_BASE)
    (progn
      (initget "Si No")
      (if (= (getkword (cdib:txt "\n&iquest;Reparti&oacute; un DWG de partida (archivo base)? [Si/No] <No>: ")) "Si")
        (setq rutaBase (getfiled "Archivo base" "" "dwg" 0)))))
  (if (and rutaBase (not (findfile rutaBase)))
    (progn (cdib:msg (strcat "No existe el archivo base: " rutaBase)) (setq rutaBase nil)))

  ;; ---- entregas ----
  (setq archivos (cdib:elegir-archivos))
  (if rutaBase
    (setq archivos (vl-remove-if '(lambda (f) (cdib:mismo-archivo-p f rutaBase)) archivos)))
  (cond
    ((< (length archivos) 2)
     (cdib:msg "Hacen falta al menos dos dibujos."))
    ((> (length archivos) cdib:MAX_ARCHIVOS)
     (cdib:msg (strcat (itoa (length archivos)) " dibujos superan MAX_ARCHIVOS ("
                       (itoa cdib:MAX_ARCHIVOS) "). Ajuste la opci&oacute;n o elija menos.")))
    ((progn
       (setq n (length archivos))
       (initget "Si No")
       (= "No" (getkword (strcat "\n" (itoa n) " dibujos, " (itoa (/ (* n (1- n)) 2))
                                 (cdib:txt " parejas. &iquest;Continuar? [Si/No] <Si>: ")))))
     (princ "\nCancelado."))
    (T
     (if cdib:SILENCIAR_PROXY
       (progn (setq *cdib-proxy* (getvar "PROXYNOTICE"))
              (vl-catch-all-apply 'setvar (list "PROXYNOTICE" 0))))

     ;; ---- base primero ----
     (if rutaBase
       (progn
         (cdib:msg (strcat "Leyendo el archivo base: " rutaBase))
         (setq base (cdib:huella rutaBase 0))
         (if (cdib:g base "ERROR")
           (progn
             (setq avisos (cons (strcat "No se pudo leer el archivo base (" (cdib:esc (cdib:g base "ERROR"))
                                        "): no se ha descontado nada.") avisos))
             (setq base nil))
           (setq base (cdib:preparar base nil)))
         (setq *cdib-base* base)))

     ;; ---- huellas ----
     (setq i 0)
     (foreach f archivos
       (setq i (1+ i))
       (grtext -1 (strcat "Comparar dibujos " (itoa i) "/" (itoa n)))
       (cdib:msg (strcat "[" (itoa i) "/" (itoa n) "] " f))
       (setq r (vl-catch-all-apply 'cdib:huella (list f i)))
       (if (vl-catch-all-error-p r)
         (setq r (list (cons "ARCHIVO" f) (cons "NOMBRE" (vl-filename-base f))
                       (cons "ERROR" (vl-catch-all-error-message r)))))
       (if (not (cdib:g r "ERROR")) (setq r (cdib:preparar r base)))
       (setq recs (cons r recs)))
     (setq recs (reverse recs))

     ;; ---- comprobación de cordura de la vía ABRIR ----
     ;; Si GetVariable sobre un documento no activo devolviera en realidad
     ;; los valores del activo, todos los dibujos saldrían con el GUID del
     ;; activo. Se detecta y se avisa en lugar de dar copias falsas.
     (setq fp0 (cdib:var *cdib-doc0* "FINGERPRINTGUID") nLeidos 0 nActivo 0)
     (foreach r recs
       (if (= (cdib:g r "METODO") "abrir")
         (progn
           (setq nLeidos (1+ nLeidos))
           (if (and fp0 (equal (cdib:g r "FINGERPRINTGUID") fp0)) (setq nActivo (1+ nActivo))))))
     (if (and (>= nLeidos 2) (= nLeidos nActivo)
              ;; salvo que el activo sea el propio base y todos salgan de él
              (not (and base (equal fp0 (cdib:g base "FINGERPRINTGUID")))))
       (setq avisos (cons (strcat "<b>ATENCI&Oacute;N:</b> todos los dibujos abiertos devolvieron el FINGERPRINTGUID del dibujo activo. "
                                  "Probablemente GetVariable no lee el documento no activo en esta versi&oacute;n: "
                                  "ponga cdib:METODO en \"DBX\" y repita. No conf&iacute;e en las coincidencias de GUID ni fechas de este informe.")
                          avisos)))

     ;; ---- parejas ----
     (grtext -1 "Comparar dibujos: puntuando parejas")
     (setq i 0)
     (while (< i (1- n))
       (setq j (1+ i))
       (while (< j n)
         (if (and (not (cdib:g (nth i recs) "ERROR")) (not (cdib:g (nth j recs) "ERROR")))
           (progn
             (setq pr (cdib:puntuar (nth i recs) (nth j recs)))
             (if (>= (car pr) cdib:PUNTUACION_MIN)
               (setq parejas (cons (list (car pr) i j (cdr pr)) parejas)))))
         (setq j (1+ j)))
       (setq i (1+ i)))
     (setq parejas (vl-sort parejas '(lambda (a b) (> (car a) (car b)))))

     ;; ---- informe ----
     (setq sal (if cdib:CARPETA_SALIDA (vl-string-right-trim "\\/" cdib:CARPETA_SALIDA) (cdib:carpeta-temp))
           sello ((lambda (c) (strcat (itoa (fix c)) "_"
                                      (substr (itoa (+ 1000000 (fix (+ 1e-4 (* (- c (fix c)) 1000000))))) 2)))
                  (getvar "CDATE"))
           rutaHtml (strcat sal "\\Comparar_Dibujos_" sello ".html")
           rutaCsv  (strcat sal "\\Comparar_Dibujos_" sello ".csv")
           utf8 (cdib:utf8-disponible-p))
     (cdib:informe recs parejas base rutaHtml rutaCsv utf8 (reverse avisos))
     (cdib:limpiar)
     (if cdib:ABRIR_INFORME (cdib:abrir-externo rutaHtml))
     (cdib:msg (strcat (itoa n) " dibujos comparados, "
                       (itoa (length (vl-remove-if-not '(lambda (x) (>= (car x) cdib:UMBRAL_ROJO)) parejas)))
                       " parejas en rojo."))
     (cdib:msg (strcat "Informe: " rutaHtml))
     (cdib:msg (strcat "CSV:     " rutaCsv))))
  (princ))

(princ "\nComparar_Dibujos cargado. Comando: COMPARARDIBUJOS")
(princ)
