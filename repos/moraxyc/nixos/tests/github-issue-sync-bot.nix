{
  lib,
  pkgs,
}:

let
  mockMatrixServer = pkgs.writeText "mock-matrix-server.py" ''
    import http.server
    import json
    import sys
    import time
    import urllib.parse

    EXPECTED_TOKEN = sys.argv[1]
    PORT = int(sys.argv[2])

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            sys.stderr.write(f"[mock-matrix] {fmt % args}\n")
            sys.stderr.flush()

        def _send_json(self, status, body):
            payload = json.dumps(body).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def _check_auth(self):
            if self.headers.get("Authorization") != f"Bearer {EXPECTED_TOKEN}":
                self._send_json(401, {"errcode": "M_UNKNOWN_TOKEN", "error": "Invalid token"})
                return False
            return True

        def do_GET(self):
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path
            query = urllib.parse.parse_qs(parsed.query)

            if path == "/_matrix/client/versions":
                return self._send_json(200, {"versions": ["v1.11"]})

            if not self._check_auth():
                return

            if path.endswith("/account/whoami"):
                return self._send_json(200, {"user_id": "@issuebot:test.local", "device_id": "TESTDEV"})

            if path.endswith("/account_data/m.direct"):
                return self._send_json(404, {"errcode": "M_NOT_FOUND", "error": "Not found"})

            if path.endswith("/joined_rooms"):
                return self._send_json(200, {"joined_rooms": []})

            if path.endswith("/sync"):
                if "since" in query:
                    time.sleep(1.0)
                return self._send_json(200, {
                    "next_batch": "s1",
                    "rooms": {"join": {}, "invite": {}, "leave": {}},
                })

            return self._send_json(200, {})

        def do_POST(self):
            length = int(self.headers.get("Content-Length", "0"))
            if length:
                self.rfile.read(length)
            if not self._check_auth():
                return
            parsed = urllib.parse.urlparse(self.path)
            if parsed.path.endswith("/filter"):
                return self._send_json(200, {"filter_id": "1"})
            return self._send_json(200, {})

    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
  '';

  mkMockMatrixService = token: port: {
    description = "Mock Matrix homeserver for github-issue-sync-bot test";
    wantedBy = [ "multi-user.target" ];
    before = [ "github-issue-sync-bot.service" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.python3}/bin/python3 ${mockMatrixServer} ${token} ${toString port}";
    };
  };

  testAppKey = pkgs.runCommand "test-github-app.pem" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    openssl genrsa 2048 > "$out"
  '';
