<!DOCTYPE html>
<html>
  <head>
    <title>{{testName}} Test</title>
    <script>
      // Test-only harness: the worker pool loads its workers from the Flutter
      // asset path /assets/packages/cardano_flutter_sdk/workers/, which the
      // package:test server does not serve. That server does serve the same
      // files from lib/workers/ under its packages/ route, so every worker
      // (nested ones too) is started from a blob that rewrites those URLs.
      (function () {
        const from = "/assets/packages/cardano_flutter_sdk/workers/";
        const to = new URL("packages/cardano_flutter_sdk/workers/", document.baseURI).href;
        const shim = function (self, from, to) {
          const rewrite = (u) => {
            const s = String(u);
            const i = s.indexOf(from);
            return i < 0 ? s : to + s.substring(i + from.length);
          };
          const OrigWorker = self.Worker;
          const shimSource = String(self.__workerAssetsShim);
          self.Worker = class extends OrigWorker {
            constructor(url, options) {
              const target = rewrite(url);
              const source =
                "self.__workerAssetsShim=" + shimSource + ";" +
                "self.__workerAssetsShim(self," + JSON.stringify(from) + "," + JSON.stringify(to) + ");" +
                "importScripts(" + JSON.stringify(target) + ");";
              const blob = new Blob([source], { type: "application/javascript" });
              super(URL.createObjectURL(blob), options);
            }
          };
          const origFetch = self.fetch.bind(self);
          self.fetch = (input, init) =>
            origFetch(typeof input === "string" || input instanceof URL ? rewrite(input) : input, init);
        };
        self.__workerAssetsShim = shim;
        shim(self, from, to);
      })();
    </script>
    {{testScript}}
    <script src="packages/test/dart.js"></script>
  </head>
</html>
