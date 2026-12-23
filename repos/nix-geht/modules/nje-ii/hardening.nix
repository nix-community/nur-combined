# Hardening shared by all NJE-II services, following
# https://wiki.nixos.org/wiki/Systemd/Hardening.
{
  ProtectSystem = "strict";
  PrivateDevices = true;
  PrivateTmp = true;
  PrivateMounts = true;
  PrivateIPC = true;
  ProtectHome = true;
  ProtectHostname = true;
  ProtectKernelTunables = true;
  ProtectKernelModules = true;
  ProtectKernelLogs = true;
  ProtectControlGroups = true;
  ProtectClock = true;
  ProtectProc = "invisible";
  NoNewPrivileges = true;
  RestrictSUIDSGID = true;
  RestrictRealtime = true;
  RestrictNamespaces = true;
  LockPersonality = true;
  KeyringMode = "private";
  MemoryDenyWriteExecute = true;
  RemoveIPC = true;
  SystemCallArchitectures = "native";
  SystemCallErrorNumber = "EPERM";
}
