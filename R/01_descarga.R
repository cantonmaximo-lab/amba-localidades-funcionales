# 01_descarga.R: baja los datos crudos de BA Data y chequea su tamano.
# Son 3,2 GB y el servidor es lento: puede tardar un par de horas.
source("R/00_config.R")
options(timeout = 4 * 3600)
base <- "https://cdn.buenosaires.gob.ar/datosabiertos/datasets/transporte-y-obras-publicas/"
archivos <- data.table(
  ruta = c("viajes-amba-pandemia/avg_lab_octnov_2019.csv",
           "viajes-amba-pandemia/zonificacion.rar",
           "encuesta-movilidad-domiciliaria/Viajes_ENMODO18.xlsx",
           "viajes-etapas-transporte-publico/viajes_BAdata_20191023.csv",
           "viajes-etapas-transporte-publico/viajes_BAdata_20241016.csv"),
  bytes = c(1261265949, 6226248, 8806903, 1010111391, 895149697))
for (i in seq_len(nrow(archivos))) {
  destino <- file.path(DIR_RAW, basename(archivos$ruta[i]))
  if (!file.exists(destino)) download.file(paste0(base, archivos$ruta[i]), destino, mode = "wb")
  chequear(file.size(destino) == archivos$bytes[i], paste(basename(destino), "completo"))
}
# La zonificacion viene en .rar
rar <- file.path(DIR_RAW, "zonificacion.rar")
capas <- grep("\\.(shp|shx|dbf|prj)$", archive::archive(rar)$path, value = TRUE)
archive::archive_extract(rar, dir = DIR_INT, files = capas)
dir.create(file.path(DIR_INT, "zonas"), FALSE)
invisible(file.rename(file.path(DIR_INT, capas), file.path(DIR_INT, "zonas", basename(capas))))
chequear(file.exists(file.path(DIR_INT, "zonas", "zonficacion.shp")), "zonificacion extraida")
