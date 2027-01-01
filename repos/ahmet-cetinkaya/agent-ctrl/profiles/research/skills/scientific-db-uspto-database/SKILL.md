---
name: scientific-db-uspto-database
description: USPTO patent and trademark data workflow for official record lookup, Open Data Portal queries, TSDR checks, assignment data, and reproducible IP research logs. Use when searching patents or pre-grant publications, checking application status, trademark records, or assignment history, or building a prior-art or portfolio research log. Not for legal advice.
metadata:
  origin: community
---

# USPTO Database

Use this skill when a task needs official United States patent or trademark
records from USPTO systems.

## When to Use

- Searching granted patents or pre-grant publications.
- Checking patent application status, file-wrapper data, assignments, or
  public prosecution history.
- Looking up trademark status, documents, or assignment history.
- Building reproducible prior-art, portfolio, or IP landscape research logs.
- Comparing USPTO records with secondary tools such as Google Patents,
  Lens.org, Semantic Scholar, or company patent pages.

Do not use this skill to give legal advice. Treat it as a data-gathering and
record-verification workflow.

## Source Selection

Prefer official USPTO or USPTO-supported surfaces first:

- Open Data Portal (ODP): current home for migrated USPTO datasets and APIs.
- Patent File Wrapper: public patent application bibliographic data and file
  wrapper records.
- PatentsView bulk tables: disambiguated inventors, assignees, and
  classifications. Its PatentSearch API was discontinued in March 2026; the
  tables are on ODP.
- TSDR Data API: trademark status and document retrieval.
- Patent and Trademark Assignment Search: ownership transfer records.
- PTAB data in ODP: Patent Trial and Appeal Board proceedings.

Use secondary sources only as convenience indexes. When the answer matters,
cross-check the official record.

## Authentication and Secrets

Many USPTO API flows require an API key. Store keys in environment variables or
a secret manager, never in committed files or pasted transcripts.

Common environment names:

```bash
export USPTO_API_KEY="..."
```

ODP needs its own key from data.uspto.gov; keys from the retired developer hub
and PatentsView do not work. Send it with the `X-API-KEY` header. For TSDR, follow
the current USPTO API Manager instructions and rate-limit guidance.

## ODP Search Workflow

Use the ODP search API for patent and pre-grant publication search by
applicant, dates, status, or application type. For trends across disambiguated
inventors or assignees, use the PatentsView bulk tables.

Workflow:

1. Identify the endpoint from the current ODP API documentation.
2. Build a JSON query with explicit filters.
3. Request only the fields needed for the analysis.
4. Sort and paginate deterministically.
5. Record the endpoint, query body, date, data currency note, and result count.

Python request skeleton:

```python
import os
import requests

API_KEY = os.environ["USPTO_API_KEY"]
BASE = "https://api.uspto.gov/api/v1"

payload = {
    "q": "applicationMetaData.applicationTypeLabelName:Utility",
    "rangeFilters": [
        {
            "field": "applicationMetaData.grantDate",
            "valueFrom": "2024-01-01",
            "valueTo": "2024-12-31",
        }
    ],
    "fields": ["applicationNumberText", "applicationMetaData"],
    "sort": [{"field": "applicationMetaData.grantDate", "order": "desc"}],
    "pagination": {"offset": 0, "limit": 25},
}

response = requests.post(
    f"{BASE}/patent/applications/search",
    headers={"X-API-KEY": API_KEY, "Content-Type": "application/json"},
    json=payload,
    timeout=30,
)
response.raise_for_status()
print(response.json())
```

Before reusing a query, verify current endpoint names, field paths, request
parameters, and API-key availability in the live ODP docs.

## Trademark/TSDR Workflow

Use TSDR when the task needs trademark case status, documents, images, owner
history, or prosecution events.

Workflow:

1. Normalize the serial number or registration number.
2. Check the current TSDR API instructions and required API-key header.
3. Fetch status first, then documents only if needed.
4. Respect the lower rate limit for PDF, ZIP, and multi-case downloads.
5. Capture retrieval date and serial/registration identifier in the output.

For large trademark pulls, prefer documented bulk-data flows rather than
screen-scraping public pages.

## File Wrapper and Prosecution History

For application status, transaction history, and prosecution documents:

- Start with ODP Patent File Wrapper search.
- Use exact identifiers when available: application number, publication number,
  patent number, or party name.
- Record whether the record is a granted patent, pre-grant publication, or
  pending application.
- Cross-check document dates and status against the record detail page before
  citing them.

## Assignment Workflow

For patent or trademark ownership:

1. Search official assignment data by patent/application/registration number,
   assignor, assignee, or reel/frame when available.
2. Record conveyance text, execution date, recordation date, and parties.
3. Distinguish assignment records from current legal ownership conclusions.
4. If ownership is material, flag the result for attorney or subject-matter
   review.

## Reproducible Output

Every USPTO research pass should include a log table:

```markdown
| Source | Date searched | Identifier/query | Filters | Results | Notes |
| --- | --- | --- | --- | ---: | --- |
| ODP Patent File Wrapper | 2026-05-11 | `applicationTypeLabelName:Utility` | grantDate 2024 | 118 | API docs checked before run |
| TSDR | 2026-05-11 | `serial=90000000` | status only | 1 | API-key flow, no document bulk pull |
```

For final writeups, separate:

- official record facts
- inferred analysis
- secondary-source convenience matches
- unresolved gaps or records that require legal review

## Review Checklist

- Did you use an official USPTO or USPTO-supported source first?
- Did you verify current endpoint and field names before running code?
- Are API keys kept out of files, shell history, and output logs?
- Does the query log include the date searched and exact request shape?
- Are rate limits respected?
- Are legal conclusions avoided or explicitly escalated?
- Are secondary sources labeled as secondary?

## References

- [USPTO Open Data Portal](https://data.uspto.gov/)
- [ODP API getting started](https://data.uspto.gov/apis/getting-started)
- [ODP query syntax (PDF)](https://data.uspto.gov/documents/documents/ODP-API-Query-Spec.pdf)
