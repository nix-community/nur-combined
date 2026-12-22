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

## What to read in the diff

- No `System.out`, no exception message returned to the client, no wildcard CORS origin with credentials.
- Input is validated, statuses are meaningful, and writes that belong together share one transaction.
- Repository tests run against the real database engine (Testcontainers), not H2.

## Report

```
Build:     PASS | FAIL | NOT RUN (reason)
Static:    PASS | FAIL | NOT RUN (reason)
Tests:     PASS | FAIL | NOT RUN (X/Y passed, Z% coverage; default target 80%)
Security:  PASS | FAIL | NOT RUN (CVE count)
Overall:   READY | NOT READY   (NOT READY while a required gate is NOT RUN)
```

Then list the issues to fix, most severe first.
