# 00_config.R: paquetes, rutas y parametros. Lo cargan todos los demas scripts.
if (!l10n_info()[["UTF-8"]]) Sys.setlocale("LC_CTYPE", "C.UTF-8")
suppressPackageStartupMessages({
  library(data.table); library(sf); library(igraph)
})
DIR_RAW <- "data/raw"; DIR_INT <- "data/interim"; DIR_PROC <- "data/processed"
DIR_OUT <- "output"; DIR_DOCS <- "docs"
for (d in c(DIR_RAW, DIR_INT, DIR_PROC, DIR_OUT, DIR_DOCS)) dir.create(d, FALSE, TRUE)

# Umbral de autocontencion: proporcion minima de viajes que empiezan y terminan
# adentro. 50 % es la definicion del proyecto ("la mayoria"); 40 y 60 % muestran
# que pasa con localidades mas chicas y mas grandes.
UMBRALES <- c(0.4, 0.5, 0.6)
UMBRAL_BASE <- 0.5
MIN_VIAJES <- 1e5  # viajes diarios: evita grupos minusculos
CRS_PLANO <- 5347  # POSGAR 2007 / Argentina 5
N_CORRIDAS <- 40   # repeticiones para medir estabilidad de bordes

chequear <- function(cond, msg) {
  if (!isTRUE(cond)) stop("FALLO: ", msg, call. = FALSE)
  message("  ok: ", msg)
}
# Los codigos de zona no traen el cero inicial de Buenos Aires: 6427xxxx es el
# partido 06427 (La Matanza). Los que empiezan con 20 son de CABA.
partido_de <- function(id) ifelse(substr(id, 1, 2) == "20", "CABA", paste0("0", substr(id, 1, 4)))
