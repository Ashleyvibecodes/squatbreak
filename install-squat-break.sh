#!/bin/bash
# Squat Break: covers your Mac's screen when you've been sitting too long, until you've done your squats.
# Recommended: 15 squats every 30 minutes. Choose your own in the app's menu.
# Install:   bash install-squat-break.sh
# Remove:    bash install-squat-break.sh uninstall
set -euo pipefail

APP="$HOME/Applications/Squat Break.app"
AGENT="$HOME/Library/LaunchAgents/local.squatbreak.plist"

if [ "$(uname)" != "Darwin" ]; then
  echo "This installer only works on a Mac."
  exit 1
fi

if [ "${1:-}" = "uninstall" ]; then
  pkill -x SquatBreak || true
  rm -rf "$APP"
  rm -f "$AGENT"
  defaults delete local.squatbreak >/dev/null 2>&1 || true
  echo "Squat Break is removed."
  exit 0
fi

if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Your Mac needs Apple's free Command Line Tools first."
  echo "Click Install in the window that opens, wait until it finishes, then run this again."
  xcode-select --install || true
  exit 1
fi

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

cat > "$BUILD/squat.html" <<'HTML_END'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Squat Break</title>
<style>
  * { box-sizing: border-box; margin: 0; }
  html, body { height: 100%; overflow: hidden; }
  body {
    background: #12372a; color: #fbf3e0;
    font-family: -apple-system, "Helvetica Neue", sans-serif;
    display: grid; grid-template-columns: 1fr 1fr; align-items: center;
    gap: 4vw; padding: 5vh 7vw;
    user-select: none; -webkit-user-select: none; cursor: default;
  }
  svg { width: 100%; height: 80vh; }
  .body { stroke: #ffb84d; stroke-width: 20; stroke-linecap: round; stroke-linejoin: round; fill: none; }
  .head { fill: #ffb84d; }
  .floor { stroke: #3d6b58; stroke-width: 6; stroke-linecap: round; }
  h1 { font-size: clamp(40px, 6vw, 112px); line-height: 1.02; letter-spacing: -.03em; font-weight: 800; }
  p { font-size: clamp(18px, 1.7vw, 30px); line-height: 1.45; margin-top: 2.5vh; color: #cfe0d3; }
  button { font: inherit; cursor: pointer; border: 0; border-radius: 16px; }
  #start {
    display: block; margin-top: 5vh; padding: .7em 1.3em;
    font-size: clamp(22px, 2vw, 36px); font-weight: 700; background: #ffb84d; color: #12372a;
  }
  #start:hover { background: #ffc971; }
  #snooze {
    margin-top: 3vh; padding: .5em 0; background: none; color: #cfe0d3;
    font-size: clamp(15px, 1.1vw, 20px); text-decoration: underline; text-underline-offset: 4px;
  }
  button:focus-visible { outline: 4px solid #fbf3e0; outline-offset: 4px; }
  #count { font-size: min(34vw, 62vh); line-height: .9; font-weight: 800; letter-spacing: -.05em; font-variant-numeric: tabular-nums; }
  #cue { font-size: clamp(28px, 3.4vw, 64px); font-weight: 700; color: #ffb84d; margin-top: 2vh; }
  [hidden] { display: none !important; }
</style>
</head>
<body>
  <svg viewBox="0 0 500 620" aria-hidden="true">
    <line class="floor" x1="70" y1="580" x2="430" y2="580"/>
    <polyline class="body" id="leg"/>
    <polyline class="body" id="torso"/>
    <polyline class="body" id="arm"/>
    <circle class="head" id="head" r="38"/>
  </svg>
  <main>
    <section id="intro">
      <h1>Stand up.<br><span id="total"></span> squats.</h1>
      <p><span id="why"></span> This takes <span id="takes"></span>.</p>
      <button id="start">I'm standing, start</button>
      <button id="snooze">Not now, ask me again in 5 minutes</button>
    </section>
    <section id="work" hidden>
      <div id="count"></div>
      <div id="cue"></div>
    </section>
  </main>
<script>
  const settings = window.SQUAT || { reps: 15, minutes: 30, canSnooze: true };
  const REP = 3, READY = 3;            // seconds per squat, seconds to get ready
  const $ = id => document.getElementById(id);
  const send = msg => {
    if (window.webkit && webkit.messageHandlers && webkit.messageHandlers.squat)
      webkit.messageHandlers.squat.postMessage(msg);
    else document.title = msg;
  };
  $('total').textContent = settings.reps;
  $('why').textContent = settings.minutes > 0
    ? `You've been sitting for ${settings.minutes} minutes.` : 'A good moment to move.';
  const secs = settings.reps * REP + READY + 2;
  $('takes').textContent = secs <= 50 ? `about ${Math.round(secs / 10) * 10} seconds`
    : secs < 80 ? 'about a minute' : secs < 105 ? 'about a minute and a half' : 'about two minutes';
  $('snooze').hidden = !settings.canSnooze;

  // Side view. depth 0 = standing, 1 = bottom of the squat.
  function pose(depth) {
    const mix = (a, b) => a + (b - a) * depth;
    const ankle = [235, 568], hip = [mix(235, 152), mix(338, 462)], L = 118;
    const dx = hip[0] - ankle[0], dy = hip[1] - ankle[1], d = Math.hypot(dx, dy);
    const h = Math.sqrt(Math.max(0, L * L - d * d / 4));
    const knee = [(hip[0] + ankle[0]) / 2 - dy / d * h, (hip[1] + ankle[1]) / 2 + dx / d * h];
    const lean = mix(0.02, 0.62), T = 170;
    const at = r => [hip[0] + Math.sin(lean) * r, hip[1] - Math.cos(lean) * r];
    const shoulder = at(T), head = at(T + 62);
    const swing = mix(0.1, 1.5);       // arms hang when standing, reach forward when low
    const hand = [shoulder[0] + Math.sin(swing) * 150, shoulder[1] + Math.cos(swing) * 150];
    const pts = (...p) => p.map(q => q.map(n => n.toFixed(1)).join(',')).join(' ');
    $('leg').setAttribute('points', pts(hip, knee, ankle, [285, 568]));
    $('torso').setAttribute('points', pts(hip, shoulder));
    $('arm').setAttribute('points', pts(shoulder, hand));
    $('head').setAttribute('cx', head[0]); $('head').setAttribute('cy', head[1]);
  }
  pose(0);

  let audio;
  function beep(freq, len = 0.12) {
    if (!audio) return;
    const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime;
    o.frequency.value = freq;
    g.gain.setValueAtTime(0.15, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + len);
    o.connect(g).connect(audio.destination);
    o.start(t); o.stop(t + len);
  }

  function show(count, cue) {
    if ($('count').textContent !== String(count)) $('count').textContent = count;
    if ($('cue').textContent !== cue) $('cue').textContent = cue;
  }

  $('start').onclick = () => {
    try { audio = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) {}
    $('intro').hidden = true; $('work').hidden = false;
    let elapsed = 0, last = performance.now(), lastReady = null, done = 0;
    requestAnimationFrame(function frame(now) {
      elapsed += Math.min(0.25, Math.max(0, (now - last) / 1000)); last = now;
      if (elapsed < READY) {
        const left = Math.ceil(READY - elapsed);
        if (left !== lastReady) { lastReady = left; beep(440); }
        show(left, 'Get ready');
      } else {
        const t = elapsed - READY, finished = Math.min(settings.reps, Math.floor(t / REP));
        if (finished > done) { done = finished; beep(done === settings.reps ? 990 : 660, done === settings.reps ? 0.5 : 0.12); }
        if (done >= settings.reps) {
          pose(0); show(done, 'Done. Nice work.');
          setTimeout(() => send('done'), 1800);
          return;
        }
        const phase = (t % REP) / REP;
        pose((1 - Math.cos(phase * 2 * Math.PI)) / 2);
        show(done + 1, phase < 0.5 ? 'Down' : 'Up');
      }
      requestAnimationFrame(frame);
    });
  };
  $('snooze').onclick = () => send('snooze');
</script>
</body>
</html>
HTML_END

cat > "$BUILD/main.swift" <<'SWIFT_END'
import AppKit
import WebKit
import IOKit.pwr_mgt

// 15 squats every 30 minutes is what Gillen et al. tested (J Appl Physiol, 2021).
let recommendedMinutes = 30
let recommendedSquats = 15
let minuteChoices = [10, 15, 20, 30, 45, 60, 90]
let squatChoices = [5, 10, 15, 20, 25, 30, 40]
let awaySeconds: Double = 5 * 60     // this long without touching the Mac counts as a break
let snoozeSeconds: Double = 5 * 60

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { return true }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    // Your choices are kept between restarts.
    var sitMinutes: Int {
        let saved = UserDefaults.standard.integer(forKey: "sitMinutes")
        return minuteChoices.contains(saved) ? saved : recommendedMinutes
    }
    var squatCount: Int {
        let saved = UserDefaults.standard.integer(forKey: "squatCount")
        return squatChoices.contains(saved) ? saved : recommendedSquats
    }
    var sitLimit: Double { return Double(sitMinutes) * 60 }
    var minuteItems: [NSMenuItem] = []
    var squatItems: [NSMenuItem] = []
    var recommendedItem: NSMenuItem!
    var statusItem: NSStatusItem!
    var pauseItem: NSMenuItem!
    var timer: Timer?
    var activity: NSObjectProtocol?
    var lastTick = Date()
    var satFor: Double = 0
    var pausedUntil: Date?
    var snoozeUsed = false
    var panels: [NSPanel] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        let nowItem = NSMenuItem(title: "Do squats now", action: #selector(squatsNow), keyEquivalent: "")
        nowItem.target = self
        menu.addItem(nowItem)
        pauseItem = NSMenuItem(title: "Pause for 1 hour", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)
        menu.addItem(NSMenuItem.separator())
        minuteItems = addChoices(to: menu, title: "Remind me after", unit: "minutes", choices: minuteChoices,
                                 recommended: recommendedMinutes, action: #selector(chooseMinutes(_:)))
        squatItems = addChoices(to: menu, title: "Number of squats", unit: "squats", choices: squatChoices,
                                recommended: recommendedSquats, action: #selector(chooseSquats(_:)))
        recommendedItem = NSMenuItem(title: "Use recommended (\(recommendedSquats) squats every \(recommendedMinutes) minutes)",
                                     action: #selector(useRecommended), keyEquivalent: "")
        recommendedItem.target = self
        menu.addItem(recommendedItem)
        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit Squat Break", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)
        statusItem.menu = menu

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        // Keeps macOS from slowing the timer down in the background. The Mac can still sleep.
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                         reason: "Counting sitting time")
        let t = Timer(timeInterval: 5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
        updateChecks()
        updateTitle()
    }

    func addChoices(to menu: NSMenu, title: String, unit: String, choices: [Int],
                    recommended: Int, action: Selector) -> [NSMenuItem] {
        let submenu = NSMenu()
        var items: [NSMenuItem] = []
        for choice in choices {
            let suffix = choice == recommended ? " (recommended)" : ""
            let item = NSMenuItem(title: "\(choice) \(unit)\(suffix)", action: action, keyEquivalent: "")
            item.target = self
            item.tag = choice
            submenu.addItem(item)
            items.append(item)
        }
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        parent.submenu = submenu
        menu.addItem(parent)
        return items
    }

    // MARK: Timing

    @objc func tick() {
        let now = Date()
        let gap = now.timeIntervalSince(lastTick)
        lastTick = now

        if !panels.isEmpty {
            if let main = panels.first, !main.isKeyWindow { main.makeKeyAndOrderFront(nil) }
            return
        }
        if let until = pausedUntil {
            if now < until { return }
            pausedUntil = nil
            satFor = 0
        }
        // A long gap between ticks means the Mac was asleep.
        if gap >= awaySeconds || isAway() {
            satFor = 0
            snoozeUsed = false
        } else {
            satFor += max(0, gap)
        }
        if satFor >= sitLimit { showOverlay() }
        updateTitle()
    }

    func isAway() -> Bool {
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState,
                                                           eventType: CGEventType(rawValue: ~0)!)
        return idle >= awaySeconds && !videoIsPlaying()
    }

    // Video players and calls keep the display awake. You are probably still sitting then.
    func videoIsPlaying() -> Bool {
        var status: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
              let dict = status?.takeRetainedValue() as NSDictionary? else { return false }
        let level = dict["PreventUserIdleDisplaySleep"] as? NSNumber
        return (level?.intValue ?? 0) > 0
    }

    func updateTitle() {
        let left = max(0, Int(ceil((sitLimit - satFor) / 60)))
        statusItem.button?.title = pausedUntil == nil ? "🏋️ \(left)m" : "🏋️ paused"
        pauseItem.title = pausedUntil == nil ? "Pause for 1 hour" : "Resume"
    }

    // MARK: Menu

    @objc func squatsNow() { showOverlay() }

    @objc func togglePause() {
        pausedUntil = pausedUntil == nil ? Date().addingTimeInterval(3600) : nil
        satFor = 0
        updateTitle()
    }

    @objc func chooseMinutes(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.tag, forKey: "sitMinutes")
        settingsChanged()
    }

    @objc func chooseSquats(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.tag, forKey: "squatCount")
        updateChecks()
    }

    @objc func useRecommended() {
        UserDefaults.standard.set(recommendedMinutes, forKey: "sitMinutes")
        UserDefaults.standard.set(recommendedSquats, forKey: "squatCount")
        settingsChanged()
    }

    // A new time frame starts counting from zero, so the screen never pops up right after you choose.
    func settingsChanged() {
        satFor = 0
        snoozeUsed = false
        updateChecks()
        updateTitle()
    }

    func updateChecks() {
        for item in minuteItems { item.state = item.tag == sitMinutes ? .on : .off }
        for item in squatItems { item.state = item.tag == squatCount ? .on : .off }
        let isRecommended = sitMinutes == recommendedMinutes && squatCount == recommendedSquats
        recommendedItem.state = isRecommended ? .on : .off
    }

    @objc func quit() { NSApp.terminate(nil) }

    // MARK: Full screen

    @objc func screensChanged() {
        if panels.isEmpty { return }
        closeOverlay()
        showOverlay()
    }

    func showOverlay() {
        if !panels.isEmpty { return }
        // The first screen is the one with the menu bar. It gets the squats, the others go plain green.
        for (index, screen) in NSScreen.screens.enumerated() {
            let panel = OverlayPanel(contentRect: screen.frame,
                                     styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.backgroundColor = NSColor(srgbRed: 0x12 / 255.0, green: 0x37 / 255.0, blue: 0x2a / 255.0, alpha: 1)
            if index == 0 { panel.contentView = makeWebView(size: screen.frame.size) }
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        panels.first?.makeKeyAndOrderFront(nil)
    }

    func makeWebView(size: NSSize) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "squat")
        let settings = "window.SQUAT = { reps: \(squatCount), minutes: \(satFor >= sitLimit ? sitMinutes : 0), canSnooze: \(!snoozeUsed) };"
        config.userContentController.addUserScript(
            WKUserScript(source: settings, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let web = WKWebView(frame: NSRect(origin: .zero, size: size), configuration: config)
        web.navigationDelegate = self
        if let url = Bundle.main.url(forResource: "squat", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func closeOverlay() {
        for panel in panels {
            if let web = panel.contentView as? WKWebView {
                web.configuration.userContentController.removeScriptMessageHandler(forName: "squat")
            }
            panel.orderOut(nil)
        }
        panels.removeAll()
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let text = message.body as? String else { return }
        if text == "done" {
            satFor = 0
            snoozeUsed = false
        } else if text == "snooze" {
            satFor = max(0, sitLimit - snoozeSeconds)
            snoozeUsed = true
        } else {
            return
        }
        closeOverlay()
        lastTick = Date()
        updateTitle()
    }

    // Never leave a blank screen you can't get out of.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        satFor = 0
        closeOverlay()
        updateTitle()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
SWIFT_END

echo "Building Squat Break..."
NEW="$BUILD/Squat Break.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
cp "$BUILD/squat.html" "$NEW/Contents/Resources/squat.html"
cat > "$NEW/Contents/Info.plist" <<'PLIST_END'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Squat Break</string>
  <key>CFBundleIdentifier</key><string>local.squatbreak</string>
  <key>CFBundleExecutable</key><string>SquatBreak</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST_END
xcrun swiftc -swift-version 5 -O "$BUILD/main.swift" -o "$NEW/Contents/MacOS/SquatBreak"
codesign --force --sign - "$NEW"

pkill -x SquatBreak || true
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$APP"
cp -R "$NEW" "$APP"

# Start automatically when you log in.
cat > "$AGENT" <<AGENT_END
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.squatbreak</string>
  <key>ProgramArguments</key>
  <array><string>/usr/bin/open</string><string>$APP</string></array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
AGENT_END

sleep 1
open "$APP"
echo "Done. Look for the weightlifter at the top right of your screen."
echo "Click it and choose 'Do squats now' to try it."
