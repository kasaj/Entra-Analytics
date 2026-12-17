#!/usr/bin/env python3
"""Builds everything that repeats: the shared parts of the queries, the list of rules, the two workbooks,
one workbook for every tab, and azuredeploy.json.
Run after any change to queries/, layout.json or a main.bicep file. Requires the Azure CLI with Bicep."""
import json, pathlib, re, shlex, subprocess, uuid

root = pathlib.Path(__file__).resolve().parent.parent
read = lambda file: file.read_text(encoding="utf-8")
write = lambda file, text: file.write_text(text, encoding="utf-8")

def query_file(name):
    files = list((root / "queries").glob(f"*/{name}-*.kql"))
    assert len(files) == 1, f"{name}: expected one query file, found {len(files)}"
    return files[0]

def replace_part(name, pattern, text):
    file = query_file(name)
    updated, found = re.subn(pattern, lambda _: text, read(file), flags=re.S)
    assert found == 1, f"{name}: part not found"
    write(file, updated)

# 1. Shared parts: edit them in WB-04, WB-12 and WB-13 only.
for pattern, source, targets in (
        (r"// --- Shared part.*?// --- End of the shared part ---", "WB-04", ["WB-01", "WB-02", "WB-03", "WB-05", "WB-06", "WB-07", "OVR-12", "THR-03"]),
        (r"// --- Object part.*?// --- End of the object part ---", "WB-12", ["WB-09", "WB-10", "WB-11"]),
        (r"// --- User part.*?// --- End of the user part ---", "WB-13", ["WB-14", "WB-15", "WB-16", "WB-17"])):
    text = re.search(pattern, read(query_file(source)), re.S).group(0)
    for name in targets:
        replace_part(name, pattern, text)

# 2. Rules: every file THR-11 to 99 is one rule. Its header is the description, the rest is the query.
COLUMNS = "LastSeen, Account=tostring(Account), Finding=tostring(Finding), Detail=tostring(Detail), IPAddress=tostring(IPAddress), CountryCode=tostring(CountryCode), Count=tolong(Count), FirstSeen, Evidence=todynamic(Evidence)"
SETTINGS = ("lookback", "emergencyAccounts", "expectedCountries")   # set once, at the top of THR-01 to 04
rules = []
for file in sorted((root / "queries/threats").glob("THR-[1-9][0-9]-*.kql")):
    text = read(file)
    rule = {"RuleId": file.name[:6], "file": file}
    rule["Rule"] = re.match(r"// THR-\d\d: (.+)", text).group(1)
    for key in ("Severity", "Section", "Tables", "Meaning", "What to do", "Needs"):
        found = re.search(rf"^// {key}: (.+)$", text, re.M)
        assert found or key == "Needs", f"{file.name}: missing '// {key}:'"
        rule[key] = found.group(1) if found else ""
    assert rule["Severity"] in ("Critical", "High", "Medium", "Low"), f"{file.name}: unknown severity"
    body = "\n".join(line for line in text.split("\n") if not line.startswith("//") and not re.match(rf"let ({'|'.join(SETTINGS)}) = ", line)).strip()
    body, found = re.subn(r"\n\| order by LastSeen desc$", "", body)
    assert found == 1, f"{file.name}: must end with '| order by LastSeen desc'"
    rule["function"] = f"let {rule['RuleId'].replace('-', '')} = () {{\n{body}\n}};"
    rules.append(rule)
quote = lambda text: json.dumps(text, ensure_ascii=False)
part = ("// --- Rules part: built from the files THR-11 to 63 by scripts/build.py. Edit those files, not this part. ---\n"
    + "let rules = datatable(RuleId:string, Severity:string, Section:string, Rule:string, Tables:string, Needs:string, Meaning:string, WhatToDo:string)[\n"
    + ",\n".join("    " + ", ".join(quote(rule[key]) for key in ("RuleId", "Severity", "Section", "Rule", "Tables", "Needs", "Meaning", "What to do")) for rule in rules) + "];\n"
    + "\n".join(rule["function"] for rule in rules)
    + "\nlet findings = materialize(union isfuzzy=true\n"
    + ",\n".join(f'    ({rule["RuleId"].replace("-", "")}() | project {COLUMNS}, RuleId="{rule["RuleId"]}")' for rule in rules)
    + ");\n// --- End of the rules part ---")
