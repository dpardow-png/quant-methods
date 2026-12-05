# janitor_es

Parche de limpieza para bases de datos jurídicas en castellano. Complementa a [`janitor`](https://cran.r-project.org/package=janitor); no lo reemplaza.

Está pensado para bases codificadas a mano o descargadas de fuentes como el Poder Judicial, donde un mismo tribunal, materia o persona aparece escrito de varias formas.

**Nada se modifica.** Las funciones solo muestran tablas con lo que encuentran. Las correcciones las decide el investigador y las registra en una tabla de equivalencias.

## Instalación

No es un paquete. Hay dos formas de cargarlo.

**Directamente desde internet** (lo más simple; no hay que descargar nada):

```r
source("https://raw.githubusercontent.com/dpardow-png/quant-methods/main/ayuda/janitor_es/janitor_es.R")
```

**Desde una copia local**: descarga `janitor_es.R`, guárdalo en la carpeta `R/` del proyecto y cárgalo indicando la ruta:

```r
source("R/janitor_es.R", encoding = "UTF-8")
```

Si R responde `cannot open file 'janitor_es.R': No such file or directory`, el archivo no está en la carpeta de trabajo. Revisa dónde estás con `getwd()` y dónde quedó el archivo con `list.files()`, o usa la versión de internet.

Usa solo R base: no requiere instalar nada.

## Uso rápido

```r
base <- readxl::read_excel("datos/raw/mi_base.xlsx")
informe <- revisar_base(base)
```

`revisar_base()` imprime cuatro diagnósticos y devuelve una lista con todas las tablas, para revisarlas después con `View()`.

Para las bases grandes, conviene indicar qué columnas de texto revisar:

```r
revisar_base(base, columnas = c("tribunal", "materia"))
```

## Funciones

| Función | Qué hace |
|---|---|
| `limpiar_nombres(df)` | Nombres de columna en minúscula, sin tildes, espacios ni puntos. |
| `limpiar_texto(x, caso)` | Quita tildes, ajusta mayúsculas, elimina espacios sobrantes y unifica "1º", "1°" y "1 º". `caso` puede ser `"minuscula"`, `"oracion"`, `"titulo"` u `"original"`. |
| `clave(x)` | Versión más agresiva, sin puntuación. Sirve para comparar, agrupar y unir, no para mostrar. |
| `detectar_mojibake(x)` | Texto leído con la codificación equivocada: "Indemnizaci¢n" (archivo MS-DOS leído como latin1), "AutorizaciÃ³n" (UTF-8 leído como latin1). |
| `duplicados_foneticos(x)` | Valores que suenan igual pero se escriben distinto. |
| `duplicados_tipeo(x)` | Valores que difieren por un error de tipeo simple. |
| `sugerir_eliminar(df)` | Variables candidatas a eliminar, con la razón. |
| `revisar_base(df)` | Corre todo lo anterior e imprime un informe. |

### Duplicados por ortografía

`duplicados_foneticos()` construye una clave fonética del castellano de Chile y agrupa los valores que comparten la misma clave. Las reglas, en orden:

- ch se conserva como un sonido;
- qu + e/i → k; g + e/i → j; gu + e/i → g;
- c + e/i, z → s (seseo);
- v, w → b;
- ll → y;
- h muda;
- letras dobles → una.

La tabla indica, para cada grupo:

- cuántas veces aparece cada variante;
- cuál se sugiere como correcta: la más frecuente y, si hay empate, la que tiene tildes;
- si la diferencia es solo de **tildes/mayúsculas**, que resuelve `limpiar_texto()`, o de **ortografía**, que requiere decidir.

### Duplicados por tipeo

`duplicados_tipeo()` busca pares de valores que difieren por:

- **trasposición**: dos letras contiguas intercambiadas ("Padrow" y "Pardow");
- **una letra**: una letra de más, de menos o cambiada ("Prescipción"). Se apaga con `una_letra = FALSE`.

Omite los pares que ya detectó la búsqueda fonética, los que solo difieren en números ("1º Juzgado" y "2º Juzgado") y los valores de menos de cinco letras.

### Variables candidatas a eliminar (navaja de Occam)

No multiplicar las variables sin necesidad. Una variable que no distingue entre observaciones, o que repite información de otra, no puede explicar nada. Solo agrega ruido, decisiones y posibilidades de error.

| Regla | Sugerencia | Criterio |
|---|---|---|
| vacía | eliminar | Todos los valores faltan. |
| constante | eliminar | Un solo valor. El valor va al README de la base. |
| duplicada | eliminar | Idéntica a otra variable. |
| casi vacía | revisar | Faltan más del 95% de los valores (`umbral_na`). |
| casi constante | revisar | Un valor concentra más del 99% de los casos (`umbral_constante`). |
| misma información | revisar | Correspondencia uno a uno con otra, como código y nombre. Se sugiere conservar el código. |
| derivada | revisar | Total que se calcula exactamente sumando otras variables numéricas. |
| llave | conservar | Un valor distinto por fila. Sirve para unir, no para analizar. |

## Advertencias

- **Las tablas son sugerencias, no correcciones.** La búsqueda de una letra produce falsos positivos: en la base del PJUD marca "Juzgado de Letras de Colina" y "de Molina", que son tribunales distintos.
- **La clave fonética es una aproximación.** No resuelve abreviaturas ("DDA.", "Bs.", "Arrendam."), que requieren conocer el vocabulario jurídico.
- **La detección de codificación no reemplaza mirar el texto.** Encuentra los errores más comunes, no todos.
- **La búsqueda de tipeo compara todos los pares de valores distintos.** Por eso revisa como máximo 3.000 valores por columna (`max_valores`), los más frecuentes.

## Cómo registrar las correcciones

Siguiendo la regla del Taller 1, el original no se toca. Las correcciones van en una tabla aparte, por ejemplo `datos/aux/equiv_tribunal.csv`:

```
valor_original,valor_corregido
Juzgado de Letras de Rio Negro,Juzgado de Letras de Río Negro
Jusgado de Letras de Talagante,Juzgado de Letras de Talagante
```

Y se aplican en el script:

```r
equiv <- read.csv("datos/aux/equiv_tribunal.csv")
base <- merge(base, equiv, by.x = "tribunal", by.y = "valor_original",
              all.x = TRUE)
base$tribunal <- ifelse(is.na(base$valor_corregido),
                        base$tribunal, base$valor_corregido)
```

## Archivos

- `janitor_es.R`: las funciones.
- `ejemplo.R`: uso con la base DQI de la Convención Constitucional (Taller 2).
- `ejemplo_salida.txt`: el informe que produce el ejemplo.

## Probado con

- Base DQI de la Convención Constitucional: 986 intervenciones, 16 variables.
- Ingresos de causas civiles del Poder Judicial 2017–2025: 681.453 filas, 16 variables. El informe completo tarda unos 30 segundos.

Diego Pardow — Métodos Cuantitativos para la Investigación Jurídica, Facultad de Derecho, Universidad de Chile.
