# Localidades funcionales del AMBA

¿Cómo sería el mapa del Área Metropolitana de Buenos Aires si las localidades se definieran por los traslados diarios y no por los límites municipales? Este proyecto agrupa 2.009 zonas de transporte según de dónde a dónde viaja la gente. Usa solo datos públicos y está hecho en R.

**[Ver el mapa](https://cantonmaximo-lab.github.io/amba-localidades-funcionales/)**

## Qué es una localidad funcional

Un conjunto de zonas vecinas donde **la mayoría de los viajes diarios empieza y termina adentro**. A esa proporción la llamo autocontención. El corte en 50 % sale de la definición. El mapa muestra también 40 % y 60 %, porque no hay un único número correcto de localidades.

## Resultados

- Con el criterio del 50 % salen **23 localidades**. En promedio, el 66 % de los viajes queda adentro.
- **El límite entre la Ciudad y La Matanza pesa menos que los viajes.** Mataderos, Liniers y Villa Lugano quedan en la misma localidad que San Justo y Ramos Mejía. Esa parte reúne el 10 % de los viajes de CABA.
- **La Matanza se divide en dos:** San Justo y alrededores por un lado, Laferrere y González Catán por el otro.
- **10 de las 28 jurisdicciones están repartidas**, es decir, ninguna localidad reúne el 80 % de sus viajes. Las más divididas son Escobar, Morón, Tres de Febrero y Tigre.
- El 37 % de los viajes cruza un límite de partido o de la Ciudad.

El detalle está en [`localidades.csv`](data/processed/localidades.csv) y [`partidos_divididos.csv`](output/partidos_divididos.csv).

## Datos

| Dato | Fuente | Fecha |
|---|---|---|
| Matriz de viajes por telefonía móvil, día laborable promedio | [BA Data](https://data.buenosaires.gob.ar/dataset/viajes-amba-pandemia), proyecto del Banco Mundial | oct.-nov. 2019 |
| Zonas de transporte (CABA y 27 partidos) | ídem | 2019-2021 |
| Encuesta de Movilidad Domiciliaria (ENMODO) | [BA Data](https://data.buenosaires.gob.ar/dataset/encuesta-movilidad-domiciliaria) | 2018 |

¿Por qué no SUBE? Porque solo registra transporte público, que en la ENMODO suma el 38 % de los viajes, y porque el destino hay que inferirlo.

## Método

1. **Red.** Matriz de viajes zona a zona, con todos los motivos y modos. Se excluyen los viajes de quienes conducen por trabajo (22,6 % del total).
2. **Agrupamiento.** Cada zona empieza sola. Se toma el grupo más lejos de cumplir y se lo une al vecino con el que tiene el vínculo más fuerte en relación con el tamaño de ambos. Se repite hasta que todos cumplen con la autocontención y con 100 mil viajes diarios. Es la lógica de las áreas de mercado laboral de [Istat](https://www.istat.it/en/files/2016/03/Description-of-the-LabourMarketAreas-algorithm.pdf) y Coombes y Bond (2008), aplicada a todos los viajes. El algoritmo es una versión propia y simplificada.
3. **Ajuste de bordes.** Una zona cambia de grupo si con el vecino tiene más viajes de los esperables por tamaño que con el propio, siempre que nadie quede partido ni deje de cumplir.
4. **Nombres.** Los puse a mano, según el centro que más viajes atrae y las áreas principales que abarca cada localidad ([`nombres.csv`](data/nombres.csv)). No son nombres oficiales.

## ¿Se puede confiar?

**En los datos, con una salvedad.** Los flujos entre partidos distintos se parecen mucho a los de la ENMODO (r = 0,97; sin CABA, 0,96). Pero la matriz cuenta pocos viajes cortos: los de menos de 1 km son el 11 %, contra 29 % en la encuesta. Por eso la autocontención real probablemente sea mayor que la que muestra el mapa.

**En los bordes, según dónde.** Repetí la delimitación 40 veces alterando los flujos al azar (alrededor de 20 %). El resultado se mantiene parecido (ARI mediano de 0,90, donde 1 es idéntico) y salen entre 21 y 27 localidades. Las zonas que en más del 20 % de las corridas se separan de su centro reúnen el 16 % de los viajes. Se ven con la capa "Bordes difusos".

| Recorte | Grupos | Parecido con el mapa (ARI) | Viajes internos |
|---|---|---|---|
| **Localidades funcionales (50 %)** | 23 | 1 | 66 % |
| Partidos y CABA | 28 | 0,76 | 63 % |
| Solo viajes al trabajo | 18 | 0,83 | 68 % |
| Solo transporte público | 19 | 0,79 | 66 % |
| Mínimo de 50 mil viajes | 24 | 0,71 | 62 % |
| Mínimo de 200 mil viajes | 23 | 1 | 66 % |
| Comunidades (Leiden) | 8 | 0,70 | 76 % |

Los viajes internos dependen de la cantidad de grupos: con menos grupos, siempre queda más adentro.

## Límites

- **Es una foto de 2019**, anterior a la pandemia.
- **No cubre todo el AMBA.** Faltan La Plata, Luján y General Rodríguez, entre otros. En las zonas del borde no se ven los viajes hacia afuera, así que su autocontención está sobrestimada.
- **Los viajes son una estimación** hecha a partir de celulares. Chicos y adolescentes están mal representados, y casi no aparecen los viajes a la escuela.
- **Función no es identidad.** El mapa muestra por dónde se mueve la gente, no a qué lugar siente que pertenece.
- **Es descriptivo.** No explica por qué los viajes se organizan así.
- Una zona de CABA no tiene viajes en la matriz (20160201) y queda sin asignar.

## Antecedentes

- Usach, Garrido-Yserte y Gallo-Rivera (2017), [Organización territorial y funcional de la metrópoli de Buenos Aires](https://www.redalyc.org/journal/196/19649429005/19649429005.pdf), EURE. Identifican subcentros de empleo con la ENMODO 2009-2010, a escala de partido.
- Morel-Balbi y Kirkley (2024), [Urban Boundary Delineation from Commuting Data](https://arxiv.org/abs/2405.04911). Muestran por qué conviene exigir contigüidad.

## Cómo reproducirlo

Desde la carpeta del repo, en orden: `R/01_descarga.R`, `02_red.R`, `03_validacion.R`, `04_localidades.R`, `05_mapa.R`. La descarga pesa 1,3 GB y puede tardar. El resto corre en unos minutos.

Paquetes: `data.table`, `sf`, `igraph`, `leaflet`, `htmlwidgets`, `rmapshaper`, `readxl`, `archive`.
