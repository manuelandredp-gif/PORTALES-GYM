"""Importa datos NUMÉRICOS públicos del INS, conserva fuente y valores desconocidos.

No copia instrucciones de recetas. Ejecutar desde raíz; no requiere API key.
Las instrucciones culinarias propias se mantienen en un catálogo independiente.
"""
import csv
import json
import re
import time
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://tablasperuanas.ins.gob.pe/index.php/"

class FoodTable(HTMLParser):
    def __init__(self):
        super().__init__()
        self.rows, self.row, self.cell = [], None, None
    def handle_starttag(self, tag, attrs):
        if tag == "tr": self.row = []
        if tag == "td" and self.row is not None: self.cell = []
    def handle_data(self, value):
        if self.cell is not None: self.cell.append(value)
    def handle_endtag(self, tag):
        if tag == "td" and self.cell is not None:
            self.row.append(" ".join("".join(self.cell).split()))
            self.cell = None
        if tag == "tr" and self.row:
            self.rows.append(self.row)
            self.row = None

def numeric(value):
    found = re.search(r"-?\d+(?:[.,]\d+)?", value)
    number = float(found.group().replace(",", ".")) if found else None
    return number if number is not None and number >= 0 else None

def fetch(page):
    url = SOURCE + (f"?page={page}" if page else "")
    request = urllib.request.Request(url, headers={"User-Agent": "PortalesGym-catalog-research/1.0"})
    with urllib.request.urlopen(request, timeout=45) as response:
        html = response.read().decode("utf-8")
    table = FoodTable()
    table.feed(html)
    rows = []
    for row in table.rows:
        if len(row) < 12 or not re.fullmatch(r"[A-Z]\d+", row[0]): continue
        rows.append(dict(source_code=row[0], name=row[1], food_group=row[2],
            kcal_per_100g=numeric(row[3]), protein_per_100g=numeric(row[6]),
            fat_per_100g=numeric(row[7]), carbs_per_100g=numeric(row[8]),
            available_carbs_per_100g=numeric(row[9]), fiber_per_100g=numeric(row[10]),
            source_url=url, source_name="INS — Tablas Peruanas de Composición de Alimentos",
            basis="100 g de porción comestible; estado según nombre original",
            retrieved_at=time.strftime("%Y-%m-%d", time.gmtime())))
    return rows

def main():
    dest = ROOT / "supabase" / "seed" / "nutrition"
    dest.mkdir(parents=True, exist_ok=True)
    foods = {}
    for page in range(100):
        rows = fetch(page)
        if not rows: break
        for row in rows: foods[row["source_code"]] = row
        print(f"page {page}: {len(rows)} filas", flush=True)
        if len(rows)<100: break
        time.sleep(0.5)
    if len(foods) < 100: raise RuntimeError("Respuesta incompleta: no reemplazar el catálogo")
    payload = list(foods.values())
    (dest / "ins_foods.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    with (dest / "ins_foods.csv").open("w", encoding="utf-8", newline="") as output:
        writer = csv.DictWriter(output, fieldnames=list(payload[0]))
        writer.writeheader(); writer.writerows(payload)
    print(f"{len(payload)} alimentos importados; desconocidos conservados como null")

if __name__ == "__main__": main()