for name in ("THR-01", "THR-02", "THR-03", "THR-04"):
    replace_part(name, r"// --- Rules part.*?// --- End of the rules part ---", part)
tables = sorted({table for rule in rules for table in rule["Tables"].split(", ")})
for name in ("THR-01", "THR-04"):
    replace_part(name, r"(?<=Records:long, First:datetime\)\[\]\),\n).*?(?=\n    ;)",
    ",\n".join(f'    ({table} | where TimeGenerated > ago(30d) | summarize Records=countif(TimeGenerated > ago(lookback)), First=min(TimeGenerated) | extend LogTable="{table}")' for table in tables))

def statements(query):
    """Splits a query into its top-level statements. Ignores semicolons in strings, brackets and functions."""
    result, start, depth, i = [], 0, 0, 0
    while i < len(query):
        char = query[i]
        if char in "\"'":
            verbatim = query[i - 1] == "@"
            i += 1
            while query[i] != char:
                i += 1 if verbatim or query[i] != "\\" else 2
        elif char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
        elif char == ";" and depth == 0:
            result.append(query[start:i + 1].strip())
            start = i + 1
        i += 1
    return result + [query[start:].strip()]

def shrink(query):
    """Keeps the workbook small: removes comments, indentation and every 'let' that nothing uses."""
    title, *lines = query.split("\n")
    parts = statements("\n".join(line.strip() for line in lines if line.strip() and not line.lstrip().startswith("//")))
    while True:
        names = [re.match(r"let (\w+)", part) for part in parts]
        used = [not name or any(re.search(rf"\b{name[1]}\b", other) for other in parts[n + 1:]) for n, name in enumerate(names)]
        if all(used):
            break
        parts = [part for part, keep in zip(parts, used) if keep]
    text = "\n".join(parts)
    if "Evidence" not in parts[-1]:
        text = re.sub(r"\n\| extend Evidence = [^\n]*", "", text).replace(", Evidence\n}", "\n}").replace("Evidence=todynamic(Evidence), ", "")
    # Texts of rules and topics that the query does not show
    if parts and "Meaning" not in parts[-1]:
        text = re.sub(r'^(\d+, "\w+", "[^"]*", "[\w-]+", )"(?:[^"\\]|\\.)*", ("\w+"), "(?:[^"\\]|\\.)*"', r'\1"", \2, ""', text, flags=re.M)
        keep = any("Tables" in part or "Needs" in part for part in parts if not part.startswith("let rules = "))   # the status of a rule needs both
        text = re.sub(r'^("THR-\d\d", "[^"]*", "[^"]*", "(?:[^"\\]|\\.)*"), ("[^"]*", "[^"]*"), "(?:[^"\\]|\\.)*", ("(?:[^"\\]|\\.)*")',
            lambda m: m[1] + ", " + (m[2] if keep else '"", ""') + ', "", ' + (m[3] if "WhatToDo" in parts[-1] else '""'), text, flags=re.M)
    return title + "\n" + text

# 3. Workbook: {{ID name=value}} in layout.json becomes the query with these values.
def fill(text):
    name, *values = shlex.split(text[2:-2])
    query = read(query_file(name))
    pairs = [pair.split("=", 1) for pair in values]
    if re.search(r"^let lookback = ", query, re.M):
        pairs.insert(0, ["lookback", "{Lookback}"])
    for key, value in pairs:
        query, found = re.subn(rf'^let {key} = ("[^"]*"|\w+);', lambda m: f'let {key} = "{value}";' if m[1][0] == '"' else f"let {key} = {value};", query, flags=re.M)
        assert found == 1, f"{name}: cannot set {key}"
    return shrink(query)   # the query files keep everything

def fill_items(items):
    for item in items:
        content = item["content"]
        if item["type"] == 3:
            content["query"] = fill(content["query"])
        elif item["type"] == 12:
            fill_items(content["items"])
        elif "json" in content:
            content["json"] = content["json"].replace("__VERSION__", version)

