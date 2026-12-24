const { app, Notification } = require("electron");
const { readFileSync, writeFileSync } = require("node:fs");
const { RTLD_NOW } = require("node:os").constants.dlopen;

// Keep exceptions exact so a new library or ABI gets reviewed on update.
const optional = new Set([
  // Alternative names and versions. We use MIT Kerberos, GTK 3,
  // libnotify.so.4 and the bundled libvulkan.so.1.
  "libgssapi.so.1", "libgssapi.so.2", "libgssapi.so.4",
  "libgtk-4.so.1", "libnotify.so.1", "libnotify.so.5", "libvulkan.so",
  // Vendor drivers, test libraries and graphics debugging tools.
  "libGLX_nvidia.so.0", "libvulkan_freedreno.so", "libvulkan_intel.so",
  "libvulkan_radeon.so", "libEGL_test.so", "librenderdoc.so",
  // Optional Chromium speech recognition and ML plugins.
  "libsoda.so", "libLiteRtGpuAccelerator.so", "libLiteRtVulkanAccelerator.so",
  "libLiteRtWebGpuAccelerator.so",
]);

app.whenReady().then(() => {
  const failures = [];
  if (!Notification.isSupported()) failures.push("Desktop notifications unsupported");

  const checked = [];
  for (let name of readFileSync("libraries", "utf8").trim().split("\n")) {
    if (optional.has(name)) continue;
    // Chromium appends the VA-API major version at runtime.
    if (name === "libva.so." || name === "libva-drm.so.") name += "2";
    checked.push(name);
    try {
      process.dlopen({ exports: {} }, name, RTLD_NOW);
    } catch (error) {
      // Node checks addon registration after dlopen succeeds. Ordinary
      // shared libraries have no Node registration entry point.
      if (error.message.startsWith("Module did not self-register:")) continue;
      failures.push(`Failed to load ${name}: ${error.message}`);
    }
  }

  if (failures.length) throw new Error(failures.join("\n"));
  writeFileSync(process.env.out, checked.join("\n") + "\n");
  app.quit();
}).catch((error) => {
  console.error(error);
  app.exit(1);
});
