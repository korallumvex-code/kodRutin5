import UIKit
import WebKit
import UserNotifications
import CoreLocation

/// index.html'i gösteren WKWebView + sayfanin "window.Android" diye bekledigi koprunun iOS karsiligi.
/// - schedule: sayfanin verdigi alarm listesini yerel bildirim olarak kurar (en yakin 60 tanesi)
/// - perms:    bildirim izni ister
/// - persist:  sayfanin verilerini UserDefaults'a yedekler (WKWebView localStorage'i silerse geri yuklenir)
/// - geo:      konumu CoreLocation ile alir
final class ViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate,
                            UNUserNotificationCenterDelegate, CLLocationManagerDelegate {

    private var web: WKWebView!
    private let locationManager = CLLocationManager()
    private var pendingGeo: [Int] = []
    private let storeKey = "kodrutin.store"
    private var store: [String: String] = [:]
    private let baseURL = URL(string: "https://kodrutin.app/")!

    override var preferredStatusBarStyle: UIStatusBarStyle { return .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.133, green: 0.204, blue: 0.290, alpha: 1)

        store = (UserDefaults.standard.dictionary(forKey: storeKey) as? [String: String]) ?? [:]

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

        locationManager.delegate = self

        let controller = WKUserContentController()
        controller.add(self, name: "native")
        controller.addUserScript(WKUserScript(source: bootstrapScript(),
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true))
        let config = WKWebViewConfiguration()
        config.userContentController = controller

        web = WKWebView(frame: view.bounds, configuration: config)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = view.backgroundColor
        web.scrollView.backgroundColor = view.backgroundColor
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(web)

        loadPage()
    }

    private func loadPage() {
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html"),
              var html = try? String(contentsOf: url, encoding: .utf8) else {
            web.loadHTMLString("<h3 style='font-family:-apple-system;color:#fff'>index.html bulunamadi</h3>", baseURL: nil)
            return
        }
        // Gercek bir sunucu olmadigi icin ikon baglantilarini kaldir.
        html = html.replacingOccurrences(of: "<link rel=\"icon\" href=\"icon-192.png\">", with: "")
        html = html.replacingOccurrences(of: "<link rel=\"apple-touch-icon\" href=\"icon-192.png\">", with: "")
        web.loadHTMLString(html, baseURL: baseURL)
    }

    /// Sayfa yuklenmeden once calisir: window.Android kopru nesnesi, konum koprusu ve yedek veriler.
    private func bootstrapScript() -> String {
        var nsJSON = "{}"
        if let data = try? JSONSerialization.data(withJSONObject: store, options: []),
           let str = String(data: data, encoding: .utf8) {
            nsJSON = str
        }
        return """
        (function(){
          window.IOS = true;
          window.__NS = \(nsJSON);
          var post = function(n, p){
            try { window.webkit.messageHandlers.native.postMessage({n: n, p: p}); } catch(e) {}
          };
          window.Android = {
            schedule: function(j){ post('schedule', j); },
            requestPerms: function(){ post('perms', null); },
            persist: function(k, v){ post('persist', [k, v]); }
          };
          var cbs = {}, gid = 0;
          window.__geoDone = function(id, lat, lon, err){
            var c = cbs[id]; if(!c) return; delete cbs[id];
            if(err){ if(c.e) c.e({code: 1, message: String(err)}); }
            else if(c.s){ c.s({coords: {latitude: lat, longitude: lon, accuracy: 1000}}); }
          };
          try {
            Object.defineProperty(navigator, 'geolocation', { configurable: true, value: {
              getCurrentPosition: function(s, e){ var id = ++gid; cbs[id] = {s: s, e: e}; post('geo', id); },
              watchPosition: function(){ return 0; },
              clearWatch: function(){}
            }});
          } catch(e) {}
          document.addEventListener('DOMContentLoaded', function(){
            var st = document.createElement('style');
            st.textContent = 'input,select,textarea{font-size:16px !important}';
            document.head.appendChild(st);
          });
        })();
        """
    }

    // MARK: - JS -> Swift

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let name = body["n"] as? String else { return }
        let payload = body["p"]
        switch name {
        case "schedule":
            if let json = payload as? String { scheduleNotifications(json) }
        case "perms":
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        case "persist":
            if let pair = payload as? [String], pair.count == 2 {
                store[pair[0]] = pair[1]
                UserDefaults.standard.set(store, forKey: storeKey)
            }
        case "geo":
            if let id = (payload as? NSNumber)?.intValue { requestLocation(id) }
        default:
            break
        }
    }

    // MARK: - Bildirimler

    private func scheduleNotifications(_ json: String) {
        guard let data = json.data(using: .utf8),
              let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return }
        let nowMs = Date().timeIntervalSince1970 * 1000
        var upcoming: [(t: Double, id: String, title: String, body: String)] = []
        for item in list {
            guard let t = (item["t"] as? NSNumber)?.doubleValue, t > nowMs + 1000 else { continue }
            let id = (item["id"] as? String) ?? UUID().uuidString
            let title = (item["title"] as? String) ?? "Kod Rutin"
            let body = (item["body"] as? String) ?? ""
            upcoming.append((t: t, id: id, title: title, body: body))
        }
        upcoming.sort { $0.t < $1.t }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        // iOS ayni anda en fazla 64 bekleyen yerel bildirime izin verir.
        for entry in upcoming.prefix(60) {
            let content = UNMutableNotificationContent()
            content.title = entry.title
            content.body = entry.body
            content.sound = UNNotificationSound.default
            let interval = max(1.0, (entry.t - nowMs) / 1000.0)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(identifier: entry.id + "@" + String(Int64(entry.t)),
                                                content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    // MARK: - Konum

    private func requestLocation(_ id: Int) {
        pendingGeo.append(id)
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        default:
            finishGeo(lat: 0, lon: 0, error: "denied")
        }
    }

    private func finishGeo(lat: Double, lon: Double, error: String?) {
        let ids = pendingGeo
        pendingGeo.removeAll()
        for id in ids {
            let js: String
            if let error = error {
                js = "window.__geoDone(\(id), 0, 0, '\(error)')"
            } else {
                js = "window.__geoDone(\(id), \(lat), \(lon), null)"
            }
            web.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard !pendingGeo.isEmpty else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finishGeo(lat: 0, lon: 0, error: "denied")
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        finishGeo(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude, error: nil)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finishGeo(lat: 0, lon: 0, error: "failed")
    }

    // MARK: - Sayfa icindeki alert / confirm (WKWebView bunlari kendisi gostermez)

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "İptal", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    // MARK: - Dis baglantilar Safari'de acilsin

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}