in
pkgs.testers.runNixOSTest {
  name = "github-issue-sync-bot";

  nodes = {
    pat = _: {
      imports = [ ../modules/services/misc/github-issue-sync-bot.nix ];

      systemd.services.mock-matrix = mkMockMatrixService "test-matrix-token-pat" 8008;
      systemd.services.github-issue-sync-bot.after = [ "mock-matrix.service" ];

      services.github-issue-sync-bot = {
        enable = true;
        package = pkgs.github-issue-sync-bot;
        settings = {
          matrix = {
            homeserverUrl = "http://127.0.0.1:8008";
            accessToken._secret = pkgs.writeText "matrix-token" "test-matrix-token-pat\n";
          };
          github.token._secret = pkgs.writeText "github-token" "ghp_test_token_value\n";
          sync.intervalSeconds = 0;
        };
      };
    };

    app = _: {
      imports = [ ../modules/services/misc/github-issue-sync-bot.nix ];

      systemd.services.mock-matrix = mkMockMatrixService "test-matrix-token-app" 8008;
      systemd.services.github-issue-sync-bot.after = [ "mock-matrix.service" ];

      # Root-only 0400 secrets verify LoadCredential works under DynamicUser = true.
      system.activationScripts.test-secrets = ''
        install -d -m 0700 /run/secrets
        printf '%s\n' 'test-matrix-token-app' > /run/secrets/matrix-token
        printf '%s\n' 'sk-test-llm-key' > /run/secrets/llm-api-key
        cp ${testAppKey} /run/secrets/github-app.pem
        chmod 0400 /run/secrets/matrix-token /run/secrets/llm-api-key /run/secrets/github-app.pem
      '';

      services.github-issue-sync-bot = {
        enable = true;
        package = pkgs.github-issue-sync-bot;
        settings = {
          matrix = {
            homeserverUrl = "http://127.0.0.1:8008";
            accessToken._secret = "/run/secrets/matrix-token";
          };
          github = {
            appId = "123456";
            privateKeyPath = "/run/secrets/github-app.pem";
          };
          llm = {
            baseUrl = "http://127.0.0.1:9999/v1";
            apiKey._secret = "/run/secrets/llm-api-key";
            model = "test-model";
            maxMessages = 50;
          };
          sync.intervalSeconds = 0;
        };
      };
    };
  };

  testScript = ''
    from datetime import timedelta
    import json

    start_all()

    # PAT node: optional llm omitted, _secret injection, SQLite DB & Matrix storage persistence, restart.
    pat.wait_for_unit("mock-matrix.service")
    pat.wait_for_open_port(8008)
    pat.wait_for_unit("github-issue-sync-bot.service")

    pat.wait_until_succeeds(
        "journalctl -u github-issue-sync-bot.service | grep -q 'GitHub 服务已启动'",
        timeout=timedelta(seconds=30),
    )
    pat.wait_until_succeeds(
        "journalctl -u github-issue-sync-bot.service | grep -q 'bot github-issue-sync 已启动'",
        timeout=timedelta(seconds=30),
    )
    pat.wait_until_succeeds("test -s /var/lib/github-issue-sync-bot/data/issuebot.db", timeout=timedelta(seconds=30))
    pat.wait_until_succeeds("test -s /var/lib/github-issue-sync-bot/matrix/storage.json", timeout=timedelta(seconds=30))
    pat.succeed("systemctl is-active github-issue-sync-bot.service")

    # Verify runtime config permissions and that secrets never enter systemd Environment.
    mode = pat.succeed("stat -c '%a' /run/github-issue-sync-bot/config.json").strip()
    assert mode == "600", f"unexpected mode: {mode}"
    env_out = pat.succeed("systemctl show -p Environment --value github-issue-sync-bot.service")
    assert "test-matrix-token-pat" not in env_out, env_out
    assert "ghp_test_token_value" not in env_out, env_out
    cfg_pat = json.loads(pat.succeed("cat /run/github-issue-sync-bot/config.json"))
    assert cfg_pat["matrix"]["accessToken"] == "test-matrix-token-pat"
    assert cfg_pat["github"]["token"] == "ghp_test_token_value"
    assert "llm" not in cfg_pat, cfg_pat

    # Restart preserves SQLite DB and Matrix storage.
    pat.succeed("systemctl restart github-issue-sync-bot.service")
    pat.wait_for_unit("github-issue-sync-bot.service")
    pat.wait_until_succeeds("test -s /var/lib/github-issue-sync-bot/data/issuebot.db", timeout=timedelta(seconds=30))
    pat.succeed("test -s /var/lib/github-issue-sync-bot/matrix/storage.json")

    # GitHub App + LLM node: LoadCredential PEM private key and LLM _secret injection.
    app.wait_for_unit("mock-matrix.service")
    app.wait_for_open_port(8008)
    app.wait_for_unit("github-issue-sync-bot.service")

    app.wait_until_succeeds(
        "journalctl -u github-issue-sync-bot.service | grep -q 'GitHub 服务已启动'",
        timeout=timedelta(seconds=30),
    )
    app.wait_until_succeeds(
        "journalctl -u github-issue-sync-bot.service | grep -q 'bot github-issue-sync 已启动'",
        timeout=timedelta(seconds=30),
    )
    app.wait_until_succeeds("test -s /var/lib/github-issue-sync-bot/matrix/storage.json", timeout=timedelta(seconds=30))
    app.succeed("systemctl is-active github-issue-sync-bot.service")

    cfg_app = json.loads(app.succeed("cat /run/github-issue-sync-bot/config.json"))
    assert cfg_app["github"]["appId"] == "123456"
    assert cfg_app["github"]["privateKeyPath"] == "/run/credentials/github-issue-sync-bot.service/github-private-key", cfg_app
    assert cfg_app["llm"]["apiKey"] == "sk-test-llm-key"
    assert cfg_app["llm"]["model"] == "test-model"
    assert cfg_app["llm"]["maxMessages"] == 50
  '';

  meta.maintainers = with lib.maintainers; [ moraxyc ];
}
