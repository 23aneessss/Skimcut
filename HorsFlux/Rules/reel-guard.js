(() => {
    "use strict";
    if (window.top !== window || !["instagram.com", "www.instagram.com"].includes(location.hostname)) return;
    if (window.__hfSingleReel) return;
    window.__hfSingleReel = true;
    // This file runs in WKContentWorld.defaultClient. The website cannot access the
    // selection getter or our message handler. Only trusted clicks can create an intent.
    const hosts = ["instagram.com", "www.instagram.com"];
    let selected = null;
    let pending = null;
    let blocked = false;
    let firstVideo = null;
    let firstMediaSource = "";
    let ready = false;
    let entered = false;
    let previousURL = location.href;
    let framePending = false;
    let touch = null;
    let wheelDistance = 0;
    let lastWheelTime = 0;
    let refreshGeneration = 0;
    let timer = null;

    function reelID(value) {
        try {
            const url = new URL(value, location.href);
            if (url.protocol !== "https:" || !hosts.includes(url.hostname) || url.username || url.password || (url.port && url.port !== "443")) return null;
            return url.pathname.match(/^\/(?:reel|reels|tv)\/([A-Za-z0-9_-]{1,128})\/?$/)?.[1] || null;
        } catch { return null; }
    }
    function viewerRoute() { return /^\/(?:reel|reels|tv)(\/|$)/.test(location.pathname); }
    function authentication() { return /^\/(accounts|challenge|two_factor|oauth)(\/|$)/.test(location.pathname); }
    function active() { return !authentication() && (viewerRoute() || entered); }
    function state(value) {
        if (document.documentElement) document.documentElement.dataset.horsfluxReel = value;
    }
    Object.defineProperty(window, "__hfReelIntent", { get: () => pending?.id || null });

    async function native(kind, extra = {}) {
        const handler = window.webkit?.messageHandlers?.horsFluxReel;
        if (!handler) return null;
        try { return await handler.postMessage({ kind, ...extra }); } catch { return null; }
    }
    function pauseAll() { document.querySelectorAll("video").forEach(video => video.pause()); }
    function clear() {
        selected = null;
        pending = null;
        blocked = false;
        entered = false;
        firstVideo = null;
        firstMediaSource = "";
        touch = null;
        wheelDistance = 0;
        document.getElementById("horsflux-single-reel-block")?.remove();
        state("idle");
    }
    function block() {
        if (!document.body) return;
        if (blocked) { pauseAll(); return; }
        blocked = true;
        pending = null;
        state("blocked");
        pauseAll();
        if (document.body && !document.getElementById("horsflux-single-reel-block")) {
            const screen = document.createElement("section");
            screen.id = "horsflux-single-reel-block";
            screen.setAttribute("role", "alert");
            screen.setAttribute("aria-live", "assertive");
            screen.style.cssText = "position:fixed;inset:0;z-index:2147483647;box-sizing:border-box;display:grid;place-content:center;gap:16px;padding:max(24px,env(safe-area-inset-top)) 24px;color-scheme:light dark;background:Canvas;color:CanvasText;font:1.1rem system-ui;text-align:center";
            const title = document.createElement("h2");
            title.textContent = "Un seul Reel à la fois";
            const text = document.createElement("p");
            text.textContent = "Retour à la page où tu avais choisi ce Reel…";
            const back = document.createElement("button");
            back.textContent = "Revenir maintenant";
            back.style.cssText = "min-height:44px;padding:12px 20px;font:inherit";
            back.addEventListener("click", event => {
                event.preventDefault();
                event.stopPropagation();
                native("return");
            });
            screen.append(title, text, back);
            document.body.append(screen);
        }
        // Swift owns the trusted origin/back-forward item and returns after 1.2 seconds.
        // No page-supplied URL can trigger an arbitrary native navigation.
        native("block");
    }
    async function refresh() {
        const generation = ++refreshGeneration;
        const reply = await native("ready");
        if (generation !== refreshGeneration) return;
        // At document start WebKit may not yet have a committed security origin.
        // Wait for DOMContentLoaded/pageshow rather than rejecting the first chosen clip.
        ready = !!reply || !window.webkit?.messageHandlers?.horsFluxReel;
        if (!ready) return;
        if (reply?.blocked) { block(); return; }
        if (reply?.id) selected = reply.id;
        else if (!pending) {
            selected = null;
            if (!viewerRoute()) clear();
        }
        check();
    }
    function visible(video) {
        const r = video.getBoundingClientRect();
        if (r.width < 100 || r.height < 100) return false;
        const overlap = Math.max(0, Math.min(r.right, innerWidth) - Math.max(0, r.left)) *
                        Math.max(0, Math.min(r.bottom, innerHeight) - Math.max(0, r.top));
        return overlap / (r.width * r.height) > 0.55;
    }
    function videoIdentity(video) {
        // Read only link identities in the media card, not captions/messages or site state.
        let card = video.parentElement;
        for (let depth = 0; card && depth < 7; depth++, card = card.parentElement) {
            if (card.querySelectorAll("video").length > 1) break;
            const ids = new Set([...card.querySelectorAll("a[href]")].map(a => reelID(a.getAttribute("href"))).filter(Boolean));
            if (ids.size === 1) return [...ids][0];
            if (card.matches("article")) break;
        }
        return null;
    }
    function inspectVideo(video, playing = false) {
        if (!active()) return;
        if (blocked) { video.pause(); return; }
        if (!visible(video)) { if (playing) video.pause(); return; }
        const id = videoIdentity(video);
        if (id && id !== selected) { video.pause(); block(); return; }
        const source = video.currentSrc || video.getAttribute("src") || "";
        if (!firstVideo) { firstVideo = video; firstMediaSource = source; return; }
        if (firstVideo !== video) {
            if (!firstVideo.isConnected && id === selected) { firstVideo = video; firstMediaSource = source; }
            else { video.pause(); block(); }
        } else if (source) {
            if (firstMediaSource && source !== firstMediaSource && id !== selected) { video.pause(); block(); }
            else firstMediaSource = source;
        }
    }
    function check() {
        framePending = false;
        if (!document.documentElement || !document.body) return;
        if (authentication()) {
            document.getElementById("horsflux-single-reel-block")?.remove();
            state("idle");
            return;
        }
        if (location.href !== previousURL) {
            previousURL = location.href;
            native("route");
            if (!viewerRoute()) { clear(); return; }
        }
        if (viewerRoute()) {
            if (!ready) { pauseAll(); state("pending"); return; }
            const id = reelID(location.href);
            if (pending && pending.id === id && !selected) {
                pauseAll();
                state("pending");
                return;
            }
            if (!id || !selected || id !== selected) { block(); return; }
            if (!entered) { entered = true; native("enter"); }
            if (!blocked) state("active");
        }
        if (active()) {
            if (blocked) { pauseAll(); return; }
            [...document.querySelectorAll("video")].slice(0, 12).forEach(video => inspectVideo(video));
        }
    }
    function schedule() {
        if (framePending) return;
        framePending = true;
        requestAnimationFrame(check);
    }
    function targetElement(target) { return target instanceof Element ? target : target?.parentElement; }
    function editable(target) {
        return !!targetElement(target)?.closest('input, textarea, select, [contenteditable="true"], [role="textbox"]');
    }
    function nestedScroll(target) {
        // Let a real comments/caption scroller consume its gesture. Never exempt a
        // scroll-snap Reel track or a container that includes the video viewer.
        let element = targetElement(target);
        for (let depth = 0; element && depth < 12; depth++, element = element.parentElement) {
            if (element === document.body || element === document.documentElement) break;
            if (element.matches('[role="dialog"]') && !element.querySelector("video")) return true;
            const style = getComputedStyle(element);
            if (/(auto|scroll)/.test(style.overflowY) && element.scrollHeight > element.clientHeight + 8 &&
                !/(^|\s)y(\s|$)/.test(style.scrollSnapType) && !element.querySelector("video")) return true;
        }
        return editable(target);
    }
    function stop(event) { event.preventDefault(); event.stopImmediatePropagation(); }

    document.addEventListener("click", event => {
        const target = targetElement(event.target);
        if (target?.closest("#horsflux-single-reel-block")) return;
        const anchor = target?.closest("a[href]");
        const id = anchor ? reelID(anchor.getAttribute("href")) : null;
        if (id) {
            if (active() || selected) {
                if (id !== selected || blocked) { stop(event); block(); }
                return;
            }
            if (!event.isTrusted) return;
            pending = { id };
            const intent = pending;
            native("select", { id }).then(reply => {
                if (pending !== intent) return;
                if (reply?.id === id) { selected = id; pending = null; check(); }
                else { pending = null; block(); }
            });
            setTimeout(() => {
                if (pending === intent) { pending = null; block(); }
            }, 1500);
        } else if (active() && !nestedScroll(target)) {
            const button = target?.closest('button, [role="button"]');
            const label = button?.getAttribute("aria-label") || "";
            if (/^(?:next|previous|suivant|précédent)(?:\s+(?:reel|video|vidéo))?$/i.test(label)) {
                stop(event); block();
            }
        }
    }, true);

    document.addEventListener("touchstart", event => {
        if (!active() || blocked || event.touches.length !== 1) { touch = null; return; }
        const p = event.touches[0];
        touch = { x: p.clientX, y: p.clientY, exempt: nestedScroll(event.target) };
    }, { capture: true, passive: true });
    document.addEventListener("touchmove", event => {
        if (!active() || !touch || touch.exempt || event.touches.length !== 1) return;
        const p = event.touches[0];
        const dx = Math.abs(p.clientX - touch.x), dy = Math.abs(p.clientY - touch.y);
        if (dy > 12 && dy > dx * 1.3) {
            stop(event);
            if (dy >= 52) block();
        }
    }, { capture: true, passive: false });
    document.addEventListener("touchend", () => { touch = null; }, true);
    document.addEventListener("touchcancel", () => { touch = null; }, true);
    document.addEventListener("wheel", event => {
        if (!active() || blocked || nestedScroll(event.target) || Math.abs(event.deltaX) > Math.abs(event.deltaY)) return;
        if (Math.abs(event.deltaY) < 1) return;
        stop(event);
        const now = performance.now();
        if (now - lastWheelTime > 350) wheelDistance = 0;
        lastWheelTime = now;
        wheelDistance += Math.abs(event.deltaY) * (event.deltaMode === 1 ? 16 : event.deltaMode === 2 ? innerHeight : 1);
        if (wheelDistance >= 80) block();
    }, { capture: true, passive: false });
    document.addEventListener("keydown", event => {
        if (active() && !blocked && !nestedScroll(event.target) &&
            ["ArrowDown", "ArrowUp", "PageDown", "PageUp", "Home", "End", " "].includes(event.key)) {
            stop(event); block();
        }
    }, true);
    document.addEventListener("play", event => {
        if (event.target instanceof HTMLVideoElement) inspectVideo(event.target, true);
    }, true);
    const observer = new MutationObserver(() => { if (active() || pending) schedule(); });
    observer.observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ["href", "src"] });
    addEventListener("horsflux:route", schedule);
    addEventListener("popstate", schedule);
    document.addEventListener("DOMContentLoaded", refresh, { once: true });
    function start() {
        if (timer === null) timer = setInterval(() => {
            if (previousURL !== location.href) schedule();
        }, 200);
        refresh();
    }
    addEventListener("pagehide", () => { clearInterval(timer); timer = null; refreshGeneration++; });
    addEventListener("pageshow", start);
    start();
})();
