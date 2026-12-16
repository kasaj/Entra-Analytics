#!/usr/bin/env python3
"""Rebuilds both workbook.json files and all azuredeploy.json files.
Run after any change to queries/, layout.json or a main.bicep file. Requires the Azure CLI with Bicep."""
import json, pathlib, re, shlex, subprocess

root = pathlib.Path(__file__).resolve().parent.parent
template = root / "templates/entra-overview"
bicep = template / "main.bicep"
version = re.search(r"var version = '([^']+)'", bicep.read_text(encoding="utf-8")).group(1)
marker = "let lookback = 7d;"

workbook = json.loads((template / "layout.json").read_text(encoding="utf-8"))
for item in workbook["items"]:
    if item["type"] == 3:
        files = list((root / "queries").glob(item["name"] + "-*.kql"))
        assert len(files) == 1, f"{item['name']}: expected one query file, found {len(files)}"
        query = files[0].read_text(encoding="utf-8")
        assert query.count(marker) == 1, f"{files[0].name}: missing '{marker}'"
        item["content"]["query"] = query.replace(marker, "let lookback = {Lookback};").replace('let user = "";', 'let user = "{User}";')
    elif "json" in item["content"]:
        item["content"]["json"] = item["content"]["json"].replace("__VERSION__", version)
(template / "workbook.json").write_text(
    json.dumps(workbook, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

# Entra Analytics: copy the shared parts to the other INSIGHTS queries, then {{ID name=value}} in layout.json becomes the query.
def query_file(name):
    files = list((root / "queries").glob(name + "-*.kql"))
    assert len(files) == 1, f"{name}: expected one query file, found {len(files)}"
    return files[0]

def copy_part(pattern, source, targets):
    part = re.compile(pattern, re.S)
    text = part.search(query_file(source).read_text(encoding="utf-8")).group(0)
    for name in targets:
        file = query_file(name)
        updated, found = part.subn(lambda _: text, file.read_text(encoding="utf-8"))
        assert found == 1, f"{name}: shared part not found"
        file.write_text(updated, encoding="utf-8")

copy_part(r"// --- Shared part.*?// --- End of the shared part ---", "INSIGHTS-03", ["INSIGHTS-01", "INSIGHTS-02", "INSIGHTS-04", "INSIGHTS-05", "INSIGHTS-07", "INSIGHTS-08"])
copy_part(r"// --- Object part.*?// --- End of the object part ---", "INSIGHTS-11", ["INSIGHTS-06", "INSIGHTS-09", "INSIGHTS-10"])

def fill(text):
    name, *values = shlex.split(text[2:-2])
    query = query_file(name).read_text(encoding="utf-8")
    for pair in ["lookback={Lookback}"] + values:
        key, value = pair.split("=")
        query, found = re.subn(rf'^let {key} = ("[^"]*"|\w+);', lambda m: f'let {key} = "{value}";' if m[1][0] == '"' else f"let {key} = {value};", query, flags=re.M)
        assert found == 1, f"{name}: cannot set {key}"
    return query

def fill_items(items):
    for item in items:
        content = item["content"]
        if item["type"] == 3:
            content["query"] = fill(content["query"])
        elif item["type"] == 12:
            fill_items(content["items"])
        elif "json" in content:
            content["json"] = content["json"].replace("__VERSION__", insights_version)

insights = root / "templates/entra-analytics"
insights_version = re.search(r"var version = '([^']+)'", (insights / "main.bicep").read_text(encoding="utf-8")).group(1)
workbook = json.loads((insights / "layout.json").read_text(encoding="utf-8"))
fill_items(workbook["items"])
(insights / "workbook.json").write_text(json.dumps(workbook, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

for folder in (template, insights, root / "collector"):
    subprocess.run(["az", "bicep", "build", "-f", str(folder / "main.bicep"), "--outfile", str(folder / "azuredeploy.json")], check=True)
print("Built entra-overview", version, "and entra-analytics", insights_version)
