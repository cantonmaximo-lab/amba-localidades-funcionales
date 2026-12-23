# Funciones para agrupar zonas vecinas segun sus viajes.
# Idea: areas de mercado laboral (Coombes y Bond 2008; Istat), aplicada a todos
# los viajes diarios y con contiguidad obligatoria.

# Autocontencion: viajes internos sobre el mayor entre los que salen y los que
# llegan. Vale 0,6 si al menos 6 de cada 10 viajes empiezan y terminan adentro.
autocontencion <- function(M) diag(M) / pmax(rowSums(M), colSums(M))

# Une de a pares, siempre empezando por el grupo mas lejos de cumplir.
# Un grupo cumple si llega a `min_ac` de autocontencion y a `min_viajes`.
# M: matriz de viajes (con diagonal). V: matriz logica de vecindad.
unir_hasta_cumplir <- function(M, V, min_ac, min_viajes) {
  n <- nrow(M)
  grupo <- seq_len(n)
  vivo <- rep(TRUE, n)
  diag(V) <- FALSE
  sale <- rowSums(M)
  llega <- colSums(M)
  repeat {
    puntaje <- pmin(diag(M) / pmax(sale, llega) / min_ac, 1) *
      pmin(pmax(sale, llega) / min_viajes, 1)
    puntaje[!vivo] <- Inf
    k <- which.min(puntaje)
    if (puntaje[k] >= 1) break
    cand <- which(V[k, ] & vivo)
    if (!length(cand)) stop("Grupo sin vecinos: ", k)
    # Indice de Smart: peso del vinculo en relacion con el tamano de ambos
    vinculo <- M[k, cand]^2 / (sale[k] * llega[cand]) +
      M[cand, k]^2 / (sale[cand] * llega[k])
    j <- cand[which.max(vinculo)]
    M[j, ] <- M[j, ] + M[k, ]
    M[, j] <- M[, j] + M[, k]
    M[k, ] <- 0
    M[, k] <- 0
    V[j, ] <- V[j, ] | V[k, ]
    V[, j] <- V[j, ]
    V[j, j] <- FALSE
    V[k, ] <- FALSE
    V[, k] <- FALSE
    sale[j] <- sale[j] + sale[k]
    llega[j] <- llega[j] + llega[k]
    vivo[k] <- FALSE
    grupo[grupo == k] <- j
  }
  match(grupo, unique(grupo))
}

# Corrige bordes: pasa una zona al grupo vecino si con el tiene mas viajes de los
# esperables por tamano que con el propio. No parte grupos ni deja que alguno
# pierda los minimos.
ajustar_bordes <- function(M, V, grupo, min_ac, min_viajes, pasadas = 10) {
  S <- M + t(M)
  k <- rowSums(S)
  total <- sum(S)
  diag(V) <- FALSE
  movidas <- 0
  cumple <- function(g, ids) {
    d <- M[g == ids, g == ids, drop = FALSE]
    t <- max(sum(M[g == ids, ]), sum(M[, g == ids]))
    sum(d) / t >= min_ac && t >= min_viajes
  }
  for (p in seq_len(pasadas)) {
    antes <- movidas
    for (z in seq_len(nrow(M))) {
      propio <- grupo[z]
      vecinos <- setdiff(unique(grupo[V[z, ]]), propio)
      if (!length(vecinos) || sum(grupo == propio) == 1) next
      exceso <- function(g) {
        m <- setdiff(which(grupo == g), z)
        sum(S[z, m]) - k[z] * sum(k[m]) / total
      }
      e <- vapply(vecinos, exceso, 0)
      if (max(e) <= exceso(propio)) next
      nuevo <- grupo
      nuevo[z] <- vecinos[which.max(e)]
      resto <- which(nuevo == propio)
      g <- igraph::graph_from_adjacency_matrix(V[resto, resto, drop = FALSE], "undirected")
      if (igraph::components(g)$no > 1) next
      if (!cumple(nuevo, propio) || !cumple(nuevo, nuevo[z])) next
      grupo <- nuevo
      movidas <- movidas + 1
    }
    if (movidas == antes) break
  }
  attr(grupo, "movidas") <- movidas
  grupo
}
