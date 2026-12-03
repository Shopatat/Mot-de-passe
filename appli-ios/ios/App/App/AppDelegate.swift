import UIKit
import WebKit
import Capacitor

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        return ApplicationDelegateProxy.shared.application(app, open: url, options: options)
    }

    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        return ApplicationDelegateProxy.shared.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }
}

/// Écran du jeu : la page web de Capacitor, plus l'écran qui reste allumé pendant la partie.
///
/// Le jeu demande `navigator.wakeLock` dès qu'on quitte le menu et le rend au retour au menu.
/// Dans une appli (WKWebView), cette API n'est pas garantie : on la remplace par une version
/// qui passe par iOS (`isIdleTimerDisabled`), sans toucher au code du jeu.
class JeuViewController: CAPBridgeViewController, WKScriptMessageHandler {

    private static let scriptEcran = """
    (() => {
      const poster = (on) => { try { webkit.messageHandlers.ecran.postMessage(on); } catch (e) {} };
      let actifs = new Set();
      class Sentinelle extends EventTarget {
        constructor() { super(); this.type = 'screen'; this.released = false; this.onrelease = null; }
        async release() {
          if (this.released) return;
          this.released = true;
          actifs.delete(this);
          if (!actifs.size) poster(false);
          const ev = new Event('release');
          this.dispatchEvent(ev);
          if (typeof this.onrelease === 'function') this.onrelease(ev);
        }
      }
      const verrou = {
        async request(type) {
          if (document.hidden) throw new DOMException('Page cachée', 'NotAllowedError');
          const s = new Sentinelle();
          actifs.add(s);
          poster(true);
          return s;
        }
      };
      try { Object.defineProperty(navigator, 'wakeLock', { value: verrou, configurable: true }); } catch (e) {}
      // Comme le vrai : relâché quand l'appli passe en arrière-plan (le jeu le redemande au retour).
      document.addEventListener('visibilitychange', () => {
        if (document.hidden) [...actifs].forEach((s) => s.release());
      });
    })();
    """

    override func webViewConfiguration(for instanceConfiguration: InstanceConfiguration) -> WKWebViewConfiguration {
        let config = super.webViewConfiguration(for: instanceConfiguration)
        config.userContentController.addUserScript(
            WKUserScript(source: JeuViewController.scriptEcran, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(RelaisMessages(self), name: "ecran")
        return config
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "ecran" else { return }
        UIApplication.shared.isIdleTimerDisabled = (message.body as? Bool) ?? false
    }
}

/// Évite que la page garde l'écran en vie pour toujours (WKUserContentController retient son destinataire).
private class RelaisMessages: NSObject, WKScriptMessageHandler {
    weak var cible: WKScriptMessageHandler?
    init(_ cible: WKScriptMessageHandler) { self.cible = cible }
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        cible?.userContentController(c, didReceive: message)
    }
}
