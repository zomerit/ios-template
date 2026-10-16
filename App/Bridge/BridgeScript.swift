import Foundation

/// The JavaScript injected at document start (RFC 0094 §5.5, RFC 0135 §6). It defines
/// `window.sapilonNative` only on the web host, so a foreign page loaded during sign-in never sees
/// the bridge.
///
/// Contract (version 2):
///   sapilonNative.platform            'ios'
///   sapilonNative.version             '2'
///   sapilonNative.methods             the methods this shell answers
///   sapilonNative.call(method, params) → Promise<result>; rejects with Error('unsupported')
///                                        for a method this shell does not implement
///   sapilonNative.on(event, handler)  → unsubscribe; events: appState, openUrl
///   sapilonNative._settle(id, outcome) shell → page, never called by the page
///   sapilonNative._emit(event, detail) shell → page, never called by the page
enum BridgeScript {
    static func source(webHost: String) -> String {
        let hostLiteral = jsString(webHost)
        let versionLiteral = jsString(AppConfig.bridgeVersion)
        let methodsLiteral = jsonArray(NativeBridge.methods)
        return """
        (function () {
          if (window.sapilonNative) return;
          if (location.host.toLowerCase() !== \(hostLiteral)) return;
          var pending = {};
          var handlers = {};
          var seq = 0;
          function post(id, method, params) {
            window.webkit.messageHandlers.sapilon.postMessage({ id: id, method: String(method), params: params || {} });
          }
          window.sapilonNative = {
            platform: 'ios',
            version: \(versionLiteral),
            methods: \(methodsLiteral),
            call: function (method, params) {
              return new Promise(function (resolve, reject) {
                var id = String(++seq);
                pending[id] = { resolve: resolve, reject: reject };
                try {
                  post(id, method, params);
                } catch (e) {
                  delete pending[id];
                  reject(e);
                }
              });
            },
            on: function (event, handler) {
              var name = String(event);
              if (!handlers[name]) {
                handlers[name] = [];
                try { post(String(++seq), 'listen', { event: name }); } catch (e) {}
              }
              handlers[name].push(handler);
              return function () {
                handlers[name] = (handlers[name] || []).filter(function (h) { return h !== handler; });
              };
            },
            _settle: function (id, outcome) {
              var p = pending[id];
              if (!p) return;
              delete pending[id];
              if (outcome && outcome.error !== undefined) p.reject(new Error(String(outcome.error)));
              else p.resolve(outcome ? outcome.result : undefined);
            },
            _emit: function (event, detail) {
              (handlers[event] || []).slice().forEach(function (h) {
                try { h(detail); } catch (e) { setTimeout(function () { throw e; }); }
              });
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

    static func jsonArray(_ values: [String]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: values)
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }
}
