"""Ubica los radios censales de la ENMODO: un punto interior por radio.
Usa los poligonos del Censo 2022 (Hugging Face, pedroorden/censoargentino, radios-2022.parquet).
La encuesta usa codigos anteriores; 8.165 de 9.462 siguen existiendo.
Uso: python R/aux_radios.py data/raw/radios-2022.parquet codigos.txt data/radios_encuesta.csv"""
import sys
import pyarrow.parquet as pq
import shapely

parquet, codigos, salida = sys.argv[1:4]
usados = {int(x) for x in open(codigos) if x.strip()}
t = pq.read_table(parquet, columns=["COD_2022", "geometry"], filters=[("PROV", "in", ["02", "06"])])
p = shapely.point_on_surface(shapely.from_wkb(t["geometry"].to_pylist()))
with open(salida, "w") as f:
    f.write("radio,lon,lat\n")
    for k, x, y in zip(t["COD_2022"].to_pylist(), shapely.get_x(p), shapely.get_y(p)):
        # En CABA el censo numera las comunas de 7 en 7 (007 es la 1); la encuesta, de 1 a 15
        n = 20_000_000 + int(k[2:5]) // 7 * 10_000 + int(k[5:]) if k[:2] == "02" else int(k)
        if n in usados:
            f.write(f"{n},{x:.5f},{y:.5f}\n")
