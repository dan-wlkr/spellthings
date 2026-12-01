import Foundation

/// JavaScript added to the page so the native shell can follow along. It
/// - reports whether the colour under the status bar is light or dark, so the clock stays readable
/// - exposes `__st.canBack()` / `__st.back()`, which press the screen's own Close or Back button
/// - sends haptics alongside the app's sound effects (taps, right answers, misses)
/// Messages arrive at `window.webkit.messageHandlers.native`.
enum NativeBridge {
    static let handlerName = "native"

    static let script = #"""
    (function () {
      if (window.__st) return;
      var post = function (m) { try { webkit.messageHandlers.native.postMessage(m); } catch (e) {} };

      /* ---- status bar colour ---- */
      function parse(c) {
        var m = /rgba?\(([^)]+)\)/.exec(c || '');
        if (!m) return null;
        var p = m[1].split(/[\s,\/]+/).filter(Boolean).map(parseFloat);
        return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 };
      }
      function colourUnderStatusBar() {
        var r = 0, g = 0, b = 0, a = 0;
        var els = document.elementsFromPoint(innerWidth / 2, 8);
        for (var i = 0; i < els.length && a < 0.98; i++) {
          var c = parse(getComputedStyle(els[i]).backgroundColor);
          if (!c || !c.a) continue;
          var k = (1 - a) * c.a;
          r += c.r * k; g += c.g * k; b += c.b * k; a += k;
        }
        var rest = 1 - a; // whatever is left shows the page background (near white)
        return [r + 250 * rest, g + 251 * rest, b + 254 * rest];
      }
      function luminance(rgb) {
        var l = rgb.map(function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2];
      }
      var lastStyle = '', queued = false;
      function check() {
        queued = false;
        var style = luminance(colourUnderStatusBar()) > 0.4 ? 'dark' : 'light';
        if (style !== lastStyle) { lastStyle = style; post({ type: 'statusBar', style: style }); }
      }
      function schedule() { if (!queued) { queued = true; requestAnimationFrame(check); } }
      new MutationObserver(schedule).observe(document.documentElement,
        { subtree: true, childList: true, attributes: true, attributeFilter: ['class', 'style', 'hidden'] });
      ['scroll', 'resize', 'animationend', 'transitionend'].forEach(function (e) {
        addEventListener(e, schedule, { capture: true, passive: true });
      });
      setInterval(schedule, 1000);
      schedule();

      /* ---- swipe back ---- */
      function shown(el) {
        if (!el || el.disabled || el.closest('[hidden]')) return false;
        var r = el.getBoundingClientRect();
        if (!r.width || !r.height) return false;
        var cs = getComputedStyle(el);
        return cs.visibility !== 'hidden' && cs.pointerEvents !== 'none';
      }
      function backTarget() {
        // A question dialog cancels first, then an open sheet steps back or closes, then the screen's own back button.
        var ask = [].slice.call(document.querySelectorAll('.askwrap:not(.out) [data-a="0"]')).filter(shown);
        if (ask.length) return ask[ask.length - 1];
        var step = document.querySelector('#kback'); // a step inside a sheet goes back one step
        if (shown(step)) return step;
        var close = [].slice.call(document.querySelectorAll('.icon-btn[data-close]')).filter(shown);
        if (!close.length) close = [].slice.call(document.querySelectorAll('[data-close]')).filter(shown);
        if (close.length) return close[close.length - 1];
        var ids = ['#tnewx', '#sback', '#back', '#x'];
        for (var i = 0; i < ids.length; i++) {
          var el = document.querySelector(ids[i]);
          if (shown(el)) return el;
        }
        return null;
      }
      window.__st = {
        canBack: function () { return !!backTarget(); },
        back: function () { var t = backTarget(); if (!t) return false; t.click(); return true; }
      };

      /* ---- haptics, alongside the sound effects (index.html calls this) ---- */
      var kinds = { soft: 'light', key: 'light', flip: 'selection', win: 'success', done: 'success', miss: 'error' };
      window.nativeHaptic = function (sound) { post({ type: 'haptic', kind: kinds[sound] || 'light' }); };
    })();
    """#
}
