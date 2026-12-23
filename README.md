# Localidades funcionales del AMBA

¿Cómo sería el mapa del Área Metropolitana de Buenos Aires si las localidades se definieran por los traslados diarios y no por los límites municipales? Este proyecto agrupa 2.009 zonas de transporte según de dónde a dónde viaja la gente. Usa solo datos públicos y está hecho en R.

**[Ver el mapa](https://cantonmaximo-lab.github.io/amba-localidades-funcionales/)**

## Qué es una localidad funcional

Un conjunto de zonas vecinas donde **la mayoría de los viajes diarios empieza y termina adentro**. A esa proporción la llamo autocontención. El corte en 50 % sale de la definición. El mapa muestra también 40 % y 60 %, porque no hay un único número correcto de localidades.

## Resultados

**Con todos los viajes (celulares, 2019)**

- Con el criterio del 50 % salen **23 localidades**. En conjunto, el 66 % de los viajes queda adentro de alguna.
- **Mataderos, Liniers y Villa Lugano quedan con San Justo y Ramos Mejía**, no con el resto de la Ciudad. Esa parte reúne el 10 % de los viajes de CABA.
- **La Matanza se divide en dos:** San Justo y alrededores por un lado, Laferrere y González Catán por el otro.
- **10 de las 28 jurisdicciones están repartidas**, es decir, ninguna localidad reúne el 80 % de sus viajes. Las más divididas son Escobar, Morón, Tres de Febrero y Tigre.
- El 37 % de los viajes cruza un límite de partido o de la Ciudad.

**Solo con transporte público (SUBE, octubre de 2024)**

- Salen **20 localidades**, más parecidas a los partidos (ARI 0,83, contra 0,76 del mapa principal).
- **La Ciudad y La Matanza aparecen casi enteras**: cada una reúne más del 95 % de sus viajes en una sola localidad. La unión de Mataderos con San Justo no aparece.
- Vicente López, San Isidro y San Fernando se juntan. También Moreno, Ituzaingó y Hurlingham.
- **2019 y 2024 dan casi lo mismo** (ARI 0,87). Esa diferencia es del tamaño de la que produce el azar (0,88).

El detalle está en [`localidades.csv`](data/processed/localidades.csv), [`partidos_divididos.csv`](output/partidos_divididos.csv) y [`sube_resumen.csv`](output/sube_resumen.csv).

## Datos

| Dato | Fuente | Fecha |
|---|---|---|
| Matriz de viajes por telefonía móvil, día laborable promedio | [BA Data](https://data.buenosaires.gob.ar/dataset/viajes-amba-pandemia), proyecto del Banco Mundial | oct.-nov. 2019 |
| Zonas de transporte (CABA y 27 partidos) | ídem | 2019-2021 |
| Encuesta de Movilidad Domiciliaria (ENMODO) | [BA Data](https://data.buenosaires.gob.ar/dataset/encuesta-movilidad-domiciliaria) | 2018 |
| Viajes en transporte público, SUBE | [BA Data](https://data.buenosaires.gob.ar/dataset/viajes-etapas-transporte-publico) | 23/10/2019 y 16/10/2024 |
| Radios censales, para ubicar la encuesta | [Censo 2022, copia derivada](https://huggingface.co/datasets/pedroorden/censoargentino) | 2022 |

¿Por qué SUBE no es la base? Porque solo registra transporte público, que en la ENMODO suma el 38 % de los viajes. Además, el destino se infiere de la siguiente vez que se usa la tarjeta, y los extremos del viaje son paradas, no la casa ni el trabajo. Sirve como otra lectura: qué lugares conecta el transporte público.

## Método

1. **Red.** Matriz de viajes zona a zona, con todos los motivos y modos. Se excluyen los viajes de quienes conducen por trabajo (22,6 % del total).
2. **Agrupamiento.** Cada zona empieza sola. Se toma el grupo más lejos de cumplir y se lo une al vecino con el que tiene el vínculo más fuerte en relación con el tamaño de ambos. Se repite hasta que todos cumplen con la autocontención y con 100 mil viajes diarios. Es la lógica de las áreas de mercado laboral de [Istat](https://www.istat.it/en/files/2016/03/Description-of-the-LabourMarketAreas-algorithm.pdf) y Coombes y Bond (2008), aplicada a todos los viajes. El algoritmo es una versión propia y simplificada.
3. **Ajuste de bordes.** Una zona cambia de grupo si con el vecino tiene más viajes de los esperables por tamaño que con el propio, siempre que nadie quede partido ni deje de cumplir.
4. **Lectura con SUBE.** Mismo método, umbral y tamaño mínimo relativo. Uso el 88 % de los viajes de 2019 y el 86 % de los de 2024: quedan afuera los que tienen alguna etapa sin destino y los que salen del área. Las zonas sin viajes registrados quedan sin color.
5. **Nombres.** Los puse a mano, según el centro que más viajes atrae y las áreas principales que abarca cada localidad ([`nombres.csv`](data/nombres.csv)). No son nombres oficiales.

## ¿Se puede confiar?

El análisis es descriptivo y exploratorio. Estas son todas las pruebas que hice, también las que no favorecen al mapa. Los números están en [`rigor_resumen.csv`](output/rigor_resumen.csv), [`rigor_variantes.csv`](output/rigor_variantes.csv) y [`encuesta_localidades.csv`](output/encuesta_localidades.csv).

**Una encuesta que no se usó para dibujar el mapa coincide en lo básico.** En la ENMODO 2018, las 23 localidades retienen más de la mitad de sus viajes. En 20, todo el intervalo de confianza del 95 % queda arriba de 50 %. Las otras tres son Ingeniero Maschwitz, Ezeiza y Hurlingham. Usé 39.223 de los 59.452 viajes, los que pude ubicar en una zona. Entre partidos distintos, los flujos se parecen a los de la matriz (Pearson 0,97, que pesa más los flujos grandes; Spearman 0,88).

**Los partidos no retienen menos en la encuesta.** Retienen el 75,5 % de los viajes (74,6 a 76,3), contra 73,9 % (73,1 a 74,7) de las localidades. En los datos de celulares es al revés: 63 % contra 66 %. El mapa ofrece otro recorte, no uno que retenga más. Sí retiene más que recortes al azar con 23 grupos: esos llegan a 55 % en la mediana, y en ninguno de los 200 que probé todos los grupos alcanzan el 50 %.

**La cantidad de localidades no es firme.** La matriz cuenta pocos viajes de menos de 1 km: 11 %, contra 29 % en la encuesta. Si se corrige el peso de cada distancia con la encuesta, salen 33 localidades más chicas, con un parecido de apenas 0,45. La división de La Matanza y la unión de Mataderos con San Justo se mantienen.

**Al azar.** Repetí la delimitación 40 veces alterando los flujos (alrededor de 20 %). El parecido mediano es 0,90 (ARI, donde 1 es idéntico) y salen entre 21 y 27 localidades.

- La Matanza se divide en 38 de las 40.
- Mataderos, Liniers y Lugano quedan con San Justo en 32.
- Las jurisdicciones repartidas van de 7 a 13.
- Las zonas menos estables reúnen el 16 % de los viajes. Son la capa "Bordes difusos".

**Con otros recortes y métodos.**

| Recorte | Grupos | Parecido con el mapa (ARI) | Viajes internos |
|---|---|---|---|
| **Localidades funcionales (50 %)** | 23 | 1 | 66 % |
| Partidos y CABA | 28 | 0,76 | 63 % |
| Viajes cortos corregidos | 33 | 0,45 | 55 % |
| SUBE 2024 | 20 | 0,71 | 66 % |
| SUBE 2019 | 17 | 0,68 | 68 % |
| Solo viajes al trabajo (celulares) | 18 | 0,83 | 68 % |
| Solo transporte público (celulares) | 19 | 0,79 | 66 % |
| Mínimo de 50 mil viajes | 24 | 0,71 | 62 % |
| Mínimo de 200 mil viajes | 23 | 1 | 66 % |
| Comunidades (Leiden), resolución 1 | 8 | 0,70 | 76 % |
| Comunidades (Leiden), resolución 2 | 17 | 0,46 | 64 % |
| Comunidades (Leiden), resolución 3 | 26 | 0,45 | 59 % |

Los viajes internos están medidos con la matriz de celulares y dependen de la cantidad de grupos: con menos grupos, queda más adentro. **Leiden, con una cantidad parecida de grupos, da un mapa bastante distinto.** Ese método no exige que la mitad de los viajes quede adentro ni que cada grupo sea continuo. El resultado depende entonces de la definición elegida.

**Las dos fuentes no coinciden sobre el transporte público.** Con los viajes en transporte público de la matriz de celulares, Mataderos queda con San Justo. Con SUBE, no. No sé cuál se acerca más a la realidad.

## Límites

- **Es una foto de 2019**, anterior a la pandemia.
- **SUBE son dos días hábiles**, uno por año, con destinos inferidos.
- **No cubre todo el AMBA.** Faltan La Plata, Luján y General Rodríguez, entre otros. En las zonas del borde no se ven los viajes hacia afuera, así que su autocontención está sobrestimada.
- **Los viajes son una estimación** hecha a partir de celulares. Chicos y adolescentes están mal representados, y casi no aparecen los viajes a la escuela.
- **Función no es identidad.** El mapa muestra por dónde se mueve la gente, no a qué lugar siente que pertenece.
- **Es descriptivo.** No explica por qué los viajes se organizan así.
- Una zona de CABA no tiene viajes en la matriz (20160201) y queda sin asignar.

## Antecedentes

- Usach, Garrido-Yserte y Gallo-Rivera (2017), [Organización territorial y funcional de la metrópoli de Buenos Aires](https://www.redalyc.org/journal/196/19649429005/19649429005.pdf), EURE. Identifican subcentros de empleo con la ENMODO 2009-2010, a escala de partido.
- Morel-Balbi y Kirkley (2024), [Urban Boundary Delineation from Commuting Data](https://arxiv.org/abs/2405.04911). Muestran por qué conviene exigir contigüidad.

## Cómo reproducirlo

Desde la carpeta del repo, en orden: `R/01_descarga.R`, `02_red.R`, `03_validacion.R`, `04_localidades.R`, `05_sube.R`, `06_rigor.R`, `07_mapa.R`. La descarga pesa 3,2 GB y puede tardar. El resto corre en unos minutos.

`R/aux_radios.py` arma `data/radios_encuesta.csv`, que ya está en el repo.

Paquetes: `data.table`, `sf`, `igraph`, `leaflet`, `htmlwidgets`, `rmapshaper`, `readxl`, `archive`.
