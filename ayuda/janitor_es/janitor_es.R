# =====================================================================
# janitor_es.R — Parche de limpieza para bases de datos jurídicas en
# castellano. Complementa a janitor; no lo reemplaza.
#
# Uso:   source("janitor_es.R", encoding = "UTF-8")
#        o directamente desde internet:
#        source("https://raw.githubusercontent.com/dpardow-png/quant-methods/main/ayuda/janitor_es/janitor_es.R")
#        revisar_base(mi_base)          # informe completo, no cambia nada
#
# Funciones:
#   limpiar_nombres(df)          nombres de columna: minúscula, sin tildes
#   limpiar_texto(x)             valores: tildes, mayúsculas, espacios, º
#   clave(x)                     versión agresiva de x para comparar y unir
#   detectar_mojibake(x)         texto con la codificación equivocada
#   duplicados_foneticos(x)      b/v, c/s/z, ll/y, h muda, g/j...
#   duplicados_tipeo(x)          letras traspuestas y errores de una letra
#   sugerir_eliminar(df)         variables candidatas a eliminar (Occam)
#   revisar_base(df)             corre todo lo anterior e imprime informe
#
# Solo R base. Las funciones SUGIEREN; ninguna modifica la base original.
# Diego Pardow — Métodos Cuantitativos para la Investigación Jurídica
# =====================================================================


# ---------------------------------------------------------------------
# 0. Utilidades internas
# ---------------------------------------------------------------------

.con_tilde <- "\u00e1\u00e9\u00ed\u00f3\u00fa\u00e0\u00e8\u00ec\u00f2\u00f9\u00e4\u00eb\u00ef\u00f6\u00fc\u00e2\u00ea\u00ee\u00f4\u00fb\u00c1\u00c9\u00cd\u00d3\u00da\u00c0\u00c8\u00cc\u00d2\u00d9\u00c4\u00cb\u00cf\u00d6\u00dc\u00c2\u00ca\u00ce\u00d4\u00db"
.sin_tilde <- "aeiouaeiouaeiouaeiouAEIOUAEIOUAEIOUAEIOU"

.a_texto <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (!is.character(x)) return(x)
  enc2utf8(x)
}

.imprimir <- function(df, titulo, vacio = "Sin hallazgos.") {
  cat("\n", titulo, "\n", strrep("-", nchar(titulo)), "\n", sep = "")
  if (is.null(df) || nrow(df) == 0) {
    cat(vacio, "\n")
  } else {
    print(df, row.names = FALSE, right = FALSE)
  }
  invisible(df)
}


# ---------------------------------------------------------------------
# 1. Tildes, mayúsculas y espacios
# ---------------------------------------------------------------------

#' Quita tildes. Por defecto conserva la ñ, porque en castellano es otra
#' letra: "año" y "ano" no son la misma palabra.
quitar_tildes <- function(x, enie = TRUE) {
  x <- chartr(.con_tilde, .sin_tilde, .a_texto(x))
  if (!enie) x <- chartr("\u00f1\u00d1", "nN", x)
  x
}

#' Limpia valores de texto para mostrarlos.
#' caso: "minuscula", "oracion" (primera letra mayúscula), "titulo" o
#'       "original".
limpiar_texto <- function(x, caso = c("minuscula", "oracion", "titulo",
                                      "original"),
                          tildes = TRUE, enie = TRUE) {
  caso <- match.arg(caso)
  x <- .a_texto(x)
  if (!is.character(x)) return(x)
  # ordinales escritos de varias formas: 1º, 1°, 1ª, 1 º
  x <- gsub("\\s*[\u00ba\u00b0\u00aa]", "", x)
  x <- gsub("[[:space:]]+", " ", trimws(x))
  if (tildes) x <- quitar_tildes(x, enie = enie)
  x <- switch(caso,
    minuscula = tolower(x),
    oracion   = paste0(toupper(substr(x, 1, 1)), tolower(substring(x, 2))),
    titulo    = gsub("\\b([a-z\u00f1])", "\\U\\1", tolower(x), perl = TRUE),
    original  = x)
  x[x == ""] <- NA
  x
}

#' Clave para comparar y unir: minúscula, sin tildes, sin º, sin
#' puntuación y sin espacios sobrantes. No sirve para mostrar.
clave <- function(x, enie = TRUE) {
  x <- limpiar_texto(x, caso = "minuscula", enie = enie)
  if (!is.character(x)) return(x)
  x <- gsub("[[:punct:]]+", " ", x)
  gsub("[[:space:]]+", " ", trimws(x))
}

