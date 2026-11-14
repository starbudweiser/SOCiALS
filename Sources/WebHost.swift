// SOCiALS — la session d'un compte : une vue WebKit isolée (données propres à ce compte), avec mise en veille,
// pastille de non lus (lue dans le titre de la page), notifications, téléchargements et fenêtres de connexion.
import AppKit
import Darwin
import Network
import UserNotifications
import WebKit

enum Browser {
    /// Version de Safari installée sur ce Mac : Google et Meta recoupent l'identité annoncée avec les fonctions réellement
    /// présentes dans le moteur, une version trop ancienne les rend méfiants.
    static let safariVersion: String = {
        if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari"),
           let v = Bundle(url: u)?.infoDictionary?["CFBundleShortVersionString"] as? String, !v.isEmpty { return v }
        let o = ProcessInfo.processInfo.operatingSystemVersion
        return "\(o.majorVersion).\(o.minorVersion)"
    }()
    /// Identité de Safari, telle que l'annonce le vrai Safari du Mac.
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(safariVersion) Safari/605.1.15"
    static var isDev: Bool { (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev") }
    /// Essais : `SOCIALS_FEED_DEBUG=1` écrit les décisions du fil sur la sortie standard.
    static func debug(_ s: @autoclosure () -> String) {
        if ProcessInfo.processInfo.environment["SOCIALS_FEED_DEBUG"] == "1" { print("feed: " + s()); fflush(stdout) }
    }

    /// Monde JavaScript isolé du pont : `window.webkit.messageHandlers` n'existe que là, la page ne le voit pas
    /// (c'est l'un des signes qui trahissent un navigateur intégré).
    static let world = WKContentWorld.world(name: "socials")
    private static let event = "sc" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10)
    /// Événement secret qui rejoue le clic d'une notification (nom aléatoire à chaque lancement, comme `event`).
    private static let replayEvent = "sr" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10)

    /// Rejoue le clic de la notification `id` dans la page ; l'expression vaut `true` si l'objet existe encore.
    static func replayScript(_ id: Int) -> String {
        "(function(){var d={id:\(id)};window.dispatchEvent(new CustomEvent('\(replayEvent)',{detail:d}));return d.ok===true;})()"
    }

    /// Côté page : l'API `Notification` (absente de WKWebView), l'état des autorisations. Les fonctions de remplacement
    /// se présentent comme des fonctions natives (nom, longueur, `toString`) et occupent la place des originales.
    static let pageScript = """
    (function(){
      var post = function(m){ try { window.dispatchEvent(new CustomEvent('\(event)', {detail: JSON.stringify(m)})); } catch(e){} };
      var names = new WeakMap(), origToString = Function.prototype.toString;
      var fts = function toString(){ var n = names.get(this); return n === undefined ? origToString.call(this) : 'function ' + n + '() { [native code] }'; };
      names.set(fts, 'toString');
      try { Object.defineProperty(Function.prototype, 'toString', {value: fts, writable: true, configurable: true, enumerable: false}); } catch(e){}
      function nat(fn, name, len){
        try { Object.defineProperty(fn, 'name', {value: name, configurable: true}); Object.defineProperty(fn, 'length', {value: len, configurable: true}); } catch(e){}
        names.set(fn, name); return fn;
      }
      var _fetch = window.fetch, table = {}, order = [], seq = 0, lst = new WeakMap();
      function linkOf(o){
        try {
          var d = o && o.data; if (typeof d === 'string') return d;
          if (d && typeof d === 'object') { var u = d.url || d.link || d.href || (d.data && (d.data.url || d.data.link)); if (typeof u === 'string') return u; }
        } catch(e){}
        return '';
      }
      function note(title, opts){
        opts = opts || {};
        var id = ++seq, ic = typeof opts.icon === 'string' ? opts.icon : '';
        var m = {t:'notify', id:id, title:String(title), body:String(opts.body||''), tag:String(opts.tag||''), link:linkOf(opts)};
        if (/^https:/i.test(ic) || (/^data:image\\//i.test(ic) && ic.length < 400000)) m.icon = ic;
        post(m);
        if (/^blob:/i.test(ic) && _fetch) {
          try { _fetch.call(window, ic).then(function(r){ return r.blob(); }).then(function(b){
            if (!b || b.size > 400000) return;
            var fr = new FileReader(); fr.onload = function(){ post({t:'icon', id:id, data:String(fr.result)}); }; fr.readAsDataURL(b);
          }).catch(function(){}); } catch(e){}
        }
        return id;
      }
      var N = nat(function Notification(title, opts){
        opts = opts || {};
        this.title = String(title); this.body = opts.body || ''; this.tag = opts.tag || ''; this.icon = opts.icon || ''; this.data = opts.data;
        this.onclick = null; this.onclose = null; this.onerror = null; this.onshow = null;
        var id = note(title, opts); table[id] = this; order.push(id);
        if (order.length > 50) delete table[order.shift()];
      }, 'Notification', 1);
      window.addEventListener('\(replayEvent)', function(e){
        var d = e.detail || {}, n = table[d.id]; if (!n) return;
        try { window.focus(); } catch(x){}
        var ev; try { ev = new Event('click'); } catch(x){ ev = {type:'click'}; }
        try { if (typeof n.onclick === 'function') n.onclick.call(n, ev); } catch(x){}
        (lst.get(n) || []).slice().forEach(function(f){ try { (typeof f === 'function' ? f : f.handleEvent).call(n, ev); } catch(x){} });
        d.ok = true;
      }, true);
      try {
        Object.defineProperty(N, 'permission', {get: nat(function(){ return 'granted'; }, 'get permission', 0), enumerable: true, configurable: true});
        Object.defineProperty(N, 'maxActions', {get: nat(function(){ return 0; }, 'get maxActions', 0), enumerable: true, configurable: true});
        Object.defineProperty(N, 'requestPermission', {value: nat(function requestPermission(cb){ post({t:'perm'}); if (typeof cb === 'function') cb('granted'); return Promise.resolve('granted'); }, 'requestPermission', 0), writable: true, enumerable: true, configurable: true});
        N.prototype.close = nat(function close(){}, 'close', 0);
        N.prototype.addEventListener = nat(function addEventListener(type, fn){
          try { if (type === 'click' && fn) { var l = lst.get(this) || []; l.push(fn); lst.set(this, l); } } catch(e){}
        }, 'addEventListener', 2);
        N.prototype.removeEventListener = nat(function removeEventListener(type, fn){
          try { var l = lst.get(this); if (type === 'click' && l) lst.set(this, l.filter(function(f){ return f !== fn; })); } catch(e){}
        }, 'removeEventListener', 2);
        N.prototype.dispatchEvent = nat(function dispatchEvent(){ return true; }, 'dispatchEvent', 1);
        Object.defineProperty(window, 'Notification', {value: N, configurable: true, writable: true});
      } catch(e){ window.Notification = N; }
      try {
        if (window.Permissions && Permissions.prototype.query) {
          var q = Permissions.prototype.query;
          Object.defineProperty(Permissions.prototype, 'query', {value: nat(function query(d){
            if (d && d.name === 'notifications') return Promise.resolve({state:'granted', onchange:null, addEventListener:function(){}, removeEventListener:function(){}});
            return q.apply(this, arguments);
          }, 'query', 1), writable: true, enumerable: true, configurable: true});
        }
      } catch(e){}
      try {
        if (window.ServiceWorkerRegistration && ServiceWorkerRegistration.prototype) {
          Object.defineProperty(ServiceWorkerRegistration.prototype, 'showNotification', {value: nat(function showNotification(title, opts){ note(title, opts); return Promise.resolve(); }, 'showNotification', 1), writable: true, enumerable: true, configurable: true});
        }
      } catch(e){}
    })();
    """

