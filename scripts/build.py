#!/usr/bin/env python3
"""Builds everything that repeats: the shared parts of the queries, the lists of rules, topics and queries,
the texts of the manual report, and azuredeploy.json. It does not change the workbooks in templates/jz-*, they are copies.
Run after any change to queries/, templates/ or a main.bicep file. Requires the Azure CLI with Bicep."""
import json, pathlib, re, subprocess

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

# 3. Documentation: the list of rules.
lines = ["# Rules", "", "<!-- Built by scripts/build.py from queries/threats. Do not edit. -->", "",
    f"There are {len(rules)} rules. Each one is a [query](../queries/threats) that you can run on its own. Thresholds are starting values: change them at the top of the query. The workbook [jz-EntraOverview](../templates/jz-EntraOverview) and the [manual report](../manual-report) use rules with the same IDs, see [differences](#differences).", "",
    "A rule can end in these ways:", "", "| Status | Meaning |", "| --- | --- |",
    "| Found | Something matched. It is a reason to look, not a proof of an attack. |",
    "| Nothing found | The rule ran on real data and nothing matched |",
    "| Log is empty | A table it needs has no records in the time range. Either nothing happened, or the log is not collected. |",
    "| Needs history | The rule compares with the past and needs 7 days of logs before the time range |",
    "| Not set up | Fill in **Emergency accounts** or **Expected countries** at the top of the workbook |",
    "| No events | Only in the workbook: the log has older records, but none in the time range |",
    "", "## Differences", "",
    "- **The workbook has newer versions of some rules.** Its THR-43 also reports a new exclusion or a weaker grant control in a policy that is on. Rules that compare with the past always read the 30 days before the time range.",
    "- **The manual report** does not have THR-62 and THR-63."]
for section in dict.fromkeys(rule["Section"] for rule in rules):
    lines += ["", f"## {section}", "", "| Rule | Severity | When it reports | What to do |", "| --- | --- | --- | --- |"]
    lines += [f"| [{rule['RuleId']}](../queries/threats/{rule['file'].name}) {rule['Rule']} | {rule['Severity']} | {rule['Meaning']}{' Needs ' + rule['Needs'] + '.' if rule['Needs'] else ''} | {rule['What to do']} |" for rule in rules if rule["Section"] == section]
write(root / "docs/rules.md", "\n".join(lines) + "\n")

def fill_block(file, name, lines):
    """Replaces the text between <!-- name --> and <!-- /name -->."""
    updated, found = re.subn(rf"(<!-- {name}[^>]*-->\n).*?(<!-- /{name} -->)", lambda m: m[1] + "\n".join(lines) + "\n" + m[2], read(file), flags=re.S)
    assert found == 1, f"{file.name}: block {name} not found"
    write(file, updated)

# The topics of the tabs Users, Apps and Changes come from the workbook jz-EntraOverview
overview = json.loads((root / "templates/jz-EntraOverview/jz-EntraOverview.workbook").read_text(encoding="utf-8-sig"))
topic_query = next(item["content"]["query"] for item in overview["items"] if item.get("name") == "users-topics")
topics = re.findall(r'^\s*\d+, "(\w+)", "([^"]+)", "([\w-]+)", "([^"]+)", "\w+", "([^"]+)"', topic_query, re.M)
assert len(topics) > 40, "jz-EntraOverview: topics not found"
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
folders = [("overview", "Overview"), ("users", "Users"), ("locations", "Locations"), ("apps", "Apps"), ("changes", "Changes"), ("threats", "Threats"), ("microsoft-365", "Microsoft 365"), ("inventory", "Inventory"), ("workbook", "Longer queries")]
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

# 4. Manual report: the same texts of the rules
write(root / "manual-report/src/texts.json", json.dumps({
    "rules": [{"id": rule["RuleId"], "severity": rule["Severity"], "section": rule["Section"], "title": rule["Rule"], "meaning": rule["Meaning"], "action": rule["What to do"], "needs": rule["Needs"]} for rule in rules]},
    ensure_ascii=False, indent=1) + "\n")

for folder in (root / "templates", root / "collector"):
    subprocess.run(["az", "bicep", "build", "-f", str(folder / "main.bicep"), "--outfile", str(folder / "azuredeploy.json")], check=True)
print(f"Built {len(rules)} rules and {len(topics)} topics")