#' Nombres de columna sin tildes, sin espacios ni puntos, en minúscula.
#' Equivale a janitor::clean_names(), pero conserva la ñ como "n" para
#' evitar caracteres no ASCII en los nombres.
limpiar_nombres <- function(df) {
  n <- clave(names(df), enie = FALSE)
  n <- gsub(" ", "_", n)
  n[n == "" | is.na(n)] <- paste0("v", seq_along(n))[n == "" | is.na(n)]
  names(df) <- make.unique(n, sep = "_")
  df
}


# ---------------------------------------------------------------------
# 1b. Texto con la codificación equivocada
# ---------------------------------------------------------------------

#' Busca símbolos que delatan una codificación equivocada:
#'   ¢ § ½ £ ¡  -> archivo CP850 (MS-DOS) leído como latin1
#'   Ã© Ã± Ã³  -> archivo UTF-8 leído como latin1
#'   �     -> carácter que no se pudo leer
#' Devuelve los valores distintos sospechosos y cuántas veces aparecen.
detectar_mojibake <- function(x) {
  x <- .a_texto(x)
  if (!is.character(x)) return(NULL)
  patron <- "[\u00a2\u00a7\u00bd\u00a3\u00a1\ufffd]|\u00c3[\u0080-\u00bf]"
  sosp <- x[!is.na(x) & grepl(patron, x, perl = TRUE)]
  if (length(sosp) == 0) return(NULL)
  t <- sort(table(sosp), decreasing = TRUE)
  data.frame(valor = names(t), n = as.integer(t))
}


# ---------------------------------------------------------------------
# 2. Duplicados por errores de ortografía (fonéticos)
# ---------------------------------------------------------------------

#' Clave fonética simple para el castellano de Chile: dos palabras que
#' suenan igual reciben la misma clave. Reglas, en orden:
#'   ch -> C (se protege antes de quitar la h)
#'   qu + e/i -> k     (queja = keja)
#'   g + e/i -> j      (gente = jente)
#'   gu + e/i -> g     (guerra = gerra)
#'   c + e/i -> s ; z -> s ; c -> k ; q -> k   (seseo)
#'   v, w -> b ; nb -> mb
#'   ll -> y ; y final o antes de consonante -> i
#'   h -> (muda) ; x -> ks
#'   letras dobles -> una (rr -> r, cc -> c)
clave_fonetica <- function(x) {
  x <- clave(x)
  if (!is.character(x)) return(x)
  r <- function(p, s) x <<- gsub(p, s, x, perl = TRUE)
  r("ch", "C")
  r("qu([ei])", "k\\1")
  r("gu([ei])", "G\\1")
  r("g([ei])", "j\\1")
  r("G", "g")
  r("c([ei])", "s\\1")
  r("z", "s")
  r("[cq]", "k")
  r("[vw]", "b")
  r("nb", "mb")
  r("ll", "y")
  r("y(?![aeiou])", "i")
  r("h", "")
  r("x", "ks")
  r("([a-z\u00f1])\\1+", "\\1")
  x
}

#' Agrupa los valores distintos que, escritos de forma diferente, son
#' probablemente el mismo. Para cada grupo distingue si la diferencia es
#' solo de tildes, mayúsculas o espacios (la resuelve limpiar_texto) o
#' es ortográfica (b/v, s/z, h...), y sugiere la escritura más frecuente.
duplicados_foneticos <- function(x) {
  x <- .a_texto(x)
  if (!is.character(x)) return(NULL)
  t <- table(x[!is.na(x)])
  if (length(t) < 2) return(NULL)
  d <- data.frame(valor = names(t), n = as.integer(t))
  d$clave <- clave(d$valor)
  d$fonetica <- clave_fonetica(d$valor)
  grupos <- split(d, d$fonetica)
  grupos <- grupos[vapply(grupos, nrow, 1L) > 1]
  if (length(grupos) == 0) return(NULL)
  salida <- do.call(rbind, lapply(seq_along(grupos), function(i) {
    g <- grupos[[i]]
    # desempate: más frecuente; luego con más tildes; luego no en mayúsculas
    tildes <- nchar(gsub("[^\u00e1\u00e9\u00ed\u00f3\u00fa\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00d1\u00fc]", "", g$valor))
    mayus  <- g$valor == toupper(g$valor)
    g <- g[order(-g$n, -tildes, mayus), ]
    g$grupo <- i
    g$sugerido <- g$valor[1]
    g$tipo <- if (length(unique(g$clave)) == 1) "tildes/may\u00fasculas"
              else "ortograf\u00eda"
    g
  }))
  salida[, c("grupo", "valor", "n", "sugerido", "tipo")]
}


