import Foundation

/// The JavaScript injected at document start (RFC 0094 §5.5). It defines `window.sapilonNative`
/// only on the web host, so a foreign page loaded during sign-in never sees the bridge.
///
/// Contract (version 1):
///   sapilonNative.platform            'ios'
///   sapilonNative.version             '1'
///   sapilonNative.call(method, params) → Promise<result>; rejects with Error('unsupported')
///                                        for a method this shell does not implement
///   sapilonNative._settle(id, outcome) shell → page, never called by the page
enum BridgeScript {
    static func source(webHost: String) -> String {
        let hostLiteral = jsString(webHost)
        let versionLiteral = jsString(AppConfig.bridgeVersion)
        return """
        (function () {
          if (window.sapilonNative) return;
          if (location.host.toLowerCase() !== \(hostLiteral)) return;
          var pending = {};
          var seq = 0;
          window.sapilonNative = {
            platform: 'ios',
            version: \(versionLiteral),
            call: function (method, params) {
              return new Promise(function (resolve, reject) {
                var id = String(++seq);
                pending[id] = { resolve: resolve, reject: reject };
                try {
                  window.webkit.messageHandlers.sapilon.postMessage({ id: id, method: String(method), params: params || {} });
                } catch (e) {
                  delete pending[id];
                  reject(e);
                }
              });
            },
            _settle: function (id, outcome) {
              var p = pending[id];
              if (!p) return;
              delete pending[id];
              if (outcome && outcome.error !== undefined) p.reject(new Error(String(outcome.error)));
              else p.resolve(outcome ? outcome.result : undefined);
            }
          };
        })();
        """
    }

    /// A JSON string literal, safe to splice into script source.
    static func jsString(_ value: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
    }
}
