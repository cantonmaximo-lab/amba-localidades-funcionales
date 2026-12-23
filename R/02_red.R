# 02_red.R: de la matriz cruda a una red de viajes entre zonas vecinas.
source("R/00_config.R")
d <- fread(file.path(DIR_RAW, "avg_lab_octnov_2019.csv"), sep = "|", encoding = "UTF-8",
           colClasses = c(origen = "character", destino = "character", residencia = "character"))
# Totales publicados en el informe metodologico (tabla 3, laborable oct. 2019)
publicado <- c(HBEdu = 159383, HBO = 27897374, HBW = 6985336, NHB = 7107338)
leido <- d[profesional == "No", .(v = sum(viajes)), by = proposito]
chequear(all(abs(leido$v[match(names(publicado), leido$proposito)] - publicado) < 1),
         "los viajes por motivo coinciden con el informe oficial")

# Quedan afuera los viajes de quienes conducen por trabajo (taxi, reparto, etc.)
viajes <- d[profesional == "No", .(viajes = sum(viajes)), by = .(origen, destino, modo, proposito, distancia)]
rm(d); invisible(gc())

z <- st_read(file.path(DIR_INT, "zonas", "zonficacion.shp"), quiet = TRUE)
z <- st_transform(z[nchar(z$ID) == 8, ], CRS_PLANO)
z <- st_make_valid(z[order(z$ID), ])
z$partido <- partido_de(z$ID)
chequear(nrow(z) == 2010 && !anyDuplicated(z$ID), "2.010 zonas unicas")
chequear(all(c(viajes$origen, viajes$destino) %in% z$ID), "todas las zonas de la matriz estan en el mapa")

matriz <- function(v) {
  b <- v[, .(v = sum(viajes)), by = .(origen, destino)]
  M <- matrix(0, nrow(z), nrow(z), dimnames = list(z$ID, z$ID))
  M[cbind(match(b$origen, z$ID), match(b$destino, z$ID))] <- b$v
  M
}
M <- matriz(viajes)
con_viajes <- rowSums(M) > 0 & colSums(M) > 0
message("  zonas sin viajes, fuera del analisis: ", paste(z$ID[!con_viajes], collapse = ", "))
z <- z[con_viajes, ]
M <- M[con_viajes, con_viajes]

# Vecindad: zonas que se tocan, con 20 m de tolerancia por imprecisiones del trazado
nb <- st_intersects(st_buffer(z, 20), z)
V <- matrix(FALSE, nrow(z), nrow(z))
for (i in seq_along(nb)) V[i, nb[[i]]] <- TRUE
V <- V | t(V)
chequear(components(graph_from_adjacency_matrix(V, "undirected"))$no == 1, "el territorio es continuo")
saveRDS(list(M = M, V = V, z = z, trabajo = matriz(viajes[proposito == "HBW"]),
             publico = matriz(viajes[modo == "TP"])), file.path(DIR_INT, "red.rds"))
saveRDS(viajes, file.path(DIR_INT, "viajes.rds"))