# ---------------------------------------------------------------------
# 3. Duplicados por errores de tipeo (dislexia simple)
# ---------------------------------------------------------------------

# ¿Son a y b iguales salvo dos letras contiguas intercambiadas?
.es_trasposicion <- function(a, b) {
  if (nchar(a) != nchar(b)) return(FALSE)
  ca <- strsplit(a, "")[[1]]; cb <- strsplit(b, "")[[1]]
  dif <- which(ca != cb)
  length(dif) == 2 && dif[2] == dif[1] + 1 &&
    ca[dif[1]] == cb[dif[2]] && ca[dif[2]] == cb[dif[1]]
}

#' Pares de valores que difieren por un error de tipeo simple:
#'   "trasposición": dos letras contiguas intercambiadas (Pardow / Padrow)
#'   "una letra":    una letra de más, de menos o cambiada (opcional)
#' Compara las claves (sin tildes ni mayúsculas) y omite los pares que ya
#' detectó duplicados_foneticos(). Ignora las diferencias solo en dígitos
#' ("1 Juzgado" y "2 Juzgado" no son un error) y los valores cortos.
duplicados_tipeo <- function(x, una_letra = TRUE, largo_min = 5,
                             max_valores = 3000) {
  x <- .a_texto(x)
  if (!is.character(x)) return(NULL)
  t <- table(x[!is.na(x)])
  d <- data.frame(valor = names(t), n = as.integer(t))
  d$clave <- clave(d$valor)
  d$fonetica <- clave_fonetica(d$valor)
  # una fila por clave (los duplicados de tildes ya están en el punto 2)
  d <- d[order(-d$n), ]
  d <- d[!duplicated(d$clave) & nchar(d$clave) >= largo_min, ]
  if (nrow(d) < 2) return(NULL)
  if (nrow(d) > max_valores) {
    warning("Hay ", nrow(d), " valores distintos; se revisan los ",
            max_valores, " m\u00e1s frecuentes.")
    d <- d[seq_len(max_valores), ]
  }
  dist <- utils::adist(d$clave)
  pares <- which(dist <= 2 & upper.tri(dist), arr.ind = TRUE)
  if (nrow(pares) == 0) return(NULL)
  filas <- lapply(seq_len(nrow(pares)), function(k) {
    i <- pares[k, 1]; j <- pares[k, 2]
    a <- d$clave[i]; b <- d$clave[j]
    if (d$fonetica[i] == d$fonetica[j]) return(NULL)        # ya en punto 2
    if (gsub("[0-9 ]", "", a) == gsub("[0-9 ]", "", b)) return(NULL)
    tipo <- if (.es_trasposicion(a, b)) "trasposici\u00f3n"
            else if (una_letra && dist[i, j] == 1) "una letra"
            else return(NULL)
    data.frame(valor_1 = d$valor[i], n_1 = d$n[i],
               valor_2 = d$valor[j], n_2 = d$n[j], tipo = tipo)
  })
  salida <- do.call(rbind, filas)
  if (is.null(salida)) return(NULL)
  salida[order(salida$tipo, -(salida$n_1 + salida$n_2)), ]
}


# ---------------------------------------------------------------------
# 4. Variables candidatas a eliminar (navaja de Occam)
# ---------------------------------------------------------------------

