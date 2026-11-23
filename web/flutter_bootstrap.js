{{flutter_js}}
{{flutter_build_config}}

// IndexedDB-backed SQLite keeps a memory cache per tab. Allow one writer.
navigator.locks.request('quraishi-tailor-workshop', {ifAvailable: true}, async lock => {
  if (!lock) {
    document.body.textContent = 'Close the other Quraishi Tailor tab, then reload this page.';
    return;
  }
  await _flutter.loader.load({config: {canvasKitBaseUrl: 'canvaskit/'}});
  await new Promise(() => {});
});
