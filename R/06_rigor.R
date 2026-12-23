# 06_rigor.R: pone a prueba el mapa. Cuatro preguntas:
# 1. La encuesta de 2018, que no se uso para delimitar, muestra lo mismo?
# 2. Que pasa si se corrige el faltante de viajes cortos?
# 3. Los hallazgos dependen del azar, del metodo o del corte elegido?
# 4. Retiene mas viajes que un recorte cualquiera con igual cantidad de grupos?
source("R/00_config.R"); source("R/regionalizar.R")
red <- readRDS(file.path(DIR_INT, "red.rds")); L <- readRDS(file.path(DIR_INT, "localidades.rds"))
sube <- readRDS(file.path(DIR_INT, "sube.rds"))
M <- red$M; V <- red$V; z <- L$z; base <- z$g50
agrupado <- function(M, g) t(rowsum(t(rowsum(M, g)), g))
interno <- function(M, g) { A <- agrupado(M, g); sum(diag(A)) / sum(A) }
# Modularidad: viajes internos por encima de los esperables segun el tamano de los grupos
modularidad <- function(M, g) { A <- agrupado(M, g) / sum(M); sum(diag(A)) - sum(rowSums(A) * colSums(A)) }

# 1. Encuesta ------------------------------------------------------------------
e <- as.data.table(readxl::read_excel(file.path(DIR_RAW, "Viajes_ENMODO18.xlsx"), guess_max = 60000))
e[, km := suppressWarnings(as.numeric(distancia_viaje_km))]
p <- fread("data/radios_encuesta.csv")
q <- st_transform(st_as_sf(p, coords = c("lon", "lat"), crs = 4326), CRS_PLANO)
p[, zona := as.integer(st_within(q, z))]
e[p, `:=`(o = i.zona, xo = i.lon, yo = i.lat), on = .(radio_origen = radio)]
e[p, `:=`(d = i.zona, xd = i.lon, yd = i.lat), on = .(radio_destino = radio)]
# Control de la ubicacion: la distancia entre puntos tiene que parecerse a la de la encuesta
e[, recta := sqrt(((xo - xd) * 91.7)^2 + ((yo - yd) * 111.2)^2)]
r_dist <- e[recta > 0 & !is.na(km), cor(recta, km)]
chequear(r_dist > 0.98, sprintf("radios bien ubicados (r = %.3f con la distancia de la encuesta)", r_dist))
u <- e[!is.na(o) & !is.na(d), .(id_hogar, o, d, w = PONDERA, km)]
message(sprintf("  viajes de la encuesta usados: %d de %d", nrow(u), nrow(e)))
auto_enc <- function(u, g) {
  a <- factor(g[u$o], levels = seq_len(max(g))); b <- factor(g[u$d], levels = seq_len(max(g)))
  X <- xtabs(w ~ a + b, data = cbind(u, a, b)); diag(X) / pmax(rowSums(X), colSums(X)) }
int_enc <- function(u, g) sum(u$w[g[u$o] == g[u$d]]) / sum(u$w)
# Intervalos: se remuestrean hogares, porque los viajes de una casa se parecen entre si
filas <- split(seq_len(nrow(u)), u$id_hogar)
partido <- as.integer(factor(z$partido))
set.seed(2018)
boot <- replicate(300, {
  b <- u[unlist(filas[sample.int(length(filas), replace = TRUE)], use.names = FALSE)]
  c(int_enc(b, base), int_enc(b, partido), int_enc(b, sube$g$sube24), auto_enc(b, base)) })
ic <- apply(boot, 1, quantile, c(.025, .975), na.rm = TRUE)
enc <- data.table(id = seq_len(max(base)), celulares = autocontencion(agrupado(M, base)), encuesta = auto_enc(u, base),
                  desde = ic[1, -(1:3)], hasta = ic[2, -(1:3)],
                  casos = sapply(seq_len(max(base)), function(k) sum(base[u$o] == k | base[u$d] == k)))
fwrite(enc[, lapply(.SD, round, 3)], file.path(DIR_OUT, "encuesta_localidades.csv"))

# 2. Viajes cortos: cada banda de distancia pasa a pesar lo que pesa en la encuesta ----
v <- readRDS(file.path(DIR_INT, "viajes.rds"))
cortes <- c(0, 1, 2.5, 5, 7.5, 10, 20, 50, 100)
bandas <- sort(unique(v$distancia))
x <- u[km < 100, .(w = sum(w)), by = .(b = findInterval(km, cortes))][order(b), w]
y <- v[, .(w = sum(viajes)), by = distancia][order(distancia), w]
factor_b <- (x / sum(x)) / (y / sum(y)); print(data.table(bandas, factor = round(factor_b, 2)))
b <- v[, .(v = sum(viajes * factor_b[match(distancia, bandas)])), by = .(origen, destino)]
Mc <- M * 0; i <- match(b$origen, rownames(M)); j <- match(b$destino, colnames(M)); ok <- !is.na(i) & !is.na(j)
Mc[cbind(i, j)[ok, ]] <- b$v[ok]
g <- unir_hasta_cumplir(Mc, V, UMBRAL_BASE, MIN_VIAJES)
corregido <- as.integer(ajustar_bordes(Mc, V, g, UMBRAL_BASE, MIN_VIAJES))