    /// Côté monde isolé : relaie les messages de la page vers l'appli.
    static let relayScript = """
    window.addEventListener('\(event)', function(e){
      try { window.webkit.messageHandlers.socials.postMessage(JSON.parse(e.detail)); } catch(x){}
    }, true);
    """

    /// Branche le pont sur une configuration de vue.
    @MainActor static func install(in cfg: WKWebViewConfiguration, handler: WKScriptMessageHandler) {
        let ucc = cfg.userContentController
        ucc.add(handler, contentWorld: world, name: "socials")
        ucc.addUserScript(WKUserScript(source: pageScript, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        ucc.addUserScript(WKUserScript(source: relayScript, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: world))
    }

    /// Adresse de la meilleure icône déclarée par la page (apple-touch-icon d'abord).
    static let iconScript = """
    (function(){var best=null,bs=-1;document.querySelectorAll('link[rel~="apple-touch-icon"],link[rel~="apple-touch-icon-precomposed"],link[rel~="icon"],link[rel="shortcut icon"]').forEach(function(l){
      var h=l.href; if(!h) return; var s=parseInt(((l.sizes&&l.sizes.value)||'').split('x')[0])||0;
      if(/apple-touch/.test(l.rel)) s+=1000; if(/\\.svg(\\?|$)/i.test(h)) s-=500; if(s>bs){best=h;bs=s;} });
      return best||(location.origin+'/apple-touch-icon.png');})()
    """
}

// MARK: - Mémoire réellement utilisée

enum MemoryProbe {
    /// Mémoire du processus de rendu d'une vue (empreinte physique, comme le Moniteur d'activité), en octets.
    @MainActor static func footprint(of webView: WKWebView) -> UInt64? {
        let sel = NSSelectorFromString("_webProcessIdentifier")
        guard webView.responds(to: sel), let pid = webView.value(forKey: "_webProcessIdentifier") as? Int32, pid > 0 else { return nil }
        var info = rusage_info_current()
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_CURRENT, $0) }
        }
        return r == 0 ? info.ri_phys_footprint : nil
    }
}

// MARK: - Icônes réelles des services

enum IconCache {
    static var dir: URL { Paths.support.appendingPathComponent("Icons", isDirectory: true) }
    static func file(_ k: String) -> URL { dir.appendingPathComponent(k + ".png") }
    static func image(for k: String) -> NSImage? { NSImage(contentsOf: file(k)) }