#' Revisa cada variable y sugiere eliminarla, revisarla o conservarla
#' como llave. La navaja de Occam: no multiplicar las variables sin
#' necesidad. Una variable que no distingue entre observaciones, o que
#' repite información de otra, no puede explicar nada y solo agrega
#' ruido, decisiones y posibilidades de error.
#'
#' Reglas:
#'   vacía            todos los valores faltan
#'   casi vacía       faltan más de umbral_na
#'   constante        un solo valor
#'   casi constante   un valor concentra más de umbral_constante
#'   duplicada        idéntica a otra variable
#'   misma información  correspondencia uno a uno con otra (código/nombre)
#'   derivada         combinación lineal exacta de otras numéricas (totales)
#'   llave            un valor distinto por fila: sirve para unir, no
#'                    para analizar
sugerir_eliminar <- function(df, umbral_na = 0.95, umbral_constante = 0.99,
                             max_categorias = 500) {
  df <- as.data.frame(df)
  n <- nrow(df)
  vars <- names(df)
  res <- list()
  agregar <- function(v, sug, regla, detalle, por_que) {
    res[[length(res) + 1]] <<- data.frame(variable = v, sugerencia = sug,
      regla = regla, detalle = detalle, por_que = por_que)
  }
  falta <- function(x) is.na(x) | (is.character(x) & trimws(x) == "")
  comp <- lapply(df, function(x) { x <- .a_texto(x)
                                   if (is.character(x)) clave(x) else x })
  descartadas <- character(0)

  for (v in vars) {
    x <- comp[[v]]
    pna <- mean(falta(x))
    vals <- x[!falta(x)]
    nd <- length(unique(vals))
    if (pna == 1) {
      agregar(v, "eliminar", "vac\u00eda", "todos los valores faltan",
              "No contiene informaci\u00f3n.")
    } else if (pna >= umbral_na) {
      agregar(v, "revisar", "casi vac\u00eda",
              sprintf("faltan %.1f%% de los valores", 100 * pna),
              "Con tan pocos datos no permite comparar; ver si los vac\u00edos significan algo (p. ej., la variable no exist\u00eda ese a\u00f1o).")
    } else if (nd == 1) {
      orig <- .a_texto(df[[v]]); vals <- orig[!falta(orig)]
      agregar(v, "eliminar", "constante",
              if (pna > 0) sprintf("siempre vale \"%s\" (falta en %.1f%% de las filas)",
                                   vals[1], 100 * pna)
              else sprintf("siempre vale \"%s\"", vals[1]),
              "Una variable que no var\u00eda no puede explicar diferencias. Su valor va al README.")
    } else {
      top <- max(table(vals)) / length(vals)
      if (top >= umbral_constante) {
        agregar(v, "revisar", "casi constante",
                sprintf("un valor concentra %.1f%% de los casos", 100 * top),
                "Distingue muy pocos casos; si entra a un \u00edndice, suma ruido y casi no aporta.")
      }
      if (nd == length(vals) && n > 10 && !is.numeric(x)) {
        agregar(v, "conservar como llave", "llave",
                "un valor distinto por fila",
                "Sirve para identificar y unir, no para analizar.")
      }
    }
    if (pna == 1 || nd == 1) descartadas <- c(descartadas, v)
  }

  # duplicadas y misma información, entre pares de variables
  candidatas <- setdiff(vars, descartadas)
  for (i in seq_along(candidatas)) for (j in seq_along(candidatas)) {
    if (j <= i) next
    a <- candidatas[i]; b <- candidatas[j]
    xa <- as.character(df[[a]]); xb <- as.character(df[[b]])
    if (b %in% descartadas) next
    if (identical(as.character(df[[a]]), as.character(df[[b]]))) {
      agregar(b, "eliminar", "duplicada", paste("id\u00e9ntica a", a),
              "Repite exactamente otra variable.")
      descartadas <- c(descartadas, b)
      next
    }
    na <- length(unique(xa)); nb <- length(unique(xb))
    if (na == nb && na > 1 && na <= max_categorias && na < n &&
        length(unique(paste(xa, xb))) == na) {
      es_cod <- function(z) is.numeric(df[[z]]) ||
        grepl("(^|[._ ])(cod|codigo|id|rol)([._ ]|$)", z, ignore.case = TRUE)
      cual <- if (es_cod(a) && !es_cod(b)) b else if (es_cod(b) && !es_cod(a)) a else b
      otra <- if (cual == a) b else a
      agregar(cual, "revisar", "misma informaci\u00f3n",
              paste("correspondencia uno a uno con", otra),
              "Contiene la misma informaci\u00f3n. Para unir, conservar el c\u00f3digo; el nombre, solo para mostrar.")
    }
  }

  # derivadas: combinaciones lineales exactas entre numéricas
  num <- vars[vapply(df, is.numeric, TRUE) & !(vars %in% descartadas)]
  if (length(num) >= 3) {
    m <- as.matrix(df[stats::complete.cases(df[num]), num])
    if (nrow(m) > 3 * length(num)) {
      for (v in num) {
        otras <- setdiff(num, v)
        ajuste <- stats::lm.fit(cbind(1, m[, otras]), m[, v])
        r2 <- 1 - sum(ajuste$residuals^2) / sum((m[, v] - mean(m[, v]))^2)
        cf <- ajuste$coefficients[-1]
        usadas <- otras[!is.na(cf) & abs(cf) > 1e-6]
        # solo los totales: se arman sumando otras (coeficientes positivos).
        # Así no se marcan los componentes, que también "se despejan".
        if (is.finite(r2) && r2 > 0.99999 && length(usadas) > 0 &&
            all(cf[!is.na(cf) & abs(cf) > 1e-6] > 0)) {
          agregar(v, "revisar", "derivada",
                  paste("se calcula exactamente a partir de:",
                        paste(usadas, collapse = ", ")),
                  "Si es un total o un \u00edndice, se puede reconstruir; no agrega informaci\u00f3n nueva.")
        }
      }
    }
  }

  if (length(res) == 0) return(NULL)
  out <- do.call(rbind, res)
  orden <- c("eliminar", "revisar", "conservar como llave")
  out[order(match(out$sugerencia, orden), out$variable), ]
}