# 3. Hallazgos en cada variante --------------------------------------------------
viajes <- rowSums(M); en <- function(prefijo) which(substr(z$ID, 1, nchar(prefijo)) == prefijo)
centro <- L$centros$g50
nom <- fread("data/nombres.csv", encoding = "UTF-8", colClasses = c(centro = "character"))[umbral == 50]
sj <- which(z$ID == nom[grepl("San Justo", nombre), centro]); laf <- which(z$ID == nom[grepl("Laferrere", nombre), centro])
chequear(length(sj) == 1 && length(laf) == 1, "centros de La Matanza identificados")
hallazgos <- function(g) {
  P <- tapply(viajes, list(z$partido, g), sum); P[is.na(P)] <- 0; P <- P / rowSums(P)
  c(caba_con_san_justo = unname(P["CABA", as.character(g[sj])]), matanza_partida = as.numeric(g[sj] != g[laf]),
    divididas_70 = sum(apply(P, 1, max) < .7), divididas_80 = sum(apply(P, 1, max) < .8), divididas_90 = sum(apply(P, 1, max) < .9)) }
variantes <- c(list("Mapa principal (50 %)" = base, "Criterio 40 %" = z$g40, "Criterio 60 %" = z$g60,
                    "Viajes cortos corregidos" = corregido, "SUBE 2019" = sube$g$sube19, "SUBE 2024" = sube$g$sube24), L$alt[-1])
h <- rbindlist(lapply(names(variantes), function(n) data.table(variante = n, grupos = length(unique(variantes[[n]])),
  parecido_ari = { i <- if (grepl("^SUBE", n)) sube$con else rep(TRUE, nrow(z)); compare(variantes[[n]][i], base[i], "adjusted.rand") }, viajes_internos = interno(M, variantes[[n]]),
  modularidad = modularidad(M, variantes[[n]]), internos_encuesta = int_enc(u, variantes[[n]]), t(hallazgos(variantes[[n]])))))
h <- rbind(h, data.table(variante = "Partidos y CABA", grupos = 28, parecido_ari = compare(partido, base, "adjusted.rand"),
  viajes_internos = interno(M, partido), modularidad = modularidad(M, partido), internos_encuesta = int_enc(u, partido)), fill = TRUE)
print(h); fwrite(h[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 3) else x)], file.path(DIR_OUT, "rigor_variantes.csv"))
R <- t(apply(L$corridas, 2, hallazgos))

# 4. Recortes al azar: 23 puntos sorteados y cada zona va con el mas cercano -------------
xy <- st_coordinates(st_centroid(st_geometry(z)))
set.seed(23)
azar <- replicate(200, {
  s <- sample.int(nrow(z), max(base), prob = viajes)
  g <- max.col(-(outer(xy[, 1], xy[s, 1], "-")^2 + outer(xy[, 2], xy[s, 2], "-")^2), "first")
  g <- match(g, unique(g)); c(interno(M, g), modularidad(M, g), int_enc(u, g), min(autocontencion(agrupado(M, g)))) })

ac_p <- autocontencion(agrupado(M, partido))
s <- data.table(medida = c(
  "Encuesta: viajes usados", "Encuesta: viajes internos en las localidades", "  desde", "  hasta",
  "Encuesta: viajes internos en partidos y CABA", "  desde", "  hasta", "Encuesta: localidades con mas de 50 % adentro",
  "Encuesta: localidades con intervalo entero sobre 50 %", "Correlacion autocontencion celulares y encuesta",
  "Partidos con menos de 50 % adentro (celulares)", "Partidos con menos de 50 % adentro (encuesta)",
  "Localidades con viajes cortos corregidos", "Parecido (ARI) con viajes cortos corregidos",
  "Corridas con ruido: San Justo reune mas de 5 % de los viajes de CABA", "Corridas con ruido: La Matanza partida",
  "Corridas con ruido: jurisdicciones divididas, minimo", "  mediana", "  maximo",
  "Azar: viajes internos, mediana", "Azar: viajes internos, percentil 95", "Azar: modularidad, mediana", "Azar: modularidad, maximo",
  "Azar: encuesta, viajes internos, mediana", "Azar: encuesta, percentil 95", "Azar: recortes donde todos llegan a 50 %"),
  valor = c(nrow(u), int_enc(u, base), ic[, 1], int_enc(u, partido), ic[, 2], sum(enc$encuesta > .5), sum(enc$desde > .5),
    cor(enc$celulares, enc$encuesta), sum(ac_p < .5), sum(auto_enc(u, partido) < .5), max(corregido),
    compare(corregido, base, "adjusted.rand"), mean(R[, 1] > .05), mean(R[, 2]), quantile(R[, 4], c(0, .5, 1)),
    quantile(azar[1, ], c(.5, .95)), median(azar[2, ]), max(azar[2, ]), quantile(azar[3, ], c(.5, .95)), mean(azar[4, ] >= .5)))
s[, valor := round(valor, 3)]
print(s, nrows = 50); fwrite(s, file.path(DIR_OUT, "rigor_resumen.csv"))
print(enc[, lapply(.SD, round, 2)])
