{ lib, writers }:

(writers.writeNuBin "show-tray-items" ./app.nu).overrideAttrs (old: {
  meta = old.meta // {
    description = "列出 StatusNotifierWatcher 里注册的任务栏图标";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