# ---------------------------------------------------------------------
# Informe completo
# ---------------------------------------------------------------------

#' Corre los cuatro diagnósticos sobre una base y los imprime. No
#' modifica nada: devuelve (invisible) una lista con todas las tablas.
#' columnas: columnas de texto a revisar (por defecto, todas las de texto
#'           con menos de max_distintos valores distintos).
revisar_base <- function(df, columnas = NULL, max_distintos = 3000,
                         una_letra = TRUE) {
  df <- as.data.frame(df)
  cat("====================================================\n")
  cat(" Revisi\u00f3n de base:", nrow(df), "filas,", ncol(df), "columnas\n")
  cat("====================================================\n")

  # 1. Nombres
  nuevos <- names(limpiar_nombres(df))
  cambian <- names(df) != nuevos
  .imprimir(if (any(cambian))
              data.frame(original = names(df)[cambian], limpio = nuevos[cambian]),
            "1. Nombres de columna que cambiar\u00edan con limpiar_nombres()")

  texto <- names(df)[vapply(df, function(x) is.character(x) || is.factor(x), TRUE)]
  if (is.null(columnas)) {
    columnas <- texto[vapply(df[texto], function(x)
      length(unique(x)) <= max_distintos, TRUE)]
  }
  salida <- list(nombres = data.frame(original = names(df), limpio = nuevos))

  limpias <- character(0)
  for (v in columnas) {
    x <- df[[v]]
    mj <- detectar_mojibake(x)
    fo <- duplicados_foneticos(x)
    ti <- duplicados_tipeo(x, una_letra = una_letra, max_valores = max_distintos)
    salida[[v]] <- list(mojibake = mj, foneticos = fo, tipeo = ti)
    if (is.null(mj) && is.null(fo) && is.null(ti)) {
      limpias <- c(limpias, v); next
    }
    cat("\n\n#### Columna:", v, "(", length(unique(x)), "valores distintos )\n")
    if (!is.null(mj)) .imprimir(head(mj, 10),
      "Texto con codificaci\u00f3n sospechosa (ver Taller 1)")
    if (!is.null(fo)) .imprimir(fo,
      "2. Posibles duplicados por tildes, may\u00fasculas u ortograf\u00eda")
    if (!is.null(ti)) .imprimir(ti, "3. Posibles duplicados por errores de tipeo")
  }
  if (length(limpias) > 0)
    cat("\n\nSin posibles duplicados en:", paste(limpias, collapse = ", "), "\n")

  oc <- sugerir_eliminar(df)
  salida$eliminar <- oc
  cat("\n4. Variables candidatas a eliminar (navaja de Occam)\n")
  cat(strrep("-", 52), "\n")
  if (is.null(oc)) cat("Sin hallazgos.\n") else for (k in seq_len(nrow(oc))) {
    cat(sprintf("* %s: %s [%s]\n    %s\n    Por qu\u00e9: %s\n", oc$variable[k],
                toupper(oc$sugerencia[k]), oc$regla[k], oc$detalle[k],
                oc$por_que[k]))
  }
  cat("\nNada se modific\u00f3. Las decisiones se registran en el script o en",
      "una tabla de equivalencias en datos/aux/.\n")
  invisible(salida)
}
