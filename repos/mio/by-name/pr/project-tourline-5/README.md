# project-tourline-5

Two packages track [Project Tourline 5](https://github.com/mathewdouglas/Project-Tourline-5) **v0.6.2**:

| Attr | What it is |
| --- | --- |
| `project-tourline-5` | Linux native Vulkan port (source + `linux-port.patch`) |
| `project-tourline-5-windows` | Official Windows x64 player ZIP via Wine + Proton’s D3D12 stack |

Upstream is Windows / Direct3D 12 only (Vulkan/Linux are out of their 1.0 roadmap). The Linux package ports the host to ps3recomp’s Vulkan RSX backend the same way `project-grand-tourer-advanced` does for GT6.

## Linux (`nix build .#project-tourline-5`)

Default build is **`GT5P_CHECK_ONLY`**: compiles the Linux host against ps3recomp’s smoke title (no disc). That verifies the port links.

Playable build — US disc **BCUS98114** with a **decrypted** `EMAIN.ELF` (or `EBOOT.elf`) next to `PS3_GAME/`:

```nix
pkgs.project-tourline-5.override {
  gameFiles = /path/to/gt5-us;  # contains PS3_GAME/ and EMAIN.ELF
}
```

Tourline’s Windows launcher unlocks via RPCS3 UI automation; Nix expects the ELF already decrypted.

## Windows (`nix build .#project-tourline-5-windows`)

Installs `project-tourline-5-v0.6.2-windows-x64.zip` into a Wine prefix and runs `tourline5.exe` with Proton-GE’s `vkd3d-proton` / DXVK DLLs. You still need your own disc for first-time setup. True MinGW cross-compile of the D3D12 host is not practical; this uses upstream’s MSVC release binaries.

## Notes

- Default Linux build is smoke/check-only (no disc). Full play needs `gameFiles` with `PS3_GAME/` + decrypted `EMAIN.ELF`.
- Linux drops Win32-only UI always; SPU-native/diagnostic TUs only in check-only (full lifts keep them).
- Update script also refreshes the coupled `ps3recomp` pin from `config/ps3recomp.json`; rebase `ps3recomp-linux.patch` if that pin moves.

## Update

```sh
out=$(nix build .#legacyPackages.x86_64-linux.project-tourline-5.updateScript --no-link --print-out-paths)
"$out"/bin/update-project-tourline-5
```
