(() => {
    "use strict";
    const settings = __HF_CONFIG__;
    const platform = "__HF_PLATFORM__";
    const platformHosts = {
        instagram: ["instagram.com", "www.instagram.com"],
        youtube: ["youtube.com", "www.youtube.com", "m.youtube.com"],
        snapchat: ["snapchat.com", "www.snapchat.com", "web.snapchat.com"]
    };
    const hosts = platformHosts[platform];
    if (!hosts || window.top !== window || !hosts.includes(location.hostname)) return;
    if (window.__horsFluxInstalled) return;
    window.__horsFluxInstalled = true;
    let previousRoute = "";
    let pendingFrame = false;

    // Navigation is sometimes a plain div rather than a nav/role=navigation region.
    // Hide discovery links by their exact route, without hiding a shared clip permalink in a DM.
    const instagramEntries = ["/reel", "/reel/", "/reels", "/reels/"].flatMap(path =>
        ["", "https://instagram.com", "https://www.instagram.com", "//instagram.com", "//www.instagram.com"]
            .flatMap(origin => [
                `a[href="${origin}${path}"]`,
                `a[href^="${origin}${path}?"]`,
                `a[href^="${origin}${path}#"]`
            ])
    ).join(",\n");
    const instagramCSS = `
        ${instagramEntries},
        nav a[href^="/reels"], [role="navigation"] a[href^="/reels"],
        [role="tablist"] a[href^="/reels"] { display: none !important; }
    `;
    const youtubeCSS = `
        ytm-reel-shelf-renderer, ytm-shorts-lockup-view-model,
        ytm-video-with-context-renderer:has(a[href^="/shorts/"]),
        ytd-video-renderer:has(a[href^="/shorts/"]),
        ytd-reel-shelf-renderer, ytd-rich-section-renderer:has(ytd-reel-shelf-renderer),
        ytm-rich-section-renderer:has(ytm-reel-shelf-renderer),
        ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model),
        grid-shelf-view-model:has(ytm-shorts-lockup-view-model),
        ytm-pivot-bar-item-renderer[tab-identifier="FEshorts"],
        ytm-pivot-bar-item-renderer[tab-identifier="shorts"],
        ytm-pivot-bar-item-renderer:has(a[href^="/shorts"]),
        /* Mobile WebKit variant observed 2026-11-23: a div tab without href or tab-identifier. */
        ytm-pivot-bar-item-renderer:has(.pivot-shorts),
        ytm-bottom-navigation-item-renderer[data-tab-identifier="FEshorts"],
        ytm-bottom-navigation-item-renderer[data-tab-identifier="shorts"],
        ytd-guide-entry-renderer:has(a[href^="/shorts"]),
        ytd-mini-guide-entry-renderer:has(a[href^="/shorts"])
        { display: none !important; }
        html[data-horsflux-home="true"] ytm-rich-item-renderer,
        html[data-horsflux-home="true"] ytm-rich-section-renderer,
        html[data-horsflux-home="true"] ytd-rich-grid-renderer
        { display: none !important; }
    `;

    // Original route-based rules; authenticated Snapchat DOM variants are not yet verified.
    // Bare entry links may live outside a semantic nav. Keep message permalinks visible;
    // the route guards below refuse their discovery viewer instead of removing message content.
    const snapchatSurfaces = ["spotlight", "stories", "discover", "lenses", "map", "maps"];
    const snapchatNavigation = ':is(nav, header, aside, [role="navigation"], [role="tablist"])';
    const snapchatEntries = platform === "snapchat" ? snapchatSurfaces.flatMap(surface =>
        [`/${surface}`, `/web/${surface}`].flatMap(path =>
            ["", "https://snapchat.com", "https://www.snapchat.com", "https://web.snapchat.com",
             "//snapchat.com", "//www.snapchat.com", "//web.snapchat.com"].flatMap(origin =>
                [path, path + "/"].flatMap(route => [
                    `a[href="${origin}${route}"]`,
                    `a[href^="${origin}${route}?"]`,
                    `a[href^="${origin}${route}#"]`,
                    `${snapchatNavigation} a[href^="${origin}${path}/"]`
                ])
            )
        )
    ).join(",\n") : "";
    const snapchatTabs = ["Spotlight", "Stories", "Discover", "Découvrir", "Lenses", "Map", "Carte"]
        .map(label => `${snapchatNavigation} :is(button, [role="tab"])[aria-label="${label}"]`).join(",\n");
    const snapchatCSS = `${snapchatEntries}, ${snapchatTabs} { display: none !important; }`;
    const stylesByPlatform = { instagram: instagramCSS, youtube: youtubeCSS, snapchat: snapchatCSS };

    function isAuthentication() {
        return /^\/(accounts|challenge|two_factor|oauth|signin|ServiceLogin)(\/|$)/.test(location.pathname)
            || (platform === "snapchat" && /^\/(?:web\/)?(?:accounts|challenge|two_factor|oauth|signin|ServiceLogin|login|signup|auth)(\/|$)/.test(location.pathname));
    }

    function guardViewer(message, destination) {
        if (!document.body || document.getElementById("horsflux-blocked")) return;
        const screen = document.createElement("section");
        screen.id = "horsflux-blocked";
        screen.setAttribute("role", "alert");
        screen.style.cssText = "position:fixed;inset:0;z-index:2147483647;box-sizing:border-box;overflow:auto;color-scheme:light dark;background:Canvas;color:CanvasText;display:flex;flex-direction:column;justify-content:center;align-items:center;padding:28px;font:18px system-ui;text-align:center";
        const title = document.createElement("p");
        title.textContent = message;
        const link = document.createElement("a");
        link.href = destination;
        link.textContent = "Revenir au réseau";
        link.style.cssText = "color:inherit;padding:16px;text-decoration:underline";
        screen.append(title, link);
        document.body.append(screen);
        document.querySelectorAll("video").forEach(video => video.pause());
    }

    function apply() {
        pendingFrame = false;
        if (!document.documentElement) return;
        if (isAuthentication()) {
            document.getElementById("horsflux-styles")?.remove();
            document.getElementById("horsflux-blocked")?.remove();
            return;
        }
        if (!document.getElementById("horsflux-styles")) {
            const style = document.createElement("style");
            style.id = "horsflux-styles";
            style.textContent = stylesByPlatform[platform];
            document.documentElement.append(style);
        }
        document.documentElement.dataset.horsfluxHome =
            String(platform === "youtube" && settings.hideYouTubeHome && location.pathname === "/");
        const path = location.pathname;
        if (platform === "instagram") {
            if (settings.hideInstagramFeed && path === "/") {
                location.replace("/direct/inbox/");
                return;
            }
        } else if (platform === "snapchat") {
            const components = path.split("/").filter(Boolean);
            const surface = components[0] === "web" ? components[1] : components[0];
            if (snapchatSurfaces.includes(surface)) {
                guardViewer("Snapchat est limité aux conversations dans cette version.", "https://www.snapchat.com/web/");
            } else if (!["web", "chat"].includes(components[0])) {
                location.replace("https://www.snapchat.com/web/");
            } else {
                document.getElementById("horsflux-blocked")?.remove();
            }
        } else if (platform === "youtube" && /^\/shorts(\/|$)/.test(path)) {
            guardViewer("Les Shorts sont désactivés dans Hors Flux.", "/");
        } else {
            document.getElementById("horsflux-blocked")?.remove();
        }
    }

    function schedule() {
        if (pendingFrame) return;
        pendingFrame = true;
        requestAnimationFrame(apply);
    }
    for (const name of ["pushState", "replaceState"]) {
        const original = history[name];
        history[name] = function (...args) {
            const result = original.apply(this, args);
            schedule();
            return result;
        };
    }
    addEventListener("popstate", schedule);
    addEventListener("horsflux:route", schedule);
    document.addEventListener("DOMContentLoaded", schedule, { once: true });
    // Cheap URL comparison also covers navigation implemented outside history.
    let timer = null;
    function watchRoutes() {
        if (timer !== null) return;
        timer = setInterval(() => {
            if (previousRoute !== location.href) {
                previousRoute = location.href;
                schedule();
            }
        }, 350);
        schedule();
    }
    addEventListener("pagehide", () => {
        clearInterval(timer);
        timer = null;
    });
    addEventListener("pageshow", watchRoutes);
    if (platform === "youtube") {
        document.addEventListener("click", event => {
            const anchor = event.target instanceof Element ? event.target.closest("a[href]") : null;
            if (!anchor) return;
            let url;
            try { url = new URL(anchor.getAttribute("href"), location.href); } catch { return; }
            if (url.protocol !== "https:" || !hosts.includes(url.hostname) || !/^\/shorts(\/|$)/.test(url.pathname)) return;
            event.preventDefault();
            event.stopImmediatePropagation();
            guardViewer("Les Shorts sont désactivés dans Hors Flux.", location.href);
        }, true);
    }
    document.addEventListener("DOMContentLoaded", () => {
        const viewport = document.querySelector('meta[name="viewport"]');
        if (!viewport) {
            const mobileViewport = document.createElement("meta");
            mobileViewport.name = "viewport";
            mobileViewport.content = "width=device-width, initial-scale=1.0";
            document.head?.append(mobileViewport);
        } else if (platform === "instagram" && !isAuthentication()) {
            const values = viewport.content.split(",").map(value => value.trim());
            if (!values.some(value => /^width\s*=\s*device-width$/i.test(value))) {
                const otherValues = values.filter(value => value && !/^(width|initial-scale)\s*=/i.test(value));
                viewport.content = ["width=device-width", "initial-scale=1.0", ...otherValues].join(", ");
            }
        }
    }, { once: true });
    watchRoutes();
    apply();
})();