template = root / "templates/entra-analytics"
version = re.search(r"var version = '([^']+)'", read(template / "main.bicep")).group(1)
workbook = json.loads(read(template / "layout.json"))
fill_items(workbook["items"])

def keep_used(parameters, items):
    """Keeps only the parameters and selections that these items use or that a button takes along."""
    used = set(re.findall(r"\{(\w+)(?::\w+)?\}", json.dumps(items))) | {"selectedTab"}
    used |= {p["value"] for item in items for link in item["content"].get("links", []) for p in link.get("workbookContext", {}).get("templateParameters", []) if p["source"] == "parameter"}
    parameters["content"]["parameters"] = [p for p in parameters["content"]["parameters"] if p["name"] in used]
    def drop_unused(items):   # a selection that nothing uses
        for item in items:
            if "exportedParameters" in item["content"]:
                item["content"]["exportedParameters"] = [e for e in item["content"]["exportedParameters"] if e["parameterName"] in used]
                if not item["content"]["exportedParameters"]:
                    del item["content"]["exportedParameters"]
            drop_unused(item["content"].get("items", []))
    drop_unused(items)

# Azure limits the size of one workbook, so the tabs are in two workbooks. Buttons in one open the other.
# main.bicep fills in the ID of the other workbook and turns the buttons on. After a manual import they are off and a text says what to do.
PARTS = {"workbook.json": ("Entra Analytics", ["overview", "users", "locations", "apps", "changes"]),
         "workbook-investigate.json": ("Entra Analytics: Investigate", ["threats", "insights"])}
MAX_BYTES = 800_000   # Azure saves about 2 MB including metadata. Text can take two bytes per character there.
hidden = lambda name, value: {"version": "KqlParameterItem/1.0", "id": str(uuid.uuid5(uuid.NAMESPACE_URL, name)), "name": name, "type": 1, "isGlobal": True, "isHiddenWhenLocked": True, "value": value, "typeSettings": {}}

PASSED = ("Object", "Lookback", "ShowAll", "EmergencyAccounts", "ExpectedCountries", "PlaceKey")   # parameters that a button takes along

def part_workbook(title, tabs):
    copy = json.loads(json.dumps(workbook["items"]))
    heading, parameters = copy[:2]
    heading["content"]["json"] = heading["content"]["json"].replace("**Entra Analytics**", f"**{title}**")
    next(p for p in parameters["content"]["parameters"] if p["name"] == "selectedTab")["value"] = tabs[0]
    items, linked = [], False
    own = [item for item in copy[2:] if item.get("conditionalVisibility", {}).get("value") in tabs]
    names = set(re.findall(r"\{(\w+)(?::\w+)?\}", json.dumps(own)))
    names |= {e["parameterName"] for item in own for e in item["content"].get("exportedParameters", [])}
    for item in copy[2:]:
        if item.get("conditionalVisibility", {}).get("value", tabs[0]) not in tabs:
            continue
        links = item["content"].get("links", [])
        if item["name"] == "tabs":
            item["content"]["links"] = [link for link in links if link["subTarget"] in tabs]
        outside = [link for link in links if link["cellValue"] == "selectedTab" and link["subTarget"] not in tabs]
        if item["name"] == "tabs" or not outside:
            items.append(item)
            continue
        assert len(links) == 1, f"{item['name']}: one button in an item, please"
        linked, link = True, links[0]
        here = item.pop("conditionalVisibility")
        button = json.loads(json.dumps(item))
        button["content"]["links"] = [{"id": link["id"], "linkTarget": "WorkbookTemplate", "linkLabel": link["linkLabel"], "preText": "", "style": "primary", "workbookContext": {
            "componentIdSource": "workbook", "resourceIdsSource": "workbook", "templateIdSource": "parameter", "templateId": "OtherWorkbook", "typeSource": "workbook", "gallerySource": "workbook", "locationSource": "default", "passSpecificParams": True,
            "templateParameters": [{"name": "selectedTab", "source": "static", "value": link["subTarget"]}]
                + [{"name": name, "source": "parameter", "value": name} for name in PASSED if name in names]}}]
        button["conditionalVisibilities"] = [here, {"parameterName": "OtherWorkbookLink", "comparison": "isEqualTo", "value": "link-is-on"}]
        other = next(name for name, others in PARTS.values() if link["subTarget"] in others)
        goal = "the tab **Insights** and paste this into the field **Investigate**: `{Object}`" if link["subTarget"] == "insights" else f"the tab **{link['subTarget'].title()}**"
        items += [button, {"type": 1, "content": {"json": f"🔎 For details, open the workbook **{other}**, {goal}"}, "name": item["name"] + "-text", "styleSettings": {"margin": "0", "padding": "0"},
            "conditionalVisibilities": [here, {"parameterName": "OtherWorkbookLink", "comparison": "isNotEqualTo", "value": "link-is-on"}]}]
    keep_used(parameters, items)
    if linked:
        parameters["content"]["parameters"] += [hidden("OtherWorkbook", "id-of-the-other-workbook"), hidden("OtherWorkbookLink", "link-is-off")]
    return {**workbook, "items": [heading, parameters, *items]}

