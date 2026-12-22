---
name: quarkus-verification
description: "Verification gates for Quarkus projects: build, static analysis, tests with coverage, dependency scans, native image, and running container. Use before a Quarkus pull request or deployment, and after refactors or dependency upgrades."
---

# Quarkus Verification

Report what each command printed. Use the wrapper (`./mvnw`, `./gradlew`) and the plugins the project configures; mark a gate whose plugin is missing as `NOT RUN`. Stop if the build fails.

## Gates

```bash
# Build
./mvnw clean verify -DskipTests                          # ./gradlew clean assemble
# Static analysis
./mvnw checkstyle:check pmd:check spotbugs:check
# Tests and coverage
./mvnw test jacoco:report jacoco:check                   # ./gradlew test jacocoTestReport jacocoTestCoverageVerification
# Dependency CVEs
./mvnw org.owasp:dependency-check-maven:check            # report: target/dependency-check-report.html
```

SonarQube reads the token from the `SONAR_TOKEN` environment variable; do not put it on the command line.

## Native image

Slow. Run it before a release, or when dependencies, reflection, resources, or native configuration changed. Otherwise report it as `NOT RUN`.

```bash
./mvnw package -Dnative -Dquarkus.native.container-build=true
./target/*-runner & RUNNER_PID=$!                        # the server does not exit by itself
curl --retry 10 --retry-connrefused http://localhost:8080/q/health/ready
kill "$RUNNER_PID"
```

A class that works on the JVM and fails natively usually needs `@RegisterForReflection`, `quarkus.native.resources.includes`, or JNI registration.

## Container and running service

```bash
./mvnw package -Dquarkus.container-image.build=true
docker run -d --rm --name quarkus-smoke -p 8080:8080 <image>
curl --retry 10 --retry-connrefused http://localhost:8080/q/health/ready
docker run --rm --network host -t ghcr.io/zaproxy/zaproxy:stable zap-api-scan.py -t http://localhost:8080/q/openapi -f openapi
docker stop quarkus-smoke
trivy image <image>
```

## Report

One line per gate: `PASS`, `FAIL`, or `NOT RUN` with the reason. Then coverage (default target 80% lines), CVE count, the findings that block, and `READY` or `NOT READY`. A required gate that is `NOT RUN` means `NOT READY`.
