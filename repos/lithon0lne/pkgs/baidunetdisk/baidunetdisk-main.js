if (typeof module !== 'undefined') {
  // Keep app.asar intact for Baidu's integrity check; use the fixed native addon.
  const koffiPath = `${__dirname}/koffi.node`;
  require(koffiPath);
  require.cache[`${__dirname}/resources/app.asar/node_modules/koffi/build/koffi/linux_x64/koffi.node`] = require.cache[koffiPath];
}

if (process.type === 'renderer') {
  if (typeof module !== 'undefined') {
    const nodeModules = `${__dirname}/resources/app.asar/node_modules`;
    module.paths.unshift(nodeModules);
    global.module.paths.unshift(nodeModules);
  }
} else {
  // libbrowserengine spawns long-lived worker threads in dlopened libraries,
  // but unloading the engine during shutdown unmaps their code while those
  // threads are still running. Pin the libraries for the process lifetime.
  const koffi = require(`${__dirname}/koffi.node`);
  const dlopen = koffi.load('libc.so.6').func('void *dlopen(const char *filename, int flags)');
  for (const name of [ 'libkernel.so', 'libbnusdk.so' ]) {
    dlopen(`${__dirname}/${name}`, 0x1);
  }

  const { app, session } = require('electron');
  const appPath = `${__dirname}/resources/app.asar`;
  const metadata = require(`${appPath}/package.json`);
  const getPath = app.getPath.bind(app);

  app.setAppPath(appPath);
  app.setName(metadata.name);
  app.getVersion = () => metadata.version;
  app.getPath = name => name === 'exe' ? __filename : getPath(name);
  process.resourcesPath = `${__dirname}/resources`;
  app.whenReady().then(() => {
    session.defaultSession.setPreloads([
      ...session.defaultSession.getPreloads(),
      __filename,
    ]);
  });
  require(appPath);
}