for file, (title, tabs) in PARTS.items():
    text = json.dumps(part_workbook(title, tabs), ensure_ascii=False, indent=0)
    size = len(json.dumps(json.dumps(json.loads(text), ensure_ascii=False, separators=(",", ":")), ensure_ascii=False).encode())
    assert size < MAX_BYTES, f"{file}: {size} bytes is too large for Azure. Move a tab to another workbook."
    write(template / file, text + "\n")
    print(f"{file}: {size // 1000} KB of {MAX_BYTES // 1000}")

def tab_workbook(tab, label):
    """One tab as a workbook of its own: only its lists and the parameters they use, without buttons to other tabs."""
    items = []
    for item in json.loads(json.dumps(workbook["items"])):
        if item.get("conditionalVisibility", {}).get("value") != tab:
            continue
        if item["type"] == 11:   # buttons
            links = [link for link in item["content"]["links"] if link["cellValue"] != "selectedTab"]
            if not links:
                continue
            item["content"]["links"] = links
        items.append(item)
    heading, parameters = json.loads(json.dumps(workbook["items"][:2]))
    heading["content"]["json"] = f"**Entra Analytics: {label}** {version}. A list can filter the list below it. A gray mark means that the data is missing. It does not mean that everything is fine."
    next(p for p in parameters["content"]["parameters"] if p["name"] == "selectedTab")["value"] = tab
    keep_used(parameters, items)
    return {**workbook, "items": [heading, parameters, *items]}

(template / "tabs").mkdir(exist_ok=True)
navigation = next(item for item in workbook["items"] if item["name"] == "tabs")
for link in navigation["content"]["links"]:
    write(template / "tabs" / f"{link['subTarget']}.json", json.dumps(tab_workbook(link["subTarget"], link["linkLabel"]), ensure_ascii=False, indent=0) + "\n")

# 4. Documentation: the list of rules.
lines = ["# Rules", "", "<!-- Built by scripts/build.py from queries/threats. Do not edit. -->", "",
    f"The workbook has {len(rules)} rules. Each one is a [query](../queries/threats) that you can also run on its own. Thresholds are starting values: change them at the top of the query.", "",
    "A rule can end in five ways:", "", "| Status | Meaning |", "| --- | --- |",
    "| Found | Something matched. It is a reason to look, not a proof of an attack. |",
    "| Nothing found | The rule ran on real data and nothing matched |",
    "| Log is empty | A table it needs has no records in the time range. Either nothing happened, or the log is not collected. |",
    "| Needs history | The rule compares with the past and needs 7 days of logs before the time range |",
    "| Not set up | Fill in **Emergency accounts** or **Expected countries** at the top of the workbook |"]
