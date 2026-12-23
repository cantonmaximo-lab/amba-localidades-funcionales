# 07_mapa.R: fichas de cada localidad, archivos de salida y mapa en Leaflet.
source("R/00_config.R"); source("R/regionalizar.R")
library(leaflet)
L <- readRDS(file.path(DIR_INT, "localidades.rds")); red <- readRDS(file.path(DIR_INT, "red.rds"))
z <- L$z; M <- red$M
sube <- readRDS(file.path(DIR_INT, "sube.rds"))
z$sube24 <- sube$g$sube24
# Sin subidas o bajadas en 2024: quedan en blanco en la capa SUBE
z$sube24[rowSums(sube$M$sube24) == 0 | colSums(sube$M$sube24) == 0] <- NA
nombres <- fread("data/nombres.csv", encoding = "UTF-8", colClasses = "character")
partido_nom <- c(CABA = "CABA", "06028" = "Almirante Brown", "06035" = "Avellaneda", "06091" = "Berazategui",
  "06252" = "Escobar", "06260" = "Esteban Echeverría", "06270" = "Ezeiza", "06274" = "Florencio Varela",
  "06371" = "San Martín", "06408" = "Hurlingham", "06410" = "Ituzaingó", "06412" = "José C. Paz",
  "06427" = "La Matanza", "06434" = "Lanús", "06490" = "Lomas de Zamora", "06515" = "Malvinas Argentinas",
  "06539" = "Merlo", "06560" = "Moreno", "06568" = "Morón", "06638" = "Pilar", "06648" = "Presidente Perón",
  "06658" = "Quilmes", "06749" = "San Fernando", "06756" = "San Isidro", "06760" = "San Miguel",
  "06805" = "Tigre", "06840" = "Tres de Febrero", "06861" = "Vicente López")
chequear(all(z$partido %in% names(partido_nom)), "todos los partidos tienen nombre")

# Fichas ---------------------------------------------------------------------
centro_de <- function(M, g) sapply(sort(unique(g)), function(k) {
  i <- which(g == k); m <- M[i, i, drop = FALSE]; diag(m) <- 0; i[which.max(colSums(m))] })
# Cada recorte: matriz de viajes con que se hizo, grupos y nombre del campo
recortes <- list("50" = list(M = M, campo = "g50"), "40" = list(M = M, campo = "g40"),
                 "60" = list(M = M, campo = "g60"), sube24 = list(M = sube$M$sube24, campo = "sube24"))
fichas <- rbindlist(lapply(names(recortes), function(u) {
  M <- recortes[[u]]$M; g <- z[[recortes[[u]]$campo]]; viajes <- rowSums(M)
  i <- !is.na(g); M <- M[i, i]; g <- g[i]; viajes <- viajes[i]; z <- z[i, ]
  cz <- z$ID[centro_de(M, g)]
  nom <- nombres[umbral == u][match(cz, centro), nombre]
  chequear(!anyNA(nom), sprintf("recorte %s: todas las localidades tienen nombre", u))
  A <- rowsum(t(rowsum(M, g)), g); S <- A + t(A); diag(S) <- 0
  rbindlist(lapply(seq_along(nom), function(k) {
    p <- sort(tapply(viajes[g == k], z$partido[g == k], sum), decreasing = TRUE)
    p <- p / sum(p); p <- p[p >= 0.03]
    o <- order(-S[k, ])[1:3]
    data.table(recorte = u, id = k, nombre = nom[k], centro = cz[k], zonas = sum(g == k),
               viajes_diarios = round(sum(A[k, ])), autocontencion = round(autocontencion(A)[k], 3),
               partidos = paste0(partido_nom[names(p)], " ", round(100 * p), " %", collapse = ", "),
               intercambio = paste0(nom[o], " (", round(100 * S[k, o] / (sum(S[k, ]))), " %)", collapse = ", "),
               borde_firme = if (u == "50") round(sum(viajes[g == k & z$estab >= .8]) / sum(viajes[g == k]), 2) else NA)
  }))
}))
fwrite(fichas, file.path(DIR_PROC, "localidades.csv"))
fwrite(data.table(zona = z$ID, partido = partido_nom[z$partido], localidad_40 = z$g40, localidad_50 = z$g50,
                  localidad_60 = z$g60, localidad_sube_2024 = z$sube24, estabilidad = round(z$estab, 2), viajes_diarios = round(z$viajes)),
       file.path(DIR_PROC, "zonas.csv"))

