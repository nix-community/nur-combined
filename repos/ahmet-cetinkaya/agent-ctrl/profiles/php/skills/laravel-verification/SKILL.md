---
name: laravel-verification
description: "Verification loop for Laravel projects: env checks, linting, static analysis, tests with coverage, security scans, and deployment readiness. Use before a Laravel pull request or deployment, and after refactors or dependency upgrades."
---

# Laravel Verification

Report what each command printed. Prefix the commands with `./vendor/bin/sail` when the project runs in Sail. Stop if the environment or Composer gate fails.

## Gates

```bash
# Environment and Composer
php artisan about
composer validate

# Quality
vendor/bin/pint --test
vendor/bin/phpstan analyse          # or vendor/bin/psalm

# Tests
XDEBUG_MODE=coverage php artisan test --coverage

# Dependencies
composer audit

# Migrations
php artisan migrate:status
php artisan migrate --pretend

# Production caches build
php artisan config:cache && php artisan route:cache && php artisan view:cache
php artisan optimize:clear

# Queue and scheduler
php artisan schedule:list
php artisan queue:failed
php artisan queue:monitor default --max=100
php artisan horizon:status          # if Horizon is installed
```

**Clear the caches before you run tests.** With a cached configuration PHPUnit ignores the environment in `phpunit.xml`, so `RefreshDatabase` can wipe the development database.

## Checks that need reading

- Production has `APP_DEBUG=false` and the right `APP_ENV`.
- Each destructive migration has a working `down()` or a backup.
- `storage/` and `bootstrap/cache/` are writable on the target.

To prove that a queue worker processes jobs, dispatch a no-op job to a separate queue and run `php artisan queue:work --once --queue=<name>`. Do this on staging only, with a queue connection other than `sync`.

## Report

One line per gate: `PASS`, `FAIL`, or `NOT RUN` with the reason. Then coverage, the findings that block, and `READY` or `NOT READY`. A required gate that is `NOT RUN` means `NOT READY`.
