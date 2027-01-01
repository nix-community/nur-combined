---
name: springboot-verification
description: "Verification loop for Spring Boot projects: build, static analysis, tests with coverage, security scans, and diff review before release or PR. Use before a Spring Boot pull request or deployment, and after refactors or dependency upgrades."
---

# Spring Boot Verification

Report what each command printed. Use the wrapper (`./mvnw`, `./gradlew`) and the plugins the project configures; mark a gate whose plugin is missing as `NOT RUN`. Stop if the build fails.

## Gates

```bash
# Build
./mvnw clean verify -DskipTests                          # ./gradlew clean assemble
# Static analysis
./mvnw spotbugs:check pmd:check checkstyle:check         # ./gradlew checkstyleMain pmdMain spotbugsMain
./mvnw spotless:check                                    # spotless:apply changes files
# Tests and coverage
./mvnw test jacoco:report                                # ./gradlew test jacocoTestReport
# Dependency CVEs
./mvnw org.owasp:dependency-check-maven:check            # ./gradlew dependencyCheckAnalyze
# Secrets
gitleaks detect --source .                               # if installed
```

## Did the integration tests run?

A green build does not prove it. `@Testcontainers(disabledWithoutDocker = true)` skips them when Docker is missing, and Gradle can restore that skipped result from its cache.

- Run every test task that the project requires, also a separate one such as `integrationTest`. With Maven, tests of the Failsafe plugin run in `./mvnw verify`, not in `./mvnw test`.
- When Gradle prints `FROM-CACHE` or `UP-TO-DATE` for a test task, run it again without the cache: `./gradlew cleanTest test jacocoTestReport --no-build-cache`, or `cleanIntegrationTest integrationTest` for a separate task.
- Read passed, failed, and skipped from the XML reports of this run (`build/test-results/<task>/`, `target/surefire-reports/`, `target/failsafe-reports/`). A required test that is missing or skipped makes the gate `FAIL`.

## What to read in the diff

- No `System.out`, no exception message returned to the client, no wildcard CORS origin with credentials.
- Input is validated, statuses are meaningful, and writes that belong together share one transaction.
- Repository tests run against the real database engine (Testcontainers), not H2.

## Report

```
Build:     PASS | FAIL | NOT RUN (reason)
Static:    PASS | FAIL | NOT RUN (reason)
Tests:     PASS | FAIL | NOT RUN (X passed, Y failed, S skipped, Z% coverage; default target 80%)
Security:  PASS | FAIL | NOT RUN (CVE count)
Overall:   READY | NOT READY   (NOT READY while a required gate is NOT RUN)
```

Then list the issues to fix, most severe first.