    /// Télécharge l'icône déclarée par le site lui-même (aucun service tiers) ; refusée si trop petite (le monogramme reste alors).
    @MainActor static func fetch(from webView: WKWebView, key: String, completion: @escaping (NSImage?) -> Void) {
        webView.evaluateJavaScript(Browser.iconScript) { result, _ in
            guard let s = result as? String, let url = URL(string: s), url.scheme?.hasPrefix("http") == true else { completion(nil); return }
            Task {
                guard let (data, resp) = try? await URLSession.shared.data(from: url),
                      (resp as? HTTPURLResponse)?.statusCode == 200,
                      let rep = NSBitmapImageRep(data: data), min(rep.pixelsWide, rep.pixelsHigh) >= 96,
                      let png = rep.representation(using: .png, properties: [:]) else { await MainActor.run { completion(nil) }; return }
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? png.write(to: file(key), options: .atomic)
                await MainActor.run { completion(NSImage(data: png)) }
            }
        }
    }
}

// MARK: - Notifications

@MainActor
enum Notifier {
    private static var prepared = false

    static func prepare() {
        guard !prepared, Bundle.main.bundleURL.pathExtension == "app" else { return }
        prepared = true
        let c = UNUserNotificationCenter.current()
        c.delegate = NotifierDelegate.shared
        c.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func post(from s: ServiceSession, title: String, body: String, tag: String) {
        let d = UserDefaults.standard
        guard !CurtainCenter.shared.drawn else { return }                  // rideau tiré : aucune bannière, et rien n'est rejoué à la levée
        guard d.bool(forKey: "notificationsEnabled"), !AppModel.shared.dnd, s.account.notifications else { return }
        if AppModel.shared.selectedID == s.id, NSApp.isActive, AppModel.shared.mainWindowVisible { return }
        prepare()
        let lock = LockCenter.shared
        let c = UNMutableNotificationContent()
        let service = [s.account.displayName, s.account.label].filter { !$0.isEmpty }.joined(separator: " · ")
        if !d.bool(forKey: "notifPreview") {
            c.title = L.t("notif.service", s.account.displayName)
        } else if lock.bannerLocked(s.id) {
            // un compte protégé n'envoie jamais de texte ni de photo dans une bannière, même ouvert : la bannière est hors de SOCiALS
            if lock.hideNames { c.title = service; c.body = L.t("calm.notif.newmessage") }
            else { c.title = title; c.subtitle = service; c.body = L.t("lock.msg") }
        } else {
            c.title = title
            c.body = body
            c.subtitle = service
        }
        if d.bool(forKey: "notifSound") { c.sound = .default }
        c.userInfo = ["account": s.id.uuidString]
        let id = tag.isEmpty ? UUID().uuidString : "\(s.id.uuidString)-\(tag)"
        send(UNNotificationRequest(identifier: id, content: c, trigger: nil), summary: "bannière « \(c.title) » · \(c.subtitle) · \(c.body)")
    }

    /// « Rappel : Léa Martin » : une personne revient d'un « plus tard » ; le clic l'ouvre. Mêmes réglages que les autres notifications.
    static func reminder(person id: UUID, name: String, preview: String) {
        let d = UserDefaults.standard
        guard !CurtainCenter.shared.drawn else { return }
        guard d.bool(forKey: "notificationsEnabled"), !AppModel.shared.dnd else { return }
        prepare()
        let lock = LockCenter.shared
        let acc = PeopleStore.shared.person(id)?.latest?.accountID
        let prot = acc.map { lock.bannerLocked($0) } ?? false
        let c = UNMutableNotificationContent()
        if prot, lock.hideNames, let acc {
            c.title = L.t("people.reminder.note", lock.name(acc))
        } else {
            c.title = L.t("people.reminder.note", name)
            if d.bool(forKey: "notifPreview") { c.body = prot ? L.t("lock.msg") : preview }
        }
        if d.bool(forKey: "notifSound") { c.sound = .default }
        c.userInfo = ["person": id.uuidString]
        send(UNNotificationRequest(identifier: "person-\(id.uuidString)", content: c, trigger: nil), summary: "rappel « \(c.title) » · \(c.body)")
    }

    static func simple(title: String, body: String, path: String? = nil) {
        guard !CurtainCenter.shared.drawn else { return }
        prepare()
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body
        if let path { c.userInfo = ["path": path] }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}

final class NotifierDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotifierDelegate()
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let account = info["account"] as? String, path = info["path"] as? String, person = info["person"] as? String, digest = info["digest"] as? String
        Task { @MainActor in
            if let digest, let id = UUID(uuidString: digest) {
                Presence.shared.showMain()
                AppModel.shared.openDigest(id)
            } else if let person, let id = UUID(uuidString: person) {
                // fenêtre principale cachée : le coup d'œil s'ouvre sur la personne ; sinon la fenêtre s'ouvre sur elle
                if AppModel.shared.mainWindowVisible { Presence.shared.showMain(); PeopleStore.shared.open(id) }
                else { Glance.shared.open(person: id) }
            } else if let account, let id = UUID(uuidString: account) {
                AppModel.shared.select(id)
                Presence.shared.showMain()
            } else if let path {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            }
            completionHandler()
        }
    }
}

// MARK: - Téléchargements

