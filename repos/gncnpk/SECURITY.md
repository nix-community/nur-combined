# Security Policy

## Reporting a vulnerability

Please report security vulnerabilities privately, not in a public issue.

Use GitHub private vulnerability reporting for this repository:
Security tab, then "Report a vulnerability".

If you cannot use GitHub, email me@gnpk.zip with:
- a description of the issue
- steps to reproduce it
- the version or commit you tested
- any logs or screenshots that help, with secrets removed

Please do not include API keys, passwords, or other secrets in your report.

## Supported versions

Only the latest version on the `main` branch is supported.
Please test against `main` before reporting.

## What to expect

I am an independent researcher and the sole maintainer of this project.
I will acknowledge reports as soon as I can, usually within 7 days,
and I will work with you on a fix and a disclosure timeline.

Please give me a reasonable chance to fix an issue before disclosing it publicly.

## Scope

This is a low-interaction defensive honeypot with no code execution.
Reports about ways it could be turned against its operator are especially welcome.

In scope:
- vulnerabilities in the code in this repository
- ways the software could be abused to harm its operator or third parties
- accidental exposure of secrets or private data by the software

Out of scope:
- reports about third-party services this project reports to
- social engineering, physical attacks, or denial of service against my infrastructure
- vulnerabilities in software that is not in this repository

## Safe harbor

Good-faith security research on your own copy of this software is welcome.
Please do not test against systems you do not own or have permission to test.

Thank you for helping keep this project safe.
