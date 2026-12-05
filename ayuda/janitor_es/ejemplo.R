# Ejemplo de uso de janitor_es.R con la base DQI del Taller 2
source("janitor_es.R")
library(readxl)

dqi_raw <- read_excel("raw/BBDD_DQI_Convencion_completa.xlsx")

# 0. Informe completo: no modifica nada
informe <- revisar_base(dqi_raw)

# 1. Nombres y texto limpios (sobre una copia; el original no se toca)
dqi <- limpiar_nombres(dqi_raw)
dqi$clave <- clave(dqi$convencional)         # para contar, agrupar y unir
n_distinct <- function(x) length(unique(x))
n_distinct(dqi$convencional)                 # 157
n_distinct(dqi$clave)                        # 155

# 2 y 3. Cada tabla se puede pedir por separado
duplicados_foneticos(dqi$convencional)
duplicados_tipeo(dqi$convencional)

# 4. Variables candidatas a eliminar
sugerir_eliminar(dqi)

# Las correcciones se escriben a mano, a partir de lo que sugiere el
# informe, en una tabla de equivalencias (valor_original, valor_corregido)
# guardada en datos/aux/. Así quedan a la vista de la comisión.
