#!/usr/bin/env python3
import sys
import json
import subprocess


def aws(*args):
    result = subprocess.run(
        ["aws"] + list(args),
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        print(result.stderr, file=sys.stderr)
        sys.exit(result.returncode)
    return json.loads(result.stdout)


identity = aws("sts", "get-caller-identity")
arn = identity["Arn"]
user_name = arn.split("/")[-1]

tags = aws("iam", "list-user-tags", "--user-name", user_name)
github_user = next(
    (t["Value"] for t in tags["Tags"] if t["Key"] == "GitHubUsername"),
    None,
)

if github_user is None:
    print(
        f"User {user_name} does not have a GitHubUsername tag",
        file=sys.stderr,
    )
    sys.exit(1)

role_arn = "arn:aws:iam::647655509210:role/simplerisk-developer"
session_name = f"simplerisk-dev-{github_user}"

result = subprocess.run(
    [
        "aws",
        "sts",
        "assume-role",
        "--role-arn",
        role_arn,
        "--role-session-name",
        session_name,
        "--tags",
        f"Key=GitHubUsername,Value={github_user}",
        "--transitive-tag-keys",
        "GitHubUsername",
        "--query",
        "Credentials",
        "--output",
        "json",
    ],
    capture_output=True,
    text=True,
)

if result.returncode != 0:
    print(result.stderr, file=sys.stderr)
    sys.exit(result.returncode)

creds = json.loads(result.stdout)

print(
    json.dumps(
        {
            "Version": 1,
            "AccessKeyId": creds["AccessKeyId"],
            "SecretAccessKey": creds["SecretAccessKey"],
            "SessionToken": creds["SessionToken"],
            "Expiration": creds["Expiration"],
        }
    )
)
