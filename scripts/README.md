# Scripts

| File | What it does |
| --- | --- |
| [build.py](build.py) | Builds the workbooks, the deployment template, the lists of queries and rules, and the texts of the manual report |

You need it only when you change a query, a rule or the layout of the workbook. To use the workbook, you do not need it.

```bash
python3 scripts/build.py
```

It needs Python 3 and the Azure CLI with Bicep, changes only files in this folder structure and sends nothing.