# Geometrias livianas ----------------------------------------------------------
web <- st_transform(rmapshaper::ms_simplify(z[, c("ID", "partido", "g40", "g50", "g60", "sube24", "estab")],
                                            keep = 0.12, keep_shapes = TRUE), CRS_PLANO)
chequear(identical(web$ID, z$ID), "la simplificacion conserva todas las zonas")
# Une zonas por sus bordes compartidos: sin huecos ni vertices de mas
liviano <- function(g) st_set_precision(st_transform(g, 4326), 1e5) |> st_as_binary() |> st_as_sfc(crs = 4326)
disolver <- function(campo) {
  d <- rmapshaper::ms_dissolve(web[!is.na(web[[campo]]), ], field = campo)
  st_sf(clave = as.character(d[[campo]]), geometry = liviano(st_geometry(d)))
}
partidos <- disolver("partido")
web$difuso <- web$estab < 0.8
difuso <- disolver("difuso"); difuso <- difuso[difuso$clave == "TRUE", ]

# Pocos colores, distintos entre vecinas (paleta apta para daltonismo)
col6 <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#D55E00", "#F0E442")
colorear <- function(g) {
  n <- max(g, na.rm = TRUE); ady <- matrix(FALSE, n, n); w <- which(red$V, arr.ind = TRUE)
  par <- cbind(g[w[, 1]], g[w[, 2]]); ady[par[complete.cases(par), ]] <- TRUE; diag(ady) <- FALSE
  k <- integer(n)
  for (i in order(-rowSums(ady))) k[i] <- setdiff(seq_along(col6), k[ady[i, ]])[1]
  col6[k]
}
num <- function(x) format(round(x), big.mark = ".", decimal.mark = ",", trim = TRUE)
capas <- c("50" = "La mitad o más queda adentro", "40" = "4 de cada 10 (más chicas)",
           "60" = "6 de cada 10 (más grandes)", sube24 = "La mitad o más, según SUBE")
m <- leaflet(options = leafletOptions(minZoom = 8, maxZoom = 18, zoomSnap = 0.25)) |>
  # Fondo oficial del IGN, sin clave. {-y} es la numeracion TMS.
  addTiles("https://wms.ign.gob.ar/geoserver/gwc/service/tms/1.0.0/mapabase_gris@EPSG%3A3857@png/{z}/{x}/{-y}.png",
           attribution = paste("<a href='https://www.ign.gob.ar/AreaServicios/Argenmap/Introduccion' target='_blank'>Instituto Geográfico Nacional</a> |",
                               "&copy; <a href='https://www.openstreetmap.org/copyright' target='_blank'>OpenStreetMap</a>"),
           options = tileOptions(minZoom = 3, maxZoom = 18, opacity = 0.6)) |>
  addMapPane("areas", 410) |> addMapPane("limites", 420) |>
  fitBounds(-58.95, -35.03, -58.1, -34.28)
