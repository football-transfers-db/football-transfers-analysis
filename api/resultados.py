"""Ejecuta únicamente SELECT de 13_analisis.sql y genera tablas Markdown reales."""
import os
from pathlib import Path
from decimal import Decimal
import psycopg

ROOT=Path(__file__).resolve().parents[1]
sqltext=(ROOT/"sql/13_analisis.sql").read_text()
titles=[
    "Evolución anual y cobertura de importes",
    "Flujos internacionales por número de movimientos",
    "Balance por liga con importes conocidos",
    "Prima por edad y rol",
    "Concentración de gasto por liga receptora",
    "Tipos de movimiento por ventana",
]
def fmt(x):
    if x is None: return "ND"
    return str(x).replace("|",r"\|").replace("\n"," ")
def table(headers, rows):
    return "| "+" | ".join(headers)+" |\n| "+" | ".join("---" for _ in headers)+" |\n"+ "\n".join("| "+" | ".join(fmt(x) for x in row)+" |" for row in rows)
def main():
    blocks=["# Resultados del análisis", "Importes en millones de euros. ND significa desconocido, no cero. Resultados obtenidos de PostgreSQL, no estimaciones."]
    # El script no contiene punto y coma dentro de literales ni de comentarios.
    statements=[x.strip() for x in sqltext.split(";") if x.strip()]
    with psycopg.connect(os.environ["DATABASE_URL"]) as conn, conn.cursor() as cur:
        cur.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        for i,statement in enumerate(statements):
            cur.execute(statement)
            headers=[c.name for c in cur.description]
            rows=cur.fetchall()
            blocks.extend([f"## A{i+1}. {titles[i]}",table(headers,rows)])
            if i==0 and rows:
                peak=max(rows,key=lambda r:r[1])
                blocks.append(f"El año con más movimientos fue {peak[0]}, con {peak[1]} fichajes registrados. La cobertura de importes debe considerarse al comparar gasto.")
            if i==1 and rows:
                blocks.append(f"El flujo internacional más frecuente fue {rows[0][0]} → {rows[0][1]}, con {rows[0][2]} movimientos.")
            if i==2 and rows:
                blocks.append(f"El mayor saldo conocido de la tabla fue el de {rows[0][0]} ({fmt(rows[0][8])} millones). No es un balance financiero completo.")
            if i==3:
                blocks.append("El ratio mediano compara importe y valoración solo en eventos positivos; no generaliza a cesiones ni importes desconocidos.")
            if i==4 and rows:
                blocks.append(f"La primera liga por gasto conocido fue {rows[0][0]}, con una participación de {rows[0][4]}% del total conocido.")
            if i==5:
                blocks.append("Las categorías son inferencias del texto y no sustituyen la clasificación contractual oficial.")
    result="\n\n".join(blocks)+"\n"
    (ROOT/"docs/resultados.md").write_text(result,encoding="utf-8")
    # Incluir hallazgos en README, conforme a la rúbrica, sin duplicar al repetir.
    readme=ROOT/"README.md"
    base=readme.read_text().split("<!-- RESULTADOS_GENERADOS_INICIO -->")[0].rstrip()
    sections=[]
    for i in range(0,len(blocks)):
        if blocks[i].startswith("## A"):
            sections.append(blocks[i].replace("## ","#### ",1))
            if i+1<len(blocks):
                lines=blocks[i+1].splitlines()
                sections.append("\n".join(lines[:7]))
            if i+2<len(blocks) and not blocks[i+2].startswith("## A"):
                sections.append(blocks[i+2])
    readme.write_text(base+"\n\n<!-- RESULTADOS_GENERADOS_INICIO -->\n### Resultados obtenidos\n\nExtractos de hasta cinco filas por consulta. [Resultados completos](docs/resultados.md).\n\n"+"\n\n".join(sections)+"\n<!-- RESULTADOS_GENERADOS_FIN -->\n",encoding="utf-8")
    print("Resultados escritos en docs/resultados.md y README.md")
if __name__=="__main__":main()
