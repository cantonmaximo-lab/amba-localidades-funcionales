# 05_mapa.R: fichas de cada localidad, archivos de salida y mapa en Leaflet.
source("R/00_config.R"); source("R/regionalizar.R")
library(leaflet)
L <- readRDS(file.path(DIR_INT, "localidades.rds")); red <- readRDS(file.path(DIR_INT, "red.rds"))
z <- L$z; M <- red$M
nombres <- fread("data/nombres.csv", encoding = "UTF-8", colClasses = c(centro = "character"))
partido_nom <- c(CABA = "CABA", "06028" = "Almirante Brown", "06035" = "Avellaneda", "06091" = "Berazategui",
  "06252" = "Escobar", "06260" = "Esteban Echeverría", "06270" = "Ezeiza", "06274" = "Florencio Varela",
  "06371" = "San Martín", "06408" = "Hurlingham", "06410" = "Ituzaingó", "06412" = "José C. Paz",
  "06427" = "La Matanza", "06434" = "Lanús", "06490" = "Lomas de Zamora", "06515" = "Malvinas Argentinas",
  "06539" = "Merlo", "06560" = "Moreno", "06568" = "Morón", "06638" = "Pilar", "06648" = "Presidente Perón",
  "06658" = "Quilmes", "06749" = "San Fernando", "06756" = "San Isidro", "06760" = "San Miguel",
  "06805" = "Tigre", "06840" = "Tres de Febrero", "06861" = "Vicente López")
chequear(all(z$partido %in% names(partido_nom)), "todos los partidos tienen nombre")

# Fichas ---------------------------------------------------------------------
fichas <- rbindlist(lapply(UMBRALES, function(u) {
  g <- z[[paste0("g", 100 * u)]]
  cz <- z$ID[L$centros[[paste0("g", 100 * u)]]]
  nom <- nombres[umbral == 100 * u][match(cz, centro), nombre]
  chequear(!anyNA(nom), sprintf("umbral %.0f: todas las localidades tienen nombre", 100 * u))
  A <- rowsum(t(rowsum(M, g)), g); S <- A + t(A); diag(S) <- 0
  rbindlist(lapply(seq_along(nom), function(k) {
    p <- sort(tapply(z$viajes[g == k], z$partido[g == k], sum), decreasing = TRUE)
    p <- p / sum(p); p <- p[p >= 0.03]
    o <- order(-S[k, ])[1:3]
    data.table(umbral = 100 * u, id = k, nombre = nom[k], centro = cz[k], zonas = sum(g == k),
               viajes_diarios = round(sum(A[k, ])), autocontencion = round(autocontencion(A)[k], 3),
               partidos = paste0(partido_nom[names(p)], " ", round(100 * p), " %", collapse = ", "),
               intercambio = paste0(nom[o], " (", round(100 * S[k, o] / (sum(S[k, ]))), " %)", collapse = ", "),
               borde_firme = if (u == UMBRAL_BASE) round(sum(z$viajes[g == k & z$estab >= .8]) / sum(z$viajes[g == k]), 2) else NA)
  }))
}))
fwrite(fichas, file.path(DIR_PROC, "localidades.csv"))
fwrite(data.table(zona = z$ID, partido = partido_nom[z$partido], localidad_40 = z$g40, localidad_50 = z$g50,
                  localidad_60 = z$g60, estabilidad = round(z$estab, 2), viajes_diarios = round(z$viajes)),
       file.path(DIR_PROC, "zonas.csv"))

# Geometrias livianas ----------------------------------------------------------
web <- st_transform(rmapshaper::ms_simplify(z[, c("ID", "partido", "g40", "g50", "g60", "estab")],
                                            keep = 0.12, keep_shapes = TRUE), CRS_PLANO)
