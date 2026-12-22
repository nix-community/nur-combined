---
name: django-verification
description: "Verification loop for Django projects: migrations, linting, tests with coverage, security scans, and deployment readiness checks before release or PR. Use before a Django pull request or deployment, and after model, migration, or dependency changes."
---

# Django Verification

Report what each command printed; do not change the project. Run a command marked `WRITES` only when the user asked for the fix, or against a disposable test database. Use the project's own tools and thresholds where they differ from the ones below.

## Gates

Stop at the first failure in environment or migrations; later results mean nothing without them.

```bash
# Environment
python --version && pip check

# Quality
ruff check .                                   # --fix WRITES
black . --check && isort . --check-only        # without the flag: WRITES
mypy .

# Migrations
python manage.py makemigrations --check --dry-run   # models without a migration
python manage.py migrate --plan                     # pending migrations; `migrate` WRITES

# Tests
pytest --cov --cov-report=term-missing

# Security and deployment settings
python manage.py check --deploy                # run with the production settings module
pip-audit
bandit -r . -x ./tests
gitleaks detect --source .                     # if installed

# Static files
python manage.py collectstatic --noinput --dry-run
```

`python -c "from django.conf import settings; ..."` fails without configured settings; use `python manage.py shell -c "..."`.

## What to read in the diff

- A model change has its migration, and a destructive migration has a rollback or a backup.
- A new query in a loop has `select_related` or `prefetch_related`.
- Several writes that belong together are inside `transaction.atomic()`.
- No `print`, `breakpoint()`, `DEBUG = True`, or secret is left.

## Report

One line per gate: `PASS`, `FAIL`, or `NOT RUN` with the reason. Then coverage (default target 80%), the findings that block, and `READY` or `NOT READY`. A required gate that is `NOT RUN` means `NOT READY`.
