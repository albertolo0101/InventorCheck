;;;=====================================================================
;;; Herramienta: Diagnostico_Huella
;;; Objetivo:    Imprimir en la línea de comandos todo lo que la huella
;;;              de Comparar_Dibujos leería, para confirmar en una
;;;              máquina real que cada indicio existe y se comporta como
;;;              se espera. Es lo PRIMERO que se corre en una instalación
;;;              nueva (ver autocad/PRUEBAS.md, paso 0).
;;;
;;; Aplica a:    el dibujo ACTIVO (DIAGHUELLA) y, para la duda de diseño,
;;;              un dibujo cerrado elegido con un diálogo (DIAGHUELLAEXT).
;;; Autor:       Alberto López
;;; Añadida:     2026-11
;;;
;;; Uso:  APPLOAD -> Diagnostico_Huella.lsp
;;;       DIAGHUELLA     sobre el dibujo activo. Lee, no escribe nada.
;;;       DIAGHUELLAEXT  elige otro .dwg y prueba las tres vías de
;;;                      lectura (abrir en solo lectura, ObjectDBX y
;;;                      accoreconsole) e imprime qué da cada una.
;;;       F2 abre la ventana de texto para leer o copiar la salida.
;;;
;;; Sin dependencias: repite a propósito las pocas utilidades que
;;; comparte con Comparar_Dibujos (convención del repositorio: un
;;; archivo funciona copiado suelto).
;;;=====================================================================

(vl-load-com)

(setq dgh:VARIABLES
  '("FINGERPRINTGUID" "VERSIONGUID" "TDCREATE" "TDUCREATE" "TDUPDATE"
    "TDUUPDATE" "TDINDWG" "TDUSRTIMER" "HANDSEED" "LOGINNAME"
    "LASTSAVEDBY" "DWGNAME" "DWGPREFIX" "DBMOD" "SDI" "LISPSYS" "ACADVER"
    "DIMZIN" "SECURELOAD" "PROXYNOTICE"))
;; LASTSAVEDBY no aparece como variable en la documentación consultada
;; ("Guardado por" se guarda desde LOGINNAME y se lee en SummaryInfo).
;; Se pregunta igualmente para dejarlo confirmado: se espera nil.

(defun dgh:p (s) (princ (strcat "\n" s)))