chequear(identical(web$ID, z$ID), "la simplificacion conserva todas las zonas")
disolver <- function(campo) {
  s <- split(seq_len(nrow(web)), web[[campo]])
  g <- do.call(c, lapply(s, function(i) st_union(st_buffer(st_geometry(web)[i], 15))))
  st_transform(st_sf(clave = names(s), geometry = g), 4326)
}
partidos <- disolver("partido")
difuso <- st_transform(web[web$estab < 0.8, ], 4326)

# Pocos colores, distintos entre vecinas (paleta apta para daltonismo)
col6 <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#D55E00", "#F0E442")
colorear <- function(g) {
  n <- max(g); ady <- matrix(FALSE, n, n); w <- which(red$V, arr.ind = TRUE)
  ady[cbind(g[w[, 1]], g[w[, 2]])] <- TRUE; diag(ady) <- FALSE
  k <- integer(n)
  for (i in order(-rowSums(ady))) k[i] <- setdiff(seq_along(col6), k[ady[i, ]])[1]
  col6[k]
}
num <- function(x) format(round(x), big.mark = ".", decimal.mark = ",", trim = TRUE)
capas <- c("40" = "4 de cada 10 (más chicas)", "50" = "5 de cada 10 (la mayoría)", "60" = "6 de cada 10 (más grandes)")
m <- leaflet(options = leafletOptions(minZoom = 8, maxZoom = 18, zoomSnap = 0.25)) |>
  # Fondo oficial del IGN, sin clave. {-y} es la numeracion TMS.
  addTiles("https://wms.ign.gob.ar/geoserver/gwc/service/tms/1.0.0/mapabase_gris@EPSG%3A3857@png/{z}/{x}/{-y}.png",
           attribution = paste("<a href='https://www.ign.gob.ar/AreaServicios/Argenmap/Introduccion' target='_blank'>Instituto Geográfico Nacional</a> |",
                               "&copy; <a href='https://www.openstreetmap.org/copyright' target='_blank'>OpenStreetMap</a>"),
           options = tileOptions(minZoom = 3, maxZoom = 18)) |>
  addMapPane("areas", 410) |> addMapPane("limites", 420) |>
  fitBounds(-58.95, -35.03, -58.1, -34.28)