for (u in names(capas)) {
  f <- fichas[recorte == u]
  a <- disolver(recortes[[u]]$campo); a <- a[order(as.integer(a$clave)), ]
  st_write(cbind(a, f[, .(nombre, viajes_diarios, autocontencion)]),
           file.path(DIR_PROC, paste0("localidades_", u, ".geojson")), delete_dsn = TRUE, quiet = TRUE)
  popup <- paste0("<div class='pp'><b>", f$nombre, "</b><br><b>", round(100 * f$autocontencion),
    " %</b> de sus viajes empieza y termina adentro<br>", num(f$viajes_diarios), if (u == "sube24") " viajes en transporte público por día (octubre de 2024)<hr>" else " viajes por día laborable (2019)<hr>",
    "<b>Abarca:</b> ", f$partidos, "<br><b>Más intercambio con:</b> ", f$intercambio,
    if (u == "50") paste0("<hr>El ", round(100 * f$borde_firme), " % de sus viajes está en zonas con pertenencia firme"), "</div>")
  pts <- suppressWarnings(st_transform(st_point_on_surface(st_transform(a, CRS_PLANO)), 4326))
  m <- m |>
    addPolygons(data = a, group = capas[[u]], fillColor = colorear(z[[recortes[[u]]$campo]]), fillOpacity = 0.5,
                color = "#fff", weight = 2, opacity = 1, popup = popup, label = f$nombre,
                options = pathOptions(pane = "areas"),
                highlightOptions = highlightOptions(weight = 3, color = "#111", bringToFront = TRUE))
  m <- m |> addLabelOnlyMarkers(data = pts, group = capas[[u]], label = f$nombre,
    labelOptions = labelOptions(noHide = TRUE, direction = "center", textOnly = TRUE, className = paste0("rotulo r", u)))
}
m <- m |>
  addPolygons(data = difuso, group = "Bordes difusos", fillColor = "#222", fillOpacity = 0.35, stroke = FALSE,
              options = pathOptions(pane = "limites", interactive = FALSE)) |>
  addPolygons(data = partidos, group = "Límites de partidos y CABA", fill = FALSE, color = "#111", weight = 1.4,
              dashArray = "4 3", opacity = 0.9, options = pathOptions(pane = "limites", interactive = FALSE)) |>
  addLayersControl(baseGroups = unname(capas), overlayGroups = c("Límites de partidos y CABA", "Bordes difusos"),
                   options = layersControlOptions(collapsed = FALSE)) |>
  hideGroup(c("Bordes difusos", unname(capas[-1]))) |>
  showGroup(capas[["50"]]) |>
  addScaleBar(position = "bottomleft", options = scaleBarOptions(imperial = FALSE)) |>
  htmlwidgets::onRender("function(el) {
    var map = this, c = el.querySelector('.leaflet-control-layers'), dentro = window.self !== window.top;
    document.documentElement.lang = 'es';
    var b = c.querySelector('.leaflet-control-layers-base'), o = c.querySelector('.leaflet-control-layers-overlays');
    function texto(tag, clase, t) { var e = document.createElement(tag); e.className = clase; e.textContent = t; return e; }
    var op = b.querySelectorAll('label');
    b.insertBefore(texto('div', 'sub', 'Todos los viajes (celulares, 2019)'), op[0]);
    b.insertBefore(texto('div', 'sub', 'Solo transporte público (2024)'), op[3]);
    o.insertBefore(texto('div', 'sub', 'Agregar'), o.firstChild);
    o.appendChild(texto('div', 'nota', 'Difusos: zonas que cambian de grupo si los datos varían un poco. Solo para la primera opción.'));
    o.appendChild(texto('div', 'nota', 'Los colores solo separan vecinas. En SUBE, lo que queda sin color no tiene viajes registrados.'));
    op[0].querySelector('input').click();
    b.addEventListener('change', function() { if (window.innerWidth < 600) plegar(true); });
    var t = texto('button', 'tit', 'Capas'), lista = c.querySelector('.leaflet-control-layers-list');
    t.type = 'button'; lista.insertBefore(t, lista.firstChild);
    function plegar(si) { c.classList.toggle('plegado', si); t.setAttribute('aria-expanded', String(!si)); }
    t.onclick = function() { plegar(!c.classList.contains('plegado')); }; plegar(window.innerWidth < 600);
    var ir = L.control({position: 'bottomright'}), tactil = L.Browser.touch && L.Browser.mobile;
    ir.onAdd = function() { var a = L.DomUtil.create('a', 'ir'); a.href = dentro ? location.href : './';
      a.target = '_top'; L.DomEvent.disableClickPropagation(a); a.textContent = dentro ? 'Pantalla completa' : 'Volver a la explicación'; return a; };
    ir.addTo(map);
    function rot() { var n = map.getZoom(); el.classList.toggle('lejos', n < 9.5); el.classList.toggle('medio', n < 10.5); }
    map.on('zoomend', rot); rot();
    if (dentro && tactil) map.dragging.disable();
  }") |>
  htmlwidgets::prependContent(htmltools::tags$style(htmltools::HTML("
    .leaflet-control-layers { font: 14px/1.5 system-ui, sans-serif; max-width: 250px; }
    .leaflet-control-layers label { padding: 3px 0; font-size: 14px; } .leaflet-control-layers-separator { display: none; }
    .tit { display: block; width: 100%; border: 0; background: none; font: 600 15px system-ui, sans-serif; text-align: left;
      padding: 6px 2px; cursor: pointer; color: #111; } .tit::after { content: ' \\25B4'; } .plegado .tit::after { content: ' \\25BE'; }
    .sub { font-weight: 600; margin-top: 7px; } .nota { font-size: 12px; line-height: 1.35; color: #555; margin-top: 5px; }
    .plegado .leaflet-control-layers-base, .plegado .leaflet-control-layers-overlays { display: none; }
    .ir { background: #fff; border-radius: 5px; padding: 9px 12px; font: 600 13px system-ui, sans-serif; color: #005a8d !important;
      box-shadow: 0 1px 4px rgba(0,0,0,.4); text-decoration: none; }
    @media (max-width: 599px) { .leaflet-control-layers label { padding: 8px 0; } .tit { padding: 10px 4px; min-width: 76px; } }
    .leaflet-tooltip.rotulo { font: 600 11px/1.15 system-ui, sans-serif; color: #111; width: 96px; white-space: normal;
      text-align: center; text-shadow: 0 0 3px #fff, 0 0 3px #fff, 0 0 4px #fff; }
    .lejos .leaflet-tooltip.rotulo, .medio .leaflet-tooltip.r40 { display: none; }
    .pp { font: 14px/1.45 system-ui, sans-serif; } .pp hr { margin: 5px 0; border: 0; border-top: 1px solid #ddd; }")))
m$sizingPolicy$defaultHeight <- "100vh"
f <- file.path(normalizePath(DIR_DOCS), "mapa.html")
htmlwidgets::saveWidget(m, f, selfcontained = TRUE, title = "Localidades funcionales del AMBA")
unlink(file.path(DIR_DOCS, "mapa_files"), recursive = TRUE)
h <- readLines(f, warn = FALSE, encoding = "UTF-8")
h <- append(h, '<meta name="viewport" content="width=device-width, initial-scale=1">', after = grep("<head>", h, fixed = TRUE)[1])
writeLines(h, f, useBytes = TRUE)
message(sprintf("  mapa: %.1f MB", file.size(f) / 1e6))

# La pagina: tabla de localidades y enlace al mapa con version, para que el
# navegador no muestre una copia vieja guardada
fila <- function(f) paste0("<tr><td>", f$nombre, "</td><td>", num(f$viajes_diarios / 1000), "</td><td>",
                           round(100 * f$autocontencion), "&nbsp;%</td><td>", gsub(" %", "&nbsp;%", f$partidos), "</td></tr>", collapse = "\n")
i <- file.path(DIR_DOCS, "index.html"); h <- paste(readLines(i, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
for (u in c("50", "sube24"))
  h <- sub(sprintf("(?s)(<tbody id=\"t%s\">).*?(</tbody>)", u),
           paste0("\\1", fila(fichas[recorte == u][order(-viajes_diarios)]), "\\2"), h, perl = TRUE)
h <- gsub("mapa\\.html(\\?v=[0-9a-f]+)?", paste0("mapa.html?v=", substr(tools::md5sum(f), 1, 8)), h)
writeLines(h, i, useBytes = TRUE)

# Cuanto se parten los partidos
x <- tapply(z$viajes, list(z$partido, z$g50), sum); x[is.na(x)] <- 0; x <- x / rowSums(x)
part <- data.table(partido = partido_nom[rownames(x)], localidades = rowSums(x > 0.05), mayor_parte = round(apply(x, 1, max), 3))
fwrite(part[order(mayor_parte)], file.path(DIR_OUT, "partidos_divididos.csv"))
print(part[mayor_parte < .8][order(mayor_parte)])
cat("viajes que cruzan un limite de partido:", 1 - sum(M[outer(z$partido, z$partido, "==")]) / sum(M), "\n")
print(fichas[recorte == "50", .(nombre, viajes_diarios, autocontencion, borde_firme)])