@MainActor
final class DownloadHandler: NSObject, WKDownloadDelegate {
    static let shared = DownloadHandler()
    private var targets: [ObjectIdentifier: URL] = [:]

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        var dest = dir.appendingPathComponent(suggestedFilename.isEmpty ? "download" : suggestedFilename)
        let base = dest.deletingPathExtension().lastPathComponent, ext = dest.pathExtension
        var n = 1
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = dir.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"); n += 1
        }
        targets[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let dest = targets.removeValue(forKey: ObjectIdentifier(download)) else { return }
        Notifier.simple(title: L.t("dl.done"), body: dest.lastPathComponent, path: dest.path)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        targets.removeValue(forKey: ObjectIdentifier(download))
        Notifier.simple(title: L.t("dl.failed"), body: error.localizedDescription)
    }
}

// MARK: - Retour du réseau

/// Surveille le réseau : au retour de la connexion, les services dont le chargement a échoué se rechargent d'eux-mêmes.
@MainActor
final class NetWatch {
    static let shared = NetWatch()
    private let monitor = NWPathMonitor()
    private var started = false
    private var online = true
    private var observers: [UUID: () -> Void] = [:]

    func observe(_ id: UUID, _ retry: @escaping () -> Void) {
        observers[id] = retry
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { [weak self] path in
            let ok = path.status == .satisfied
            Task { @MainActor in self?.changed(ok) }
        }
        monitor.start(queue: DispatchQueue(label: "socials.netwatch"))
    }

    private func changed(_ ok: Bool) {
        let returned = ok && !online
        online = ok
        guard returned, !DemoMode.offline else { return }
        // le temps que la résolution des noms revienne
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.observers.values.forEach { $0() } }
    }
}

// MARK: - La session

@MainActor
final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ t: WKScriptMessageHandler) { target = t }
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(ucc, didReceive: message)
    }
}