for (u in c("50", "40", "60")) {
  f <- fichas[umbral == as.numeric(u)]
  a <- disolver(paste0("g", u)); a <- a[order(as.integer(a$clave)), ]
  st_write(cbind(a, f[, .(nombre, viajes_diarios, autocontencion)]),
           file.path(DIR_PROC, paste0("localidades_", u, ".geojson")), delete_dsn = TRUE, quiet = TRUE)
  popup <- paste0("<div class='pp'><b>", f$nombre, "</b><br><b>", round(100 * f$autocontencion),
    " %</b> de sus viajes empieza y termina adentro<br>", num(f$viajes_diarios), " viajes por día laborable<hr>",
    "<b>Abarca:</b> ", f$partidos, "<br><b>Más intercambio con:</b> ", f$intercambio,
    if (u == "50") paste0("<hr>El ", round(100 * f$borde_firme), " % de sus viajes está en zonas con pertenencia firme"), "</div>")
  pts <- suppressWarnings(st_transform(st_point_on_surface(st_transform(a, CRS_PLANO)), 4326))
  m <- m |>
    addPolygons(data = a, group = capas[[u]], fillColor = colorear(z[[paste0("g", u)]]), fillOpacity = 0.5,
                color = "#fff", weight = 2, opacity = 1, popup = popup, label = f$nombre,
                options = pathOptions(pane = "areas"),
                highlightOptions = highlightOptions(weight = 3, color = "#111", bringToFront = TRUE))
  if (u == "50") m <- m |> addLabelOnlyMarkers(data = pts, group = capas[[u]], label = f$nombre,
    labelOptions = labelOptions(noHide = TRUE, direction = "center", textOnly = TRUE, className = "rotulo"))
}
m <- m |>
  addPolygons(data = difuso, group = "Bordes difusos", fillColor = "#222", fillOpacity = 0.35, stroke = FALSE,
              options = pathOptions(pane = "limites", interactive = FALSE)) |>
  addPolygons(data = partidos, group = "Límites de partidos y CABA", fill = FALSE, color = "#111", weight = 1.4,
              dashArray = "4 3", opacity = 0.9, options = pathOptions(pane = "limites", interactive = FALSE)) |>
  addLayersControl(baseGroups = unname(capas), overlayGroups = c("Límites de partidos y CABA", "Bordes difusos"),
                   options = layersControlOptions(collapsed = FALSE)) |>
  hideGroup(c("Bordes difusos", capas[["40"]], capas[["60"]])) |>
  showGroup(capas[["50"]]) |>
  addScaleBar(position = "bottomleft", options = scaleBarOptions(imperial = FALSE)) |>
  htmlwidgets::onRender(sprintf("function(el) {
    var map = this, c = el.querySelector('.leaflet-control-layers');
    var b = c.querySelector('.leaflet-control-layers-base'), t = document.createElement('div');
    t.className = 'tit'; t.textContent = 'Viajes que quedan adentro'; b.parentNode.insertBefore(t, b);
    b.querySelectorAll('input')[1].click();
    if (window.innerWidth < 600) { c.classList.add('chico'); t.textContent = 'Capas \\u25BE';
      c.classList.add('plegado'); t.onclick = function() { c.classList.toggle('plegado'); }; }
    function rot() { el.classList.toggle('lejos', map.getZoom() < 9.5); } map.on('zoomend', rot); rot();
    if (window.self !== window.top && L.Browser.touch) map.dragging.disable();
  }")) |>
  htmlwidgets::prependContent(htmltools::tags$style(htmltools::HTML("
    .leaflet-control-layers { font: 13px/1.6 system-ui, sans-serif; } .tit { font-weight: 600; }
    .plegado .leaflet-control-layers-base, .plegado .leaflet-control-layers-separator,
    .plegado .leaflet-control-layers-overlays { display: none; } .chico .tit { padding: 4px; cursor: pointer; }
    .leaflet-tooltip.rotulo { font: 600 11px/1.15 system-ui, sans-serif; color: #111; width: 96px; white-space: normal;
      text-align: center; text-shadow: 0 0 3px #fff, 0 0 3px #fff, 0 0 4px #fff; }
    .lejos .leaflet-tooltip.rotulo { display: none; }
    .pp { font: 13px/1.45 system-ui, sans-serif; } .pp hr { margin: 5px 0; border: 0; border-top: 1px solid #ddd; }")))
m$sizingPolicy$defaultHeight <- "100vh"
f <- file.path(normalizePath(DIR_DOCS), "mapa.html")
htmlwidgets::saveWidget(m, f, selfcontained = TRUE, title = "Localidades funcionales del AMBA")
unlink(file.path(DIR_DOCS, "mapa_files"), recursive = TRUE)
h <- readLines(f, warn = FALSE, encoding = "UTF-8")
h <- append(h, '<meta name="viewport" content="width=device-width, initial-scale=1">', after = grep("<head>", h, fixed = TRUE)[1])
writeLines(h, f, useBytes = TRUE)
message(sprintf("  mapa: %.1f MB", file.size(f) / 1e6))

# Cuanto se parten los partidos
x <- tapply(z$viajes, list(z$partido, z$g50), sum); x[is.na(x)] <- 0; x <- x / rowSums(x)
part <- data.table(partido = partido_nom[rownames(x)], localidades = rowSums(x > 0.05), mayor_parte = round(apply(x, 1, max), 3))
fwrite(part[order(mayor_parte)], file.path(DIR_OUT, "partidos_divididos.csv"))
print(part[mayor_parte < .8][order(mayor_parte)])
cat("viajes que cruzan un limite de partido:", 1 - sum(M[outer(z$partido, z$partido, "==")]) / sum(M), "\n")
print(fichas[umbral == 50, .(nombre, viajes_diarios, autocontencion, borde_firme)])
