import { registerHooks } from "node:module"
import path from "node:path"
import { pathToFileURL } from "node:url"

const quartzHome = process.env.QUARTZ_HOME
if (quartzHome) {
  const fallbackParent = pathToFileURL(path.join(quartzHome, "package.json")).href
  registerHooks({
    resolve(specifier, context, nextResolve) {
      try {
        return nextResolve(specifier, context)
      } catch (err) {
        if (
          err?.code === "ERR_MODULE_NOT_FOUND" &&
          !specifier.startsWith(".") &&
          !specifier.startsWith("/") &&
          !specifier.startsWith("file:") &&
          !specifier.startsWith("node:") &&
          context.parentURL !== fallbackParent
        ) {
          return nextResolve(specifier, { ...context, parentURL: fallbackParent })
        }
        throw err
      }
    },
  })
}
