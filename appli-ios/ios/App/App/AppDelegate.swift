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

    /// Les sons lus par Web Audio (musique du menu, attentes de qualifs et de finale) sont chargés avec `fetch`.
    /// Pour un .mp3 ou un .wav demandé sans plage d'octets, Capacitor répond sans code HTTP : `fetch` voit une
    /// erreur et le jeu reste muet. On demande donc ces fichiers avec `Range: bytes=0-` (réponse 206 complète,
    /// le chemin qu'emprunte déjà la balise <audio>), et en dernier recours par XMLHttpRequest.
    private static let scriptSons = """
    (() => {
      const MEDIAS = ['mp3', 'wav', 'm4a', 'aac', 'aiff', 'flac', 'mp4', 'm4v', 'mov', 'ac3', 'au'];
      const media = (u) => {
        try {
          const x = new URL(u, location.href);
          if (x.protocol !== location.protocol || x.host !== location.host) return null; // origin vaut « null » pour capacitor://
          return MEDIAS.includes(x.pathname.split('.').pop().toLowerCase()) ? x.href : null;
        } catch (e) { return null; }
      };
      const parXHR = (href) => new Promise((ok, ko) => {
        const x = new XMLHttpRequest();
        x.open('GET', href);
        x.responseType = 'arraybuffer';
        x.onload = () => (x.response && x.response.byteLength ? ok(new Response(x.response, { status: 200 })) : ko(new TypeError('Son introuvable')));
        x.onerror = () => ko(new TypeError('Son introuvable'));
        x.send();
      });
      const fetchOrigine = window.fetch.bind(window);
      window.fetch = function (entree, options) {
        const href = (typeof entree === 'string' || entree instanceof URL) ? media(String(entree)) : null;
        if (!href || (options && options.method && options.method.toUpperCase() !== 'GET')) return fetchOrigine(entree, options);
        const entetes = new Headers((options && options.headers) || {});
        if (!entetes.has('Range')) entetes.set('Range', 'bytes=0-');
        return fetchOrigine(href, Object.assign({}, options, { headers: entetes }))
          .then((r) => (r.ok ? r : parXHR(href)), () => parXHR(href));
      };
    })();
    """

    /// Comme dans une appli native : un appui long sur du texte ne le sélectionne pas et n'ouvre pas de bulle
    /// (Copier, Rechercher…). Les champs de saisie (noms des joueurs) restent sélectionnables.
    private static let styleAppli = """
    (() => {
      const s = document.createElement('style');
      s.textContent = 'html{-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}'
        + 'input,textarea,[contenteditable]{-webkit-user-select:text;user-select:text;-webkit-touch-callout:default}';
      document.head.appendChild(s);
    })();
    """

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

    // Les scripts sont posés une fois la page web créée : Capacitor remplace le userContentController
    // de la configuration par le sien (prepareWebView), ce qui effaçait ceux ajoutés dans webViewConfiguration
    // (constaté au simulateur : ni le correctif des sons ni l'écran allumé n'étaient actifs en 1.0 (1) et (2)).
    // capacitorDidLoad est appelé avant le chargement de la page, les scripts s'appliquent donc dès le début.
    override func capacitorDidLoad() {
        super.capacitorDidLoad()
        guard let contenu = webView?.configuration.userContentController else { return }
        contenu.addUserScript(WKUserScript(source: JeuViewController.scriptSons, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        contenu.addUserScript(WKUserScript(source: JeuViewController.scriptEcran, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        contenu.addUserScript(WKUserScript(source: JeuViewController.styleAppli, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        contenu.add(RelaisMessages(self), name: "ecran")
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
