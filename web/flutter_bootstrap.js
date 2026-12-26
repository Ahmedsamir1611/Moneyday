// The app's own start.
//
// Flutter's default loader clears the page and puts its own logo on screen
// while the engine boots, which is why the mark written in index.html was never
// seen on a cold load: it was removed before it could be. Handing the loader an
// onEntrypointLoaded of our own keeps the page exactly as it was written, and
// the app is drawn when it is actually ready.
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
    if (typeof window.moneydayBootDone === 'function') {
      window.moneydayBootDone();
    }
  },
});
