{
  flake.modules.nixos.postgresql-backup = {
    services.postgresqlBackup = {
      enable = true;
      location = "/var/lib/backup/postgresql";
      compression = "none"; # rustix handle this
      startAt = "*-*-* 0,12:35:00";
      pgdumpAllOptions = "--exclude-database=pii";
    };
  };
}