for section in dict.fromkeys(rule["Section"] for rule in rules):
    lines += ["", f"## {section}", "", "| Rule | Severity | When it reports | What to do |", "| --- | --- | --- | --- |"]
    lines += [f"| [{rule['RuleId']}](../queries/threats/{rule['file'].name}) {rule['Rule']} | {rule['Severity']} | {rule['Meaning']}{' Needs ' + rule['Needs'] + '.' if rule['Needs'] else ''} | {rule['What to do']} |" for rule in rules if rule["Section"] == section]
write(root / "docs/rules.md", "\n".join(lines) + "\n")

def fill_block(file, name, lines):
    """Replaces the text between <!-- name --> and <!-- /name -->."""
    updated, found = re.subn(rf"(<!-- {name}[^>]*-->\n).*?(<!-- /{name} -->)", lambda m: m[1] + "\n".join(lines) + "\n" + m[2], read(file), flags=re.S)
    assert found == 1, f"{file.name}: block {name} not found"
    write(file, updated)

# The topics of the tabs Users, Apps and Changes come from the query behind them
topics = re.findall(r'^    \d+, "(\w+)", "([^"]+)", "([\w-]+)", "([^"]+)", "\w+", "([^"]+)"', read(query_file("WB-04")), re.M)
needs_collector = ("notsignedin", "files", "mail", "teams")
for area in ("users", "apps", "changes"):
    lines = ["| Section | What | What the number means |", "| --- | --- | --- |"]
    lines += [f"| {section} | {topic}{' **[C]**' if view in needs_collector else ''} | {meaning} |" for a, section, view, topic, meaning in topics if a == area]
    fill_block(root / "README.md", area, lines)
lines = ["| Section | Rules | Examples |", "| --- | --- | --- |"]
for section in dict.fromkeys(rule["Section"] for rule in rules):
    names = [rule["Rule"] for rule in rules if rule["Section"] == section]
    lines.append(f"| {section} | {len(names)} | {', '.join(names[:4])} |")
fill_block(root / "README.md", "threats", lines)

# The list of queries comes from the first lines of every file
folders = [("overview", "Overview"), ("users", "Users"), ("locations", "Locations"), ("apps", "Apps"), ("changes", "Changes"), ("threats", "Threats"), ("microsoft-365", "Microsoft 365"), ("inventory", "Inventory"), ("workbook", "Queries of the workbook")]
assert {folder.name for folder in (root / "queries").iterdir() if folder.is_dir()} == {folder for folder, _ in folders}
lines = []
for folder, title in folders:
    lines += ["", f"### {title}", "", "| Query | What it shows | Tables |", "| --- | --- | --- |"]
    for file in sorted((root / "queries" / folder).glob("*.kql")):
        first = read(file).split("\n")[0]
        ident, text = re.match(r"// ([A-Z0-9]+-\d\d): (.+)", first).groups()
        assert file.name.startswith(ident + "-"), f"{file.name}: the ID in the first line is different"
        if folder == "threats" and ident[4] != "0":
            continue
        used = re.search(r"^// Tables: (.+)$", read(file), re.M).group(1)
        used = "Several, see the file" if len(used) > 110 else used
        collector = any(table.strip().endswith("_CL") for table in used.split(","))
        lines.append(f"| [{ident}]({folder}/{file.name}) | {text} | {used}{' **[C]**' if collector else ''} |")
    if folder == "threats":
        lines.append(f"| THR-11 to 63 | {len(rules)} rules, one file each | See [Rules](../docs/rules.md) |")
fill_block(root / "queries/README.md", "queries", lines + [""])

# 5. Manual report: the same texts of the rules
write(root / "manual-report/src/texts.json", json.dumps({
    "rules": [{"id": rule["RuleId"], "severity": rule["Severity"], "section": rule["Section"], "title": rule["Rule"], "meaning": rule["Meaning"], "action": rule["What to do"], "needs": rule["Needs"]} for rule in rules]},
    ensure_ascii=False, indent=1) + "\n")

for folder in (template, root / "collector"):
    subprocess.run(["az", "bicep", "build", "-f", str(folder / "main.bicep"), "--outfile", str(folder / "azuredeploy.json")], check=True)
print(f"Built entra-analytics {version} with {len(rules)} rules")
