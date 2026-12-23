# 03_validacion.R: compara la matriz de telefonia con la encuesta ENMODO 2018.
source("R/00_config.R")
viajes <- readRDS(file.path(DIR_INT, "viajes.rds"))
viajes[, `:=`(po = partido_de(origen), pd = partido_de(destino))]
e <- as.data.table(readxl::read_excel(file.path(DIR_RAW, "Viajes_ENMODO18.xlsx"), guess_max = 60000))
cod <- function(j, p) ifelse(j == 2, "CABA", sprintf("%05d", as.integer(p)))
e[, `:=`(po = cod(jur_origen, cod_partido_origen), pd = cod(jur_destino, cod_partido_destino))]
e <- e[po %in% viajes$po & pd %in% viajes$po]

p <- merge(viajes[, .(movil = sum(viajes)), by = .(po, pd)],
           e[, .(encuesta = sum(PONDERA), casos = .N), by = .(po, pd)], all = TRUE)
for (k in c("movil", "encuesta", "casos")) set(p, which(is.na(p[[k]])), k, 0)
fwrite(p, file.path(DIR_OUT, "validacion_partidos.csv"))
entre <- p[po != pd]
corta <- suppressWarnings(as.numeric(e$distancia_viaje_km)) < 1
r <- data.table(
  medida = c("Viajes diarios, matriz movil", "Viajes diarios, ENMODO (misma area)",
             "Correlacion de flujos entre partidos distintos (Pearson)",
             "Idem, por orden (Spearman)", "Idem, sin CABA (Pearson)",
             "Viajes dentro del mismo partido, matriz movil", "Viajes dentro del mismo partido, ENMODO",
             "Viajes de menos de 1 km, matriz movil", "Viajes de menos de 1 km, ENMODO"),
  valor = c(sum(p$movil), sum(p$encuesta), cor(entre$movil, entre$encuesta),
            cor(entre$movil, entre$encuesta, method = "spearman"),
            entre[po != "CABA" & pd != "CABA", cor(movil, encuesta)],
            p[po == pd, sum(movil)] / sum(p$movil), p[po == pd, sum(encuesta)] / sum(p$encuesta),
            viajes[grepl("^D00", distancia), sum(viajes)] / sum(viajes$viajes),
            sum(e$PONDERA[which(corta)]) / sum(e$PONDERA[!is.na(corta)])))
print(r)
fwrite(r, file.path(DIR_OUT, "validacion_resumen.csv"))
chequear(r$valor[3] > 0.9, "los flujos entre partidos se parecen a los de la encuesta")
