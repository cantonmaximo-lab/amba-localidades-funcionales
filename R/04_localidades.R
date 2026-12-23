# 04_localidades.R: delimita las localidades y mide que tan firmes son los bordes.
source("R/00_config.R"); source("R/regionalizar.R")
red <- readRDS(file.path(DIR_INT, "red.rds"))
M <- red$M; V <- red$V; z <- red$z
agrupar <- function(M, ac, minv = MIN_VIAJES) {
  g <- unir_hasta_cumplir(M, V, ac, minv)
  as.integer(ajustar_bordes(M, V, g, ac, minv))
}
interno <- function(g) { A <- rowsum(t(rowsum(M, g)), g); sum(diag(A)) / sum(A) }

G <- sapply(UMBRALES, function(ac) agrupar(M, ac)); colnames(G) <- paste0("g", 100 * UMBRALES)
base <- G[, UMBRALES == UMBRAL_BASE]
for (i in seq_along(UMBRALES)) {
  A <- rowsum(t(rowsum(M, G[, i])), G[, i])
  chequear(min(autocontencion(A)) >= UMBRALES[i], sprintf("umbral %.0f %%: %d localidades, todas cumplen", 100 * UMBRALES[i], ncol(A)))
  partes <- sapply(sort(unique(G[, i])), function(k)
    components(graph_from_adjacency_matrix(V[G[, i] == k, G[, i] == k, drop = FALSE], "undirected"))$no)
  chequear(all(partes == 1), "  ninguna queda partida en el espacio")
}

# Centro de cada localidad: la zona que mas viajes recibe desde otras zonas de la localidad
centro <- function(g) sapply(sort(unique(g)), function(k) {
  i <- which(g == k); m <- M[i, i, drop = FALSE]; diag(m) <- 0; i[which.max(colSums(m))] })
cb <- centro(base)

# Estabilidad: se repite todo con los flujos alterados al azar (ruido de ~20 %) y
# se mira en que proporcion de las corridas cada zona sigue junto al mismo centro.
set.seed(2019)
semillas <- sample.int(1e6, N_CORRIDAS)
juntos <- parallel::mclapply(semillas, function(s) {
  set.seed(s)
  R <- M * exp(matrix(rnorm(length(M), -0.02, 0.2), nrow(M)))
  g <- agrupar(R, UMBRAL_BASE)
  list(n = max(g), g = g, junto = g == g[cb[base]], ari = compare(g, base, "adjusted.rand"))
}, mc.cores = max(1, parallel::detectCores() - 1))
chequear(all(sapply(juntos, is.list)), "terminaron todas las corridas")
estab <- rowMeans(sapply(juntos, `[[`, "junto"))
n_corridas <- sapply(juntos, `[[`, "n")

# Contraste con otros recortes y otro metodo
partidos <- as.integer(factor(z$partido))
S <- M + t(M)
g_red <- graph_from_adjacency_matrix(S, "undirected", weighted = TRUE, diag = TRUE)
# Leiden no exige contiguidad ni autocontencion. Se corre con varias resoluciones
# porque la cantidad de grupos depende de ese parametro.
leiden <- function(res) {
  set.seed(1)
  as.integer(membership(cluster_leiden(g_red, objective_function = "modularity", resolution = res, n_iterations = 20)))
}
sub <- function(X) { X <- X[rownames(M), colnames(M)]; X + 1e-9 }
alt <- list("Partidos y CABA" = partidos,
            "Solo viajes al trabajo" = agrupar(sub(red$trabajo), UMBRAL_BASE, MIN_VIAJES / 6),
            "Solo transporte publico" = agrupar(sub(red$publico), UMBRAL_BASE, MIN_VIAJES / 4),
            "Minimo de 50 mil viajes" = agrupar(M, UMBRAL_BASE, 5e4),
            "Minimo de 200 mil viajes" = agrupar(M, UMBRAL_BASE, 2e5),
            "Comunidades (Leiden), resolucion 1" = leiden(1),
            "Comunidades (Leiden), resolucion 2" = leiden(2),
            "Comunidades (Leiden), resolucion 3" = leiden(3))
contraste <- rbindlist(lapply(names(alt), function(n) data.table(
  recorte = n, grupos = length(unique(alt[[n]])), parecido_ari = compare(alt[[n]], base, "adjusted.rand"),
  viajes_internos = interno(alt[[n]]))))
contraste <- rbind(data.table(recorte = "Localidades funcionales (50 %)", grupos = max(base), parecido_ari = 1,
                              viajes_internos = interno(base)), contraste,
  data.table(recorte = sprintf("Ruido al azar (%d corridas, mediana)", N_CORRIDAS), grupos = median(n_corridas),
             parecido_ari = median(sapply(juntos, `[[`, "ari")), viajes_internos = NA))
print(contraste)
cat("rango de grupos con ruido:", range(n_corridas), "\n")
cat("zonas con estabilidad < 0,8:", sum(estab < .8), "| viajes:", sum(rowSums(M)[estab < .8]) / sum(M), "\n")
fwrite(contraste, file.path(DIR_OUT, "contraste.csv"))

z <- cbind(z, G); z$estab <- estab; z$viajes <- rowSums(M)
saveRDS(list(z = z, centros = lapply(as.data.frame(G), centro), alt = alt,
             corridas = sapply(juntos, `[[`, "g")), file.path(DIR_INT, "localidades.rds"))
