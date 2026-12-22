# Scripts

| File | What it does |
| --- | --- |
| [build.py](build.py) | Builds the deployment templates, the lists of queries, rules and topics, and the texts of the manual report |

You need it only when you change a query or a rule, or take over a new version of a workbook. It does not change the workbooks.

```bash
python3 scripts/build.py
```

It needs Python 3 and the Azure CLI with Bicep, changes only files in this folder structure and sends nothing.