(defun dgh:prop (obj nombre / r)
  (if (and obj
           (not (vl-catch-all-error-p
                  (setq r (vl-catch-all-apply 'vlax-property-available-p (list obj nombre)))))
           r)
    (progn
      (setq r (vl-catch-all-apply 'vlax-get-property (list obj nombre)))
      (cond ((vl-catch-all-error-p r) nil)
            ((= (type r) 'VARIANT) (vlax-variant-value r))
            (T r)))
    nil))

(defun dgh:var-doc (doc nombre / r)
  (setq r (vl-catch-all-apply 'vla-getvariable (list doc nombre)))
  (cond ((vl-catch-all-error-p r) (strcat "<error: " (vl-catch-all-error-message r) ">"))
        ((= (type r) 'VARIANT) (vlax-variant-value r))
        (T r)))

(defun dgh:a-texto (x)
  (cond ((null x) "nil")
        ((= (type x) 'STR) (strcat "\"" x "\""))
        ((= (type x) 'REAL) (rtos x 2 8))
        (T (vl-princ-to-string x))))

(defun dgh:2d (n) (if (< n 10) (strcat "0" (itoa n)) (itoa n)))

;; Igual que cdib:fecha. HIPÓTESIS a confirmar aquí: la fracción es la
;; hora desde la medianoche. Compare la línea de DATE con su reloj.
(defun dgh:fecha (jd / jdn fr l n i j d m a mins)
  (if (and (numberp jd) (> jd 2000000))
    (progn
      (setq jdn (fix jd) fr (- jd jdn)
            l (+ jdn 68569) n (/ (* 4 l) 146097)
            l (- l (/ (+ (* 146097 n) 3) 4))
            i (/ (* 4000 (1+ l)) 1461001)
            l (+ (- l (/ (* 1461 i) 4)) 31)
            j (/ (* 80 l) 2447) d (- l (/ (* 2447 j) 80))
            l (/ j 11) m (- (+ j 2) (* 12 l))
            a (+ (* 100 (- n 49)) i l)
            mins (fix (+ 0.5 (* fr 1440.0))))
      (if (> mins 1439) (setq mins 1439))
      (strcat (itoa a) "-" (dgh:2d m) "-" (dgh:2d d) " " (dgh:2d (/ mins 60)) ":" (dgh:2d (rem mins 60))))
    ""))

(defun dgh:pad (h) (while (< (strlen h) 16) (setq h (strcat "0" h))) h)

(defun dgh:medida (e / v)
  (cond ((numberp (setq v (dgh:prop e 'Length)))      (strcat "long=" (rtos v 2 4)))
        ((numberp (setq v (dgh:prop e 'Radius)))      (strcat "radio=" (rtos v 2 4)))
        ((numberp (setq v (dgh:prop e 'Measurement))) (strcat "cota=" (rtos v 2 4)))
        ((= (type (setq v (dgh:prop e 'TextString))) 'STR) (strcat "texto=\"" v "\""))
        (T "")))

;; Resumen del contenido de un objeto (Document o AxDbDocument).
(defun dgh:contenido (obj / si regs n porPres v)
  ;; SummaryInfo
  (setq si (dgh:prop obj 'SummaryInfo))
  (if (not si) (setq si (dgh:prop (dgh:prop obj 'Database) 'SummaryInfo)))
  (if si
    (foreach pr '(Author LastSavedBy Title Subject Keywords Comments RevisionNumber HyperlinkBase)
      (dgh:p (strcat "  SummaryInfo." (vl-symbol-name pr) " = " (dgh:a-texto (dgh:prop si pr)))))
    (dgh:p "  SummaryInfo: NO ACCESIBLE"))
  (if si
    (dgh:p (strcat "  Propiedades personalizadas: "
                   (dgh:a-texto (vl-catch-all-apply 'vla-NumCustomInfo (list si))))))
  ;; Colecciones con nombre
  (foreach c '(Layers DimStyles TextStyles Blocks)
    (setq v (vl-catch-all-apply 'vlax-get-property (list obj c)))
    (dgh:p (strcat "  " (vl-symbol-name c) ": "
                   (if (vl-catch-all-error-p v) "NO ACCESIBLE"
                     (itoa (vla-get-Count v))))))
  ;; Entidades de todas las presentaciones
  (setq n 0)
  (vl-catch-all-apply
    '(lambda ()
       (vlax-for blk (vlax-get-property obj 'Blocks)
         (if (= (dgh:prop blk 'IsLayout) :vlax-true)
           (progn
             (setq v 0)
             (vlax-for e blk
               (setq v (1+ v))
               (if (/= (dgh:prop e 'ObjectName) "AcDbViewport")
                 (setq n (1+ n)
                       regs (cons (list (dgh:pad (cond ((dgh:prop e 'Handle)) ("?"))) (cond ((dgh:prop e 'Handle)) ("?"))
                                        (dgh:prop e 'ObjectName) (dgh:medida e))
                                  regs))))
             (setq porPres (cons (strcat (dgh:prop blk 'Name) "=" (itoa v)) porPres))))))
    nil)
  (dgh:p (strcat "  Entidades (sin ventanas graficas): " (itoa n)))
  (foreach s (reverse porPres) (dgh:p (strcat "    " s)))
  (setq regs (vl-sort regs '(lambda (a b) (< (car a) (car b)))))
  (dgh:p "  Primeras 10 entidades en orden de handle (= orden de creacion):")
  (setq v 0)
  (foreach r regs
    (if (< v 10)
      (dgh:p (strcat "    " (cadr r) "  " (caddr r) "  " (cadddr r))))
    (setq v (1+ v)))
  (if regs (dgh:p (strcat "  Ultimo handle de entidad: " (cadr (last regs)))))
  n)


;;;---------------------------------------------------------------------
;;; DIAGHUELLA: dibujo activo
;;;---------------------------------------------------------------------
(defun c:DIAGHUELLA (/ doc v gv)
  (setq doc (vla-get-ActiveDocument (vlax-get-acad-object)))
  (dgh:p "=================== DIAGNOSTICO DE HUELLA ===================")
  (dgh:p (strcat "Dibujo: " (getvar "DWGPREFIX") (getvar "DWGNAME")))
  (dgh:p (strcat "Producto: " (dgh:a-texto (dgh:prop (vlax-get-acad-object) 'Name))
                 "  Version: " (dgh:a-texto (dgh:prop (vlax-get-acad-object) 'Version))))
  (dgh:p (strcat "Carpeta del programa: " (dgh:a-texto (dgh:prop (vlax-get-acad-object) 'Path))))
  (dgh:p "")
  (dgh:p "--- Variables: getvar  |  vla-getvariable sobre el Document (deben coincidir)")
  (foreach n dgh:VARIABLES
    (setq v (getvar n) gv (dgh:var-doc doc n))
    (dgh:p (strcat "  " n " = " (dgh:a-texto v)
                   (if (equal v gv 1e-9) "" (strcat "   | DOC: " (dgh:a-texto gv) "  <-- DISTINTO")))))
  (dgh:p "")
  (dgh:p "--- Fechas convertidas (compare DATE con su reloj ahora mismo)")
  (foreach n '("DATE" "TDCREATE" "TDUCREATE" "TDUPDATE" "TDUUPDATE")
    (dgh:p (strcat "  " n " = " (dgh:fecha (getvar n)))))
  (if (numberp (getvar "TDINDWG"))
    (dgh:p (strcat "  TDINDWG = " (rtos (* 1440.0 (getvar "TDINDWG")) 2 1) " minutos de edicion")))
  (dgh:p "")
  (dgh:p "--- Contenido")
  (dgh:contenido doc)
  (dgh:p "")
  (dgh:p "Que mirar: FINGERPRINTGUID y VERSIONGUID no vacios; TDINDWG crece con el uso;")
  (dgh:p "los handles salen en el orden en que dibujo. Repita sobre la copia (Guardar como)")
  (dgh:p "y compare: FINGERPRINTGUID igual, VERSIONGUID distinto tras guardar, handles iguales.")
  (dgh:p "=============================================================")
  (princ))


;;;---------------------------------------------------------------------
;;; DIAGHUELLAEXT: las tres vías sobre un dibujo cerrado
;;;---------------------------------------------------------------------
(defun c:DIAGHUELLAEXT (/ ruta doc0 fp0 docs d r v dbx ver cands prog exe t0)
  (setq ruta (getfiled "Dibujo cerrado para probar las vias de lectura" "" "dwg" 0))
  (if (not ruta) (exit))
  (setq doc0 (vla-get-ActiveDocument (vlax-get-acad-object))
        fp0  (getvar "FINGERPRINTGUID"))
  (dgh:p "=============== DIAGNOSTICO DE VIAS DE LECTURA ===============")
  (dgh:p (strcat "Archivo: " ruta))
  (dgh:p (strcat "FINGERPRINTGUID del ACTIVO: " (dgh:a-texto fp0)))

  ;; ---- Via 1: Documents.Open en solo lectura ----
  (dgh:p "")
  (dgh:p "--- VIA 1: abrir en solo lectura y vla-getvariable sobre ese documento")
  (if (/= (getvar "SDI") 0)
    (dgh:p "  SDI=1: no se prueba (cerraria el dibujo activo).")
    (progn
      (setq docs (vla-get-Documents (vlax-get-acad-object))
            d (vl-catch-all-apply 'vla-open (list docs ruta :vlax-true)))
      (if (vl-catch-all-error-p d)
        (dgh:p (strcat "  NO SE PUDO ABRIR: " (vl-catch-all-error-message d)))
        (progn
          (dgh:p (strcat "  Abierto. ReadOnly = " (dgh:a-texto (dgh:prop d 'ReadOnly))
                         "   Activo ahora: " (dgh:a-texto (dgh:prop (vla-get-ActiveDocument (vlax-get-acad-object)) 'Name))))
          (foreach n '("FINGERPRINTGUID" "VERSIONGUID" "TDCREATE" "TDUPDATE" "TDINDWG" "HANDSEED" "DWGNAME")
            (dgh:p (strcat "  " n " = " (dgh:a-texto (dgh:var-doc d n)))))
          (setq v (dgh:var-doc d "FINGERPRINTGUID"))
          (if (and fp0 (equal v fp0))
            (dgh:p "  ATENCION: devuelve el FINGERPRINTGUID del ACTIVO. Si el archivo no es copia del activo, la via 1 NO SIRVE: use DBX.")
            (dgh:p "  FINGERPRINTGUID distinto del activo: la via 1 lee el documento correcto."))
          (dgh:p (strcat "  Creado: " (dgh:fecha (dgh:var-doc d "TDCREATE"))))
          (dgh:contenido d)
          (setq r (vl-catch-all-apply 'vla-close (list d :vlax-false)))
          (dgh:p (if (vl-catch-all-error-p r)
                   (strcat "  Cierre FALLIDO: " (vl-catch-all-error-message r) " (cierrelo a mano SIN guardar)")
                   "  Cerrado sin guardar."))
          (vl-catch-all-apply 'vla-activate (list doc0))))))

  ;; ---- Via 2: ObjectDBX ----
  (dgh:p "")
  (dgh:p "--- VIA 2: ObjectDBX")
  (setq ver (atoi (getvar "ACADVER"))
        cands (list (strcat "ObjectDBX.AxDbDocument." (itoa ver))
                    (strcat "ObjectDBX.AxDbDocument." (itoa (1+ ver)))
                    (strcat "ObjectDBX.AxDbDocument." (itoa (1- ver)))
                    "ObjectDBX.AxDbDocument"))
  (foreach c cands
    (setq r (vl-catch-all-apply 'vla-getinterfaceobject (list (vlax-get-acad-object) c)))
    (if (vl-catch-all-error-p r)
      (dgh:p (strcat "  " c " -> no"))
      (progn
        (dgh:p (strcat "  " c " -> SI"))
        (if dbx (vlax-release-object r) (setq dbx r prog c)))))
  (if dbx
    (progn
      (setq r (vl-catch-all-apply 'vla-open (list dbx ruta)))
      (if (vl-catch-all-error-p r)
        (dgh:p (strcat "  No abre el archivo: " (vl-catch-all-error-message r)))
        (progn
          (dgh:p (strcat "  Abierto con " prog))
          (dgh:p (strcat "  GetVariable disponible en AxDbDocument: "
                         (dgh:a-texto (vlax-method-applicable-p dbx 'GetVariable))
                         "  (se espera nil)"))
          (dgh:p (strcat "  Intento de GetVariable FINGERPRINTGUID: "
                         (dgh:a-texto (dgh:var-doc dbx "FINGERPRINTGUID"))))
          (dgh:contenido dbx)))
      (vlax-release-object dbx))
    (dgh:p "  Ningun ProgID de ObjectDBX funciona."))

  ;; ---- Via 3: accoreconsole ----
  (dgh:p "")
  (dgh:p "--- VIA 3: accoreconsole (solo se comprueba que exista)")
  (setq exe (findfile (strcat (vl-string-right-trim "\\" (cond ((dgh:prop (vlax-get-acad-object) 'Path)) (""))) "\\accoreconsole.exe")))
  (dgh:p (strcat "  accoreconsole.exe: " (if exe exe "NO ENCONTRADO")))
  (if exe
    (dgh:p "  Para probarla de verdad: ponga cdib:METODO en \"DBX\" en Comparar_Dibujos y compare dos dibujos; la columna Lectura dira \"dbx + consola\" y deben salir GUID y fechas."))
  (dgh:p "=============================================================")
  (princ))

(princ "\nDiagnostico_Huella cargado. Comandos: DIAGHUELLA (dibujo activo), DIAGHUELLAEXT (otro dibujo).")
(princ)
