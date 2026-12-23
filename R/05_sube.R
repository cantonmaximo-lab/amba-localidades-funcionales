# 05_sube.R: la misma delimitacion, pero solo con viajes registrados por SUBE.
# Un dia habil de octubre de 2019 (mismo mes que la matriz movil) y uno de 2024.
source("R/00_config.R"); source("R/regionalizar.R")
red <- readRDS(file.path(DIR_INT, "red.rds")); z <- red$z; V <- red$V
base <- readRDS(file.path(DIR_INT, "localidades.rds"))$z$g50

matriz_sube <- function(fecha) {
  col <- c(ox = "longitud_origen_viaje", oy = "latitud_origen_viaje", dx = "longitud_destino_viaje",
           dy = "latitud_destino_viaje", w = "factor_expansion_viaje", inc = "etapas_incompletas")
  d <- fread(file.path(DIR_RAW, paste0("viajes_BAdata_", fecha, ".csv")), select = unname(col))
  setcolorder(d, unname(col)); setnames(d, names(col))
  total <- sum(d$w, na.rm = TRUE)
  # Afuera los viajes con alguna etapa sin destino: no se sabe bien donde terminan
  d <- d[inc == "f" & !is.na(dx) & !is.na(w)]
  # Los puntos son centros de hexagonos de unos 130 m de lado
  p <- unique(rbind(d[, .(x = ox, y = oy)], d[, .(x = dx, y = dy)]))
  q <- st_transform(st_as_sf(p, coords = c("x", "y"), crs = 4326), CRS_PLANO)
  i <- as.integer(st_within(q, z))
  f <- which(is.na(i)); n <- st_nearest_feature(q[f, ], z)
  cerca <- as.numeric(st_distance(q[f, ], z[n, ], by_element = TRUE)) < 200
  i[f[cerca]] <- n[cerca]
  p[, zona := i]
  d[p, o := i.zona, on = .(ox = x, oy = y)]; d[p, d := i.zona, on = .(dx = x, dy = y)]
  b <- d[!is.na(o) & !is.na(d), .(v = sum(w)), by = .(o, d)]
  M <- matrix(0, nrow(z), nrow(z)); M[cbind(b$o, b$d)] <- b$v
  message(sprintf("  %s: %.1f millones de viajes, %.0f %% usados", fecha, total / 1e6, 100 * sum(M) / total))
  M
}

# Las zonas sin subidas o sin bajadas se suman a la vecina mas cercana que si tiene
centros_z <- st_coordinates(st_centroid(st_geometry(z)))
absorber <- function(M) {
  destino <- seq_len(nrow(M)); con <- rowSums(M) > 0 & colSums(M) > 0
  while (any(!con)) {
    listo <- con
    for (k in which(!con)) {
      v <- setdiff(which(V[k, ] & con), k); if (!length(v)) next
      dist2 <- colSums((t(centros_z[v, , drop = FALSE]) - centros_z[k, ])^2)
      destino[k] <- destino[v[which.min(dist2)]]; listo[k] <- TRUE
    }
    if (identical(listo, con)) stop("zonas aisladas")
    con <- listo
  }
  match(destino, sort(unique(destino)))
}
agrupar <- function(M) {
  a <- absorber(M)
  R <- rowsum(t(rowsum(M, a)), a); R <- unname(t(R))
  W <- unname(rowsum(t(rowsum(V + 0, a)), a) > 0)
  minv <- MIN_VIAJES * sum(M) / sum(red$M)  # mismo tamano minimo relativo
  g <- unir_hasta_cumplir(R, W, UMBRAL_BASE, minv)
  as.integer(ajustar_bordes(R, W, g, UMBRAL_BASE, minv))[a]
}

fechas <- c(sube19 = "20191023", sube24 = "20241016")
S <- lapply(fechas, matriz_sube)
G <- parallel::mclapply(S, agrupar, mc.cores = 2)
interno <- function(M, g) { A <- rowsum(t(rowsum(M, g)), g); sum(diag(A)) / sum(A) }
for (k in names(G)) {
  A <- rowsum(t(rowsum(S[[k]], G[[k]])), G[[k]])
  chequear(min(autocontencion(A)) >= UMBRAL_BASE, sprintf("%s: %d localidades, todas cumplen", k, ncol(A)))
}

# Las comparaciones usan solo zonas con viajes en los dos anios. Las demas (costa,
# campo) estan agrupadas por cercania, no por datos, y el mapa las deja en blanco.
con <- Reduce(`&`, lapply(S, function(M) rowSums(M) > 0 & colSums(M) > 0))

# Cuanto de la diferencia entre 2019 y 2024 podria ser ruido
set.seed(2024); semillas <- sample.int(1e6, N_CORRIDAS)
ruido <- parallel::mclapply(semillas, function(s) {
  set.seed(s)
  g <- agrupar(S$sube19 * exp(matrix(rnorm(length(S$sube19), -0.02, 0.2), nrow(S$sube19))))
  c(max(g), compare(g[con], G$sube19[con], "adjusted.rand"))
}, mc.cores = max(1, parallel::detectCores() - 1))
ruido <- do.call(rbind, ruido)

ari <- function(a, b) compare(a[con], b[con], "adjusted.rand")
part <- as.integer(factor(z$partido))
r <- data.table(
  medida = c("Localidades, SUBE 2019", "Localidades, SUBE 2024", "Viajes internos, SUBE 2019", "Viajes internos, SUBE 2024",
             "Parecido (ARI) SUBE 2019 con SUBE 2024", "Parecido SUBE 2019 con el mapa principal",
             "Parecido SUBE 2024 con el mapa principal", "Parecido SUBE 2024 con partidos y CABA",
             "Parecido SUBE 2019 con si mismo mas ruido (mediana)", "Localidades SUBE 2019 con ruido, minimo", "Idem, maximo",
             "Viajes SUBE 2024 internos en las localidades del mapa principal"),
  valor = c(max(G$sube19), max(G$sube24), interno(S$sube19, G$sube19), interno(S$sube24, G$sube24),
            ari(G$sube19, G$sube24), ari(G$sube19, base), ari(G$sube24, base), ari(G$sube24, part),
            median(ruido[, 2]), min(ruido[, 1]), max(ruido[, 1]), interno(S$sube24, base)))
print(r); fwrite(r, file.path(DIR_OUT, "sube_resumen.csv"))
saveRDS(list(M = S, g = G, con = con), file.path(DIR_INT, "sube.rds"))