@MainActor
final class ServiceSession: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let id: UUID
    private(set) var account: Account
    /// nil : le service est en veille (aucune mémoire de rendu), il se recharge au clic.
    @Published private(set) var webView: WKWebView?
    @Published var unread = 0
    @Published var title = ""
    @Published var host = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var progress = 0.0
    /// Dernier chargement échoué (page d'erreur affichée) : `offline` si le réseau était coupé.
    struct Failure: Equatable { let offline: Bool; let target: URL }
    @Published private(set) var failed: Failure?
    private var expectingErrorPage = false
    @Published var icon: NSImage?
    /// Application externe : emplacement trouvé, et état (lancée ou non).
    @Published private(set) var appURL: URL?
    @Published private(set) var running = false
    private var appObservers: [NSObjectProtocol] = []

    var lastActive = Date()
    /// La page affichée est un chemin du fil d'actualité (réseaux concernés seulement).
    private(set) var onFeedPath = false
    private var bounces: [Date] = []
    /// Structure modifiée (vue créée ou détruite).
    var onStructure: (() -> Void)?
    var onUnread: (() -> Void)?
    var onAccountChange: (() -> Void)?

    private var kvo: [NSKeyValueObservation] = []
    private var popups: [NSWindow] = []
    private var iconTried = false
    var zoom: CGFloat = 1

    var isLoaded: Bool { webView != nil }
    /// Mode démonstration : l'aspect « éveillé » sans vue réelle.
    var demoAwake = false
    var appearsLoaded: Bool { account.isApp || webView != nil || demoAwake }
    var isApp: Bool { account.isApp }
    private var iconKey: String { account.key == "custom" ? account.id.uuidString : account.key }

    init(account: Account) {
        self.id = account.id
        self.account = account
        super.init()
        if account.isApp {
            refreshApp()
            let c = NSWorkspace.shared.notificationCenter
            for n in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
                appObservers.append(c.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.refreshApp() } })
            }
        } else {
            icon = IconCache.image(for: iconKey)
            host = (account.lastURL.flatMap(URL.init(string:)) ?? account.startURL).host ?? ""
        }
    }

    deinit { appObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) } }

    func update(_ a: Account) {
        account = a
        if a.isApp { refreshApp() }
        objectWillChange.send()
    }

    // MARK: application externe

    /// Retrouve l'appli, son icône et son état ; ne publie que ce qui a changé.
    func refreshApp() {
        guard account.isApp else { return }
        let url = AppLink.url(for: account)
        if url != appURL { appURL = url; icon = url.map { AppLink.icon(at: $0) } }
        let id = url.flatMap { AppLink.bundleID(at: $0) } ?? account.bundleID ?? account.def?.bundleID
        let r = AppLink.isRunning(bundleID: id)
        if r != running { running = r }
    }

    func launchApp() { AppLink.launch(account) }

    /// Choix d'une autre appli (appli introuvable, ou changement de version installée).
    func chooseApp() {
        guard account.isApp, let u = AppLink.choose() else { return }
        account.appPath = u.path
        account.bundleID = AppLink.bundleID(at: u)
        if account.key == "app" { account.name = AppLink.displayName(at: u) }
        refreshApp()
        onAccountChange?()
        objectWillChange.send()
    }

    // MARK: veille et réveil

    func wake() {
        guard !account.isApp, webView == nil else { return }
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = WKWebsiteDataStore(forIdentifier: account.id)
        cfg.preferences.isElementFullscreenEnabled = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        Browser.install(in: cfg, handler: WeakHandler(self))
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.customUserAgent = Browser.userAgent
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        wv.allowsMagnification = true
        wv.pageZoom = zoom
        if Browser.isDev { wv.isInspectable = true }
        wv.autoresizingMask = [.width, .height]
        observe(wv)
        webView = wv
        lastActive = Date()
        isLoading = true
        NetWatch.shared.observe(id) { [weak self] in self?.retryAfterFailure() }
        if DemoMode.loading {
            progress = 0.62                      // essai : chargement figé, rien n'est demandé au réseau
        } else if DemoMode.offline {
            let t = account.lastURL.flatMap(URL.init(string:)) ?? account.startURL
            loadFailed(wv, NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet, userInfo: [NSURLErrorFailingURLStringErrorKey: t.absoluteString]))
        } else if let demo = DemoContent.html(for: account.key) {
            wv.loadHTMLString(demo, baseURL: nil)
        } else {
            wv.load(URLRequest(url: initialURL()))
        }
        onStructure?()
    }

    /// Adresse de départ : en minuté et en fermé, la messagerie ; la dernière page n'est reprise que si ce n'est pas du fil.
    private func initialURL() -> URL {
        let last = account.lastURL.flatMap(URL.init(string:))
        if let r = account.feedRule, account.feed != .open {
            if let l = last, !r.isFeed(l) { return l }
            return r.messagesURL
        }
        return last ?? account.startURL
    }

    /// Retour du réseau : recharge l'adresse qui avait échoué.
    private func retryAfterFailure() {
        guard let f = failed, let wv = webView else { return }
        wv.load(URLRequest(url: f.target))
    }

    func hibernate() {
        guard let wv = webView, !Glance.shared.lent.contains(id) else { return }
        if let u = wv.url, u.scheme?.hasPrefix("http") == true {
            // la séance finit avec la veille : la messagerie est l'adresse gardée
            if let r = account.feedRule, account.feed != .open, r.isFeed(u) { account.lastURL = r.messages } else { account.lastURL = u.absoluteString }
            onAccountChange?()
        }
        teardown(wv)
        webView = nil
        onFeedPath = false
        canGoBack = false; canGoForward = false; isLoading = false; progress = 0; failed = nil; expectingErrorPage = false
        onStructure?()
        FeedCenter.shared.sessionGone(id)
    }

    private func teardown(_ wv: WKWebView) {
        kvo.removeAll()
        wv.stopLoading()
        wv.navigationDelegate = nil
        wv.uiDelegate = nil
        wv.configuration.userContentController.removeAllScriptMessageHandlers()
        wv.configuration.userContentController.removeAllScriptMessageHandlers(from: Browser.world)
        wv.configuration.userContentController.removeAllUserScripts()
        wv.removeFromSuperview()
        popups.forEach { $0.close() }
        popups = []
    }

    private func observe(_ wv: WKWebView) {
        kvo = [
            wv.observe(\.title) { [weak self] w, _ in MainActor.assumeIsolated { self?.titleChanged(w.title ?? "") } },
            wv.observe(\.url) { [weak self] w, _ in MainActor.assumeIsolated { self?.urlChanged(w.url) } },
            wv.observe(\.canGoBack) { [weak self] w, _ in MainActor.assumeIsolated { self?.canGoBack = w.canGoBack } },
            wv.observe(\.canGoForward) { [weak self] w, _ in MainActor.assumeIsolated { self?.canGoForward = w.canGoForward } },
            wv.observe(\.isLoading) { [weak self] w, _ in MainActor.assumeIsolated { self?.isLoading = w.isLoading } },
            wv.observe(\.estimatedProgress) { [weak self] w, _ in MainActor.assumeIsolated { self?.progress = w.estimatedProgress } },
        ]
    }

    // MARK: actions

    func reload() {
        if account.isApp { launchApp() } else if webView == nil { wake() } else { webView?.reload() }
    }
    func stop() { webView?.stopLoading() }
    func back() { webView?.goBack() }
    func forward() { webView?.goForward() }
    func setZoom(_ z: CGFloat) { zoom = min(3, max(0.5, z)); webView?.pageZoom = zoom }

    /// Efface cookies et données du compte (déconnexion) ; la vue est recréée au besoin.
    func eraseData() async {
        guard !account.isApp else { return }
        hibernate()
        try? await WKWebsiteDataStore.remove(forIdentifier: account.id)
        account.lastURL = nil
        onAccountChange?()
    }

    // MARK: titre, non lus, adresse

    private func titleChanged(_ t: String) {
        title = t
        let n = Self.unreadCount(in: t, key: account.key)
        if n != unread {
            // « lu » : le compteur du service passe de plus de 0 à 0 (pas pendant un chargement, où le titre se vide un instant)
            let read = unread > 0 && n == 0 && !isLoading
            unread = n; onUnread?()
            if read { PeopleStore.shared.unreadCleared(id) }
        }
    }

    private func urlChanged(_ u: URL?) {
        guard let u else { return }
        host = u.host ?? host
        let feedPage = account.feedRule?.isFeed(u) == true
        if feedPage != onFeedPath { onFeedPath = feedPage; FeedCenter.shared.evaluate() }
        // changement interne de page vers le fil, hors séance : on revient en arrière (ou à la messagerie) et on le dit
        if feedPage, feedBlocked, bounceAllowed() {
            Browser.debug("fil bloqué (page) : \(u.absoluteString)")
            if let wv = webView, let r = account.feedRule {
                if wv.canGoBack, let back = wv.backForwardList.backItem?.url, !r.isFeed(back) { wv.goBack() } else { wv.load(URLRequest(url: r.messagesURL)) }
            }
            announceBlocked()
            return
        }
        if u.scheme?.hasPrefix("http") == true, account.lastURL != u.absoluteString { account.lastURL = u.absoluteString; onAccountChange?() }
    }

    // MARK: fil d'actualité (étape 2)

    /// Le fil est fermé à ce compte : en fermé toujours ; en minuté hors séance (pendant la séance et sous le voile, rien n'est bloqué).
    private var feedBlocked: Bool {
        switch account.feed {
        case .closed: return true
        case .timed: return FeedCenter.shared.session?.accountID != id && FeedCenter.shared.veil != id
        default: return false
        }
    }

    /// Une page qui renvoie sans cesse vers le fil (connexion) n'est plus bloquée : trois retours en six secondes au plus.
    private func bounceAllowed() -> Bool {
        let now = Date()
        bounces = bounces.filter { now.timeIntervalSince($0) < 6 }
        guard bounces.count < 3 else { return false }
        bounces.append(now)
        return true
    }

    /// La bulle F2 (minuté) ou le bandeau (fermé), seulement si le compte est celui qu'on regarde.
    private func announceBlocked() {
        guard AppModel.shared.selectedID == id else { return }
        if account.feed == .closed { FeedBubbles.shared.show(.closed(id)) } else { FeedCenter.shared.requestOpen(id) }
    }

    func loadMessages() {
        guard !DemoMode.enabled, let wv = webView, let r = account.feedRule else { return }
        Browser.debug("messagerie chargée")
        wv.load(URLRequest(url: r.messagesURL))
    }

    /// Charge le fil, sauf s'il est déjà affiché.
    func openFeed() {
        guard !DemoMode.enabled, let wv = webView, let r = account.feedRule else { return }
        if wv.url.map(r.isFeed) != true { Browser.debug("fil chargé"); wv.load(URLRequest(url: r.feedURL)) }
    }

    /// Voile du temps écoulé : vidéos et sons en pause, et ils le restent tant que le voile est là.
    func suspendMedia(_ on: Bool) {
        guard let wv = webView else { return }
        if on { wv.pauseAllMediaPlayback {} }
        wv.setAllMediaPlaybackSuspended(on) {}
    }

    /// Le réglage du fil a changé : hors mode libre, on quitte le fil.
    func feedModeChanged() {
        guard let wv = webView, let r = account.feedRule, account.feed != .open, let u = wv.url, r.isFeed(u) else { return }
        loadMessages()
    }

    /// Rejoue le clic de la notification d'origine (étape 3) ; sans objet à rejouer, un lien interne au compte est chargé, sinon rien :
    /// le service est simplement ouvert.
    func replayClick(noteID: Int?, link: String?) {
        guard let wv = webView else { return }
        let fallback = { [weak self, weak wv] in
            guard let self, let wv, let link, let u = URL(string: link, relativeTo: wv.url)?.absoluteURL,
                  u.scheme?.hasPrefix("http") == true, self.account.isInternal(u) else { return }
            wv.load(URLRequest(url: u))
        }
        guard let noteID else { fallback(); return }
        wv.evaluateJavaScript(Browser.replayScript(noteID)) { result, _ in
            Task { @MainActor in
                let ok = (result as? Bool) == true
                Browser.debug("clic rejoué : \(ok)")
                if !ok { fallback() }
            }
        }
    }

    static func unreadCount(in title: String, key: String) -> Int {
        let t = title.trimmingCharacters(in: .whitespaces)
        var patterns = [#"^\((\d{1,5})\)"#, #"^\[(\d{1,5})\]"#]
        if key == "gl" || key == "ol" { patterns.append(#"\((\d{1,5})\)"#) }
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p), let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
               let r = Range(m.range(at: 1), in: t), let n = Int(t[r]) { return n }
        }
        return 0
    }

    // MARK: pont page → appli

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let d = message.body as? [String: Any], let t = d["t"] as? String else { return }
        switch t {
        case "notify":
            let title = d["title"] as? String ?? "", body = d["body"] as? String ?? ""
            // la liste des personnes d'abord (elle ne dépend ni de « Ne pas déranger » ni des réglages de bannières), puis le calme décide
            // ce que devient la notification : bannière, bannière d'un proche, liste seule, ou gardée pour le prochain résumé
            let tag = d["tag"] as? String ?? ""
            let person = PeopleStore.shared.ingest(account: account, title: title, body: body, icon: d["icon"] as? String, noteID: (d["id"] as? NSNumber)?.intValue,
                                                   link: (d["link"] as? String).flatMap { $0.isEmpty ? nil : $0 })
            let decision = Calm.decide(account: account, person: person)
            PeopleStore.shared.settle(person: person, account: account, decision: decision, title: title, body: body)
            switch decision {
            case .banner: Notifier.post(from: self, title: title, body: body, tag: tag)
            case .bannerClose: if let person { Notifier.postClose(from: self, person: person, body: body, tag: tag) }
            case .listOnly, .hold: break
            }
        case "icon":
            if let id = (d["id"] as? NSNumber)?.intValue, let data = d["data"] as? String { PeopleStore.shared.iconArrived(accountID: self.id, noteID: id, dataURL: data) }
        case "perm":
            if !account.wantsNotifications { account.wantsNotifications = true; onAccountChange?() }
            Notifier.prepare()
        default: break
        }
    }

    // MARK: navigation

    func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if action.shouldPerformDownload { decisionHandler(.download); return }
        let scheme = url.scheme?.lowercased() ?? ""
        if !["http", "https", "about", "blob", "data", "file", "javascript"].contains(scheme) {
            NSWorkspace.shared.open(url); decisionHandler(.cancel); return
        }
        // un lien cliqué vers un autre site s'ouvre dans le navigateur ; les redirections de connexion restent ici
        if action.navigationType == .linkActivated, action.targetFrame?.isMainFrame ?? true, scheme.hasPrefix("http"), !account.isInternal(url) {
            NSWorkspace.shared.open(url); decisionHandler(.cancel); return
        }
        // navigation complète vers le fil, hors séance : annulée (la page reste sur les messages) et la bulle s'ouvre
        if action.targetFrame?.isMainFrame ?? true, scheme.hasPrefix("http"), account.feedRule?.isFeed(url) == true, feedBlocked, bounceAllowed() {
            Browser.debug("fil bloqué (navigation) : \(url.absoluteString)")
            decisionHandler(.cancel)
            let userLink = action.navigationType == .linkActivated
            DispatchQueue.main.async { [self] in
                // rien d'affiché, ou redirection (connexion) : on charge la messagerie ; un clic sur un lien reste sur la page
                if !userLink || wv.url?.scheme?.hasPrefix("http") != true { loadMessages() }
                announceBlocked()
            }
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ wv: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }

    func webView(_ wv: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = DownloadHandler.shared }
    func webView(_ wv: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = DownloadHandler.shared }

    func webView(_ wv: WKWebView, didCommit navigation: WKNavigation!) {
        guard wv === webView else { return }
        if expectingErrorPage { expectingErrorPage = false } else if failed != nil { failed = nil }
    }

    func webView(_ wv: WKWebView, didFinish navigation: WKNavigation!) {
        guard wv === webView, !iconTried, icon == nil, account.def?.colors.isEmpty == false || account.key == "custom" else { return }
        iconTried = true
        IconCache.fetch(from: wv, key: iconKey) { [weak self] img in self?.icon = img }
    }

    func webView(_ wv: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { loadFailed(wv, error) }
    func webView(_ wv: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { loadFailed(wv, error) }

    /// Codes d'erreur qui disent « pas de réseau » (et non « ce site ne répond pas »).
    private static let offlineCodes: Set<Int> = [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff]

    /// Page d'erreur (C6) : la tuile estompée avec une pastille « hors connexion », le titre, le texte, « Réessayer » et le détail.
    private func loadFailed(_ wv: WKWebView, _ error: Error) {
        let ns = error as NSError
        guard wv === webView, ns.code != NSURLErrorCancelled, ns.code != 102 else { return }
        let target = (ns.userInfo[NSURLErrorFailingURLStringErrorKey] as? String) ?? account.startURL.absoluteString
        let offline = Self.offlineCodes.contains(ns.code)
        failed = Failure(offline: offline, target: URL(string: target) ?? account.startURL)
        expectingErrorPage = true
        let esc = { (s: String) in s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;") }
        let brand = { (s: String) in esc(s).replacingOccurrences(of: "SOCiALS", with: "SOC<span class=\"i\">i</span>ALS") }
        let hex = ServiceTile.hexColors(def: account.def, name: account.displayName)
        let bg = hex.count == 1 ? hex[0] : "linear-gradient(45deg, \(hex.joined(separator: ", ")))"
        let glyphColor = account.def?.darkGlyph == true ? "rgba(0,0,0,.8)" : "#fff"
        let glyph = esc(ServiceTile.glyph(def: account.def, name: account.displayName))
        let wifi = offline ? """
        <span class="badge"><svg viewBox="0 0 16 16" width="18" height="18" fill="none" stroke="var(--orange)" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M2 6.5a9 9 0 0112 0M4.2 8.8a6 6 0 017.6 0M6.4 11a3 3 0 013.2 0"/><path d="M2.5 2.5l11 11"/></svg></span>
        """ : ""
        let detail = L.t("err.detail", offline ? L.t("err.offline.short") : ns.localizedDescription, ns.code)
        let html = """
        <!doctype html><meta charset="utf-8"><meta name="color-scheme" content="light dark">
        <style>
        :root{--bg:#fff;--text:#1d1d1f;--text2:rgba(60,60,67,.70);--text3:rgba(60,60,67,.46);--accent:#007aff;--orange:#c46a00;--brand:#5b4be0}
        @media (prefers-color-scheme: dark){:root{--bg:#1c1c1f;--text:#f5f5f7;--text2:rgba(235,235,245,.66);--text3:rgba(235,235,245,.40);--accent:#0a84ff;--orange:#ff9f0a;--brand:#8b7bff}}
        html,body{height:100%;margin:0}
        body{background:var(--bg);color:var(--text);font:13px -apple-system,BlinkMacSystemFont,"SF Pro Text",sans-serif;-webkit-font-smoothing:antialiased;
          display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;box-sizing:border-box;padding:0 60px;cursor:default}
        .t{position:relative;width:56px;height:56px}
        .tile{width:56px;height:56px;border-radius:27%;display:flex;align-items:center;justify-content:center;color:\(glyphColor);font-size:24px;font-weight:800;opacity:.45;background:\(bg)}
        .badge{position:absolute;right:-8px;bottom:-6px;width:26px;height:26px;border-radius:50%;background:var(--bg);display:flex;align-items:center;justify-content:center}
        h1{font-size:18px;font-weight:700;letter-spacing:-.01em;margin:18px 0 0}
        p{color:var(--text2);font-size:13px;line-height:1.45;margin:6px 0 0;max-width:460px}
        .i{color:var(--brand)}
        a.btn{margin-top:20px;display:inline-flex;align-items:center;height:32px;padding:0 18px;border-radius:999px;background:var(--accent);color:#fff;text-decoration:none;font-weight:500;font-size:12.5px}
        a.btn:active{opacity:.85}
        .d{color:var(--text3);font-size:11.5px;margin-top:14px}
        </style>
        <div class="t"><div class="tile">\(glyph)</div>\(wifi)</div>
        <h1>\(esc(L.t("err.title", account.displayName)))</h1>
        <p>\(brand(L.t(offline ? "err.offline.text" : "err.text")))</p>
        <a class="btn" href="\(esc(target))">\(esc(L.t("err.retry")))</a>
        <div class="d">\(esc(detail))</div>
        """
        wv.loadHTMLString(html, baseURL: URL(string: target))
    }

    func webViewWebContentProcessDidTerminate(_ wv: WKWebView) { wv.reload() }

    // MARK: fenêtres, boîtes de dialogue, caméra

    func webView(_ wv: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        let url = action.request.url
        if let url, url.scheme?.hasPrefix("http") == true, !account.isInternal(url), action.navigationType == .linkActivated {
            NSWorkspace.shared.open(url); return nil
        }
        let isAuth = url?.host.map { Catalog.authHosts.contains($0) } ?? false
        if windowFeatures.width != nil || windowFeatures.height != nil || url == nil || url?.scheme == "about" || isAuth {
            return openPopup(configuration, windowFeatures)
        }
        if let url {
            if account.isInternal(url) { wv.load(URLRequest(url: url)) } else { NSWorkspace.shared.open(url) }
        }
        return nil
    }

    private func openPopup(_ configuration: WKWebViewConfiguration, _ f: WKWindowFeatures) -> WKWebView {
        let w = max(360, min(900, f.width?.doubleValue ?? 520)), h = max(420, min(900, f.height?.doubleValue ?? 680))
        let pv = WKWebView(frame: NSRect(x: 0, y: 0, width: w, height: h), configuration: configuration)
        pv.customUserAgent = Browser.userAgent
        pv.uiDelegate = self
        pv.navigationDelegate = self
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: w, height: h), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false
        win.contentView = pv
        win.title = account.displayName
        win.updaterCenter()
        win.makeKeyAndOrderFront(nil)
        popups.append(win)
        return pv
    }

    func webViewDidClose(_ wv: WKWebView) {
        if let win = popups.first(where: { $0.contentView === wv }) { win.close(); popups.removeAll { $0 === win } }
    }

    func webView(_ wv: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(UserDefaults.standard.bool(forKey: "allowMedia") ? .grant : .deny)
    }

    func webView(_ wv: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = message; a.addButton(withTitle: L.t("common.ok"))
        a.runCenteredOnAppWindow(); completionHandler()
    }

    func webView(_ wv: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = message; a.addButton(withTitle: L.t("common.ok")); a.addButton(withTitle: L.t("common.cancel"))
        completionHandler(a.runCenteredOnAppWindow() == .alertFirstButtonReturn)
    }

    func webView(_ wv: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let a = NSAlert(); a.messageText = prompt; a.addButton(withTitle: L.t("common.ok")); a.addButton(withTitle: L.t("common.cancel"))
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24)); f.stringValue = defaultText ?? ""
        a.accessoryView = f
        completionHandler(a.runCenteredOnAppWindow() == .alertFirstButtonReturn ? f.stringValue : nil)
    }

    func webView(_ wv: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let p = NSOpenPanel()
        p.allowsMultipleSelection = parameters.allowsMultipleSelection
        p.canChooseDirectories = parameters.allowsDirectories
        let done: (NSApplication.ModalResponse) -> Void = { completionHandler($0 == .OK ? p.urls : nil) }
        if let w = wv.window { p.beginSheetModal(for: w, completionHandler: done) } else { done(p.runModal()) }
    }
}
