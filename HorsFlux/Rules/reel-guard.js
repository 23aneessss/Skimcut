(() => {
    "use strict";
    if (window.top !== window || !["instagram.com", "www.instagram.com"].includes(location.hostname) || window.__hfSingleReel) return;
    window.__hfSingleReel = true;
    const hosts = ["instagram.com", "www.instagram.com"];
    let selected = null, pending = null, deferred = null, blocked = false, ready = false, entered = false;
    let firstVideo = null, firstMediaSource = "", modal = null, viewerTrack = null;
    let previousURL = location.href, originHref = null, exitRequested = false;
    let framePending = false, refreshGeneration = 0, timer = null;
    let touch = null, tap = null, pointerTap = null, wheelDistance = 0, lastWheelTime = 0;
    let cards = [], cardsDirty = true, opaque = false, trackStart = 0;
    let trackLock = null;
    const intersections = new IntersectionObserver(() => schedule(), {threshold:[0,0.35,0.55,0.75,1]});

    function parseID(value, families) {
        try {
            const url = new URL(value, location.href);
            if (url.protocol !== "https:" || !hosts.includes(url.hostname) || url.username || url.password || (url.port && url.port !== "443")) return null;
            const parts = url.pathname.split('/').filter(Boolean);
            if(parts.length===3 && /^[A-Za-z0-9_.]{1,30}$/.test(parts[0]) && families.includes(parts[1]))parts.shift();
            return parts.length === 2 && families.includes(parts[0]) && /^[A-Za-z0-9_-]{1,128}$/.test(parts[1]) ? parts[1] : null;
        } catch { return null; }
    }
    const reelID = value => parseID(value,["reel","reels","tv"]);
    const postID = value => parseID(value,["p"]);
    const contentID = value => reelID(value) || postID(value);
    const authentication = () => /^\/(accounts|challenge|two_factor|oauth)(\/|$)/.test(location.pathname);
    const viewerRoute = () => /^\/(?:[A-Za-z0-9_.]{1,30}\/)?(?:reel|reels|tv)(\/|$)/.test(location.pathname) || (!!(selected || pending || entered) && !!postID(location.href));
    const active = () => !authentication() && (!!selected || !!pending || viewerRoute() || entered);
    const verticalSnap = style => /^(y|block|both)\b/.test(style.scrollSnapType) && /^(scroll|auto)$/.test(style.overflowY);
    const targetElement = target => target instanceof Element ? target : target?.parentElement;
    const editable = target => !!targetElement(target)?.closest('input,textarea,select,[contenteditable="true"],[role="textbox"]');
    function state(value) { if (document.documentElement) document.documentElement.dataset.horsfluxReel = value; }
    Object.defineProperty(window,"__hfReelIntent",{get:()=>pending?.id || null});
    async function native(kind,extra={}) {
        try { return await window.webkit?.messageHandlers?.horsFluxReel?.postMessage({kind,...extra}); }
        catch { return null; }
    }
    function pauseAll() { document.querySelectorAll("video").forEach(video=>video.pause()); }
    function clear() {
        releaseTrack();
        selected = pending = deferred = firstVideo = modal = viewerTrack = null;
        originHref = null; entered = blocked = exitRequested = opaque = false; trackStart = 0; firstMediaSource = "";
        touch = tap = pointerTap = null; wheelDistance = 0; cards = []; cardsDirty = true;
        intersections.disconnect();
        document.getElementById("horsflux-single-reel-block")?.remove(); state("idle");
    }
    function leave() { native("leave"); clear(); }
    function block() {
        if (!document.body) return;
        if (blocked) { pauseAll(); return; }
        blocked = true; pending = deferred = null; state("blocked"); pauseAll();
        if (!document.getElementById("horsflux-single-reel-block")) {
            const screen=document.createElement("section"); screen.id="horsflux-single-reel-block";
            screen.setAttribute("role","alert"); screen.setAttribute("aria-live","assertive");
            screen.style.cssText="position:fixed;inset:0;z-index:2147483647;box-sizing:border-box;display:grid;place-content:center;gap:16px;padding:24px;color-scheme:light dark;background:Canvas;color:CanvasText;font:1.1rem system-ui;text-align:center";
            const title=document.createElement("h2"); title.textContent="Un seul Reel à la fois";
            const back=document.createElement("button"); back.textContent="Revenir maintenant";
            back.style.cssText="min-height:44px;padding:12px 20px;font:inherit";
            back.addEventListener("click",event=>{event.preventDefault();event.stopPropagation();native("return")});
            screen.append(title,back); document.body.append(screen);
        }
        native("block");
    }

    // Exempt only a positively identified comments/editor region. A generic dialog,
    // overlay or scrollable div can itself be Instagram's Reel track or portal UI.
    function commentsRegion(target) {
        if (editable(target)) return true;
        let element=targetElement(target);
        for (let depth=0;element && depth<14;element=element.parentElement,depth++) {
            if (element===document.body || element===document.documentElement) break;
            const label=element.getAttribute("aria-label") || "";
            if (/\b(comments?|commentaires?|replies|réponses)\b/i.test(label)) return true;
            if (/^(comments|comment-thread|comment-dialog|replies)$/.test(element.id)) return true;
            if (element.matches('[role="dialog"],[role="region"]')) {
                const labelled=element.getAttribute("aria-labelledby");
                const heading=labelled ? document.getElementById(labelled) : element.querySelector('h1,h2,h3,[role="heading"]');
                if (/^(comments?|commentaires?|replies|réponses)(?:\s|$)/i.test(heading?.textContent?.trim() || "")) return true;
            }
        }
        return false;
    }
    Object.defineProperty(window,"__hfReelGestureContext",{value:(x,y)=>{
        const target=document.elementFromPoint(x,y);
        return {active:active(),exempt:commentsRegion(target)};
    }});

    function rectVisible(element) {
        const original=element.getBoundingClientRect();
        let left=Math.max(0,original.left),right=Math.min(innerWidth,original.right);
        let top=Math.max(0,original.top),bottom=Math.min(innerHeight,original.bottom);
        let parent=element.parentElement;
        for(let depth=0;parent && depth<14;depth++,parent=parent.parentElement) {
            if(parent===document.body || parent===document.documentElement) break;
            const style=getComputedStyle(parent),rect=parent.getBoundingClientRect();
            if(/(auto|scroll|hidden|clip)/.test(style.overflowY)){top=Math.max(top,rect.top);bottom=Math.min(bottom,rect.bottom)}
            if(/(auto|scroll|hidden|clip)/.test(style.overflowX)){left=Math.max(left,rect.left);right=Math.min(right,rect.right)}
        }
        const area=Math.max(0,right-left)*Math.max(0,bottom-top);
        const full=Math.min(original.width,innerWidth)*Math.min(original.height,innerHeight);
        return {area,ratio:full>0?area/full:0,width:original.width,height:original.height};
    }
    const visible=video=>{const r=rectVisible(video);return r.width>=100 && r.height>=100 && r.ratio>0.55};
    function idsIn(element) {
        return new Set([...element.querySelectorAll('a[href]')].slice(0,100).map(a=>contentID(a.getAttribute("href"))).filter(Boolean));
    }
    // Instagram can keep /direct/... and reuse a single video across snapped
    // cards. Recognize the vertical player by its layout, not its DOM depth.
    function readerTrack(video, selectedClip) {
        if (/^\/stories(?:\/|$)/.test(location.pathname) || commentsRegion(video)) return null;
        let parent = video.parentElement;
        for (let depth=0; parent && depth<24; depth++,parent=parent.parentElement) {
            if (parent===document.body || parent===document.documentElement) break;
            const style = getComputedStyle(parent);
            if (!verticalSnap(style)) continue;
            const rect = parent.getBoundingClientRect();
            if (rect.height < innerHeight * 0.55 || rect.width < innerWidth * 0.65 ||
                rectVisible(parent).ratio <= 0.55 || parent.scrollHeight <= parent.clientHeight + 52) continue;
            if (selectedClip || parent.querySelectorAll('video').length > 1) return parent;
        }
        return null;
    }
    function currentReader(selectedClip = false) {
        for (const video of [...document.querySelectorAll('video')].slice(0,40)) {
            if (!visible(video)) continue;
            const track = readerTrack(video, selectedClip);
            if (track) return {track, video};
        }
        return null;
    }
    function releaseTrack() {
        trackLock?.remove();
        trackLock = null;
        viewerTrack?.removeAttribute('data-horsflux-reel-track');
    }
    function pinTrack(track) {
        releaseTrack();
        viewerTrack = track;
        trackStart = track.scrollTop;
        if (firstVideo && !track.contains(firstVideo) && track.querySelector('video')) {
            firstVideo = null;
            firstMediaSource = "";
        }
        track.setAttribute('data-horsflux-reel-track', '');
        trackLock = document.createElement('style');
        trackLock.textContent = `
            [data-horsflux-reel-track] {
                overflow-y: hidden !important;
                overscroll-behavior-y: contain;
                max-block-size: 100dvh !important;
            }
            [data-horsflux-reel-track],
            [data-horsflux-reel-track] > *,
            [data-horsflux-reel-track] :is(div, article, section):has(video),
            [data-horsflux-reel-track] video {
                min-inline-size: 0 !important;
                max-inline-size: 100% !important;
                box-sizing: border-box;
            }
        `;
        document.head.append(trackLock);
    }
    function videoIdentity(video) {
        let card=video.parentElement;
        for(let depth=0;card && depth<18;depth++,card=card.parentElement) {
            if(card.querySelectorAll('video').length>1) break;
            const ids=idsIn(card); if(ids.size===1) return [...ids][0];
            if(card.matches('article')) break;
        }
        return null;
    }
    function rebuildCards() {
        cardsDirty=false; intersections.disconnect(); const found=new Map();
        for(const anchor of [...document.querySelectorAll('a[href]')].slice(0,160)) {
            const id=contentID(anchor.getAttribute('href')); if(!id || commentsRegion(anchor)) continue;
            let element=anchor,chosen=null;
            for(let depth=0;element && depth<9;element=element.parentElement,depth++) {
                if(element===document.body || element===document.documentElement) break;
                const ids=idsIn(element); if(ids.size>1) break;
                const rect=element.getBoundingClientRect();
                if(rect.height>=Math.min(180,innerHeight*0.45) && rect.width>=innerWidth*0.45) chosen=element;
                if(element.matches('article') && chosen) break;
            }
            if(chosen) found.set(chosen,id);
        }
        cards=[...found].map(([element,id])=>({element,id}));
        const first=cards.find(card=>card.id===selected);
        if(first && (!viewerTrack || !viewerTrack.isConnected)) {
            let parent=first.element.parentElement;
            for(let depth=0;parent && depth<7;depth++,parent=parent.parentElement) {
                if(parent===document.body) break;
                const style=getComputedStyle(parent);
                if (verticalSnap(style)) {
                    pinTrack(parent);
                    break;
                }
                if (/(auto|scroll)/.test(style.overflowY) && idsIn(parent).size > 1) {
                    viewerTrack = parent;
                    break;
                }
            }
        }
        for(const card of cards) intersections.observe(card.element);
    }
    function inspectActiveCard() {
        if(!selected || blocked) return;
        if (trackLock && viewerTrack?.isConnected && Math.abs(viewerTrack.scrollTop - trackStart) >= 52) {
            block();
            return;
        }
        if (opaque) return;
        if(cardsDirty) rebuildCards();
        const considered=cards.filter(card=>card.element.isConnected && (!viewerTrack?.isConnected || viewerTrack.contains(card.element)));
        const scores=considered.map(card=>({...card,...rectVisible(card.element)}));
        const original=Math.max(0,...scores.filter(card=>card.id===selected).map(card=>card.area));
        const next=scores.find(card=>card.id!==selected && card.ratio>0.55 && card.area>original*1.1);
        if(next) block();
    }
    function inspectVideo(video,playing=false) {
        if(!active()) return;
        if(blocked){video.pause();return}
        const allowed=selected || pending?.id;
        if(!allowed || (!ready && !pending)){video.pause();return}
        if (trackLock && viewerTrack?.isConnected && !viewerTrack.contains(video) && viewerTrack.querySelector('video')) return;
        if(modal?.isConnected && !modal.contains(video)){video.pause();return}
        if(!visible(video)){if(playing)video.pause();return}
        const id=videoIdentity(video);
        if(!opaque && id && id!==allowed){video.pause();block();return}
        const source=video.currentSrc || video.getAttribute('src') || '';
        if(!firstVideo){firstVideo=video;firstMediaSource=source;return}
        if(firstVideo!==video){
            if(!firstVideo.isConnected && id===selected){firstVideo=video;firstMediaSource=source}
            else{video.pause();block()}
        } else if(source){
            if(firstMediaSource && source!==firstMediaSource && id!==selected){video.pause();block()}
            else firstMediaSource=source;
        }
    }

    function entryContext(target) {
        const anchor=target?.closest('a[href]');
        if(anchor){
            const reel=reelID(anchor.getAttribute('href')); if(reel)return{id:reel,kind:'reel'};
            const post=postID(anchor.getAttribute('href'));
            if(post){
                const badge=anchor.querySelector('[aria-label="Reel"],[aria-label="Reels"],[aria-label="Clip"],[aria-label="Clips"],[data-media-type="reel"]');
                return{id:post,kind:badge?'reel':'post'};
            }
        }
        let card=target;
        for(let depth=0;card && depth<12;depth++,card=card.parentElement){
            if(card===document.body || card===document.documentElement)break;
            const reels=new Set([...card.querySelectorAll('a[href]')].map(a=>reelID(a.getAttribute('href'))).filter(Boolean));
            if(reels.size===1 && (card.querySelector('video,img,[aria-label="Reel"],[aria-label="Clip"]') || card.matches('[role="button"],[role="link"]'))) return{id:[...reels][0],kind:'reel'};
            if(reels.size>1)break;
            if(card.matches('article')){
                const posts=idsIn(card); if(posts.size===1 && card.querySelector('video'))return{id:[...posts][0],kind:'reel'};
                break;
            }
        }
        if(target?.closest('video,[role="button"]')?.querySelector?.('img,video') || target?.matches('video,img'))return{id:null,kind:'media'};
        return null;
    }
    function eventContext(event) {
        const path=event.composedPath ? event.composedPath() : [event.target];
        const control=path.find(node=>node instanceof Element && node.matches('button,[role="button"]'));
        const label=control?.getAttribute('aria-label') || control?.querySelector('svg[aria-label]')?.getAttribute('aria-label') || '';
        if(/^(?:like|unlike|comment|share|save|mute|unmute|follow|j’aime|j'aime|commenter|partager|enregistrer|suivre|fermer|close)(?:\s|$)/i.test(label) || /microphone|message vocal|je n[’']aime plus|\bcomments?\b|commentaires?|répondre|reply|audio/i.test(label)) return null;
        const direct=targetElement(event.target)?.closest('a[href]');
        if(direct && !contentID(direct.getAttribute('href'))) return null;
        for(const node of path.slice(0,12)){
            if(!(node instanceof Element) || editable(node))continue;
            const candidate=entryContext(node); if(candidate)return candidate;
        }
        return {id:null,kind:'media'};
    }
    function rememberOrigin(context) {
        if(selected || pending || !context)return;
        originHref=location.href;
        native('intent',{id:context.id});
    }
    function arm(id, isOpaque=false) {
        if(!id || blocked)return;
        if(selected || pending){if(id!==selected && id!==pending?.id)block();return}
        const intent={id}; pending=intent; deferred=null; state('pending');
        native('select',{id,opaque:isOpaque}).then(reply=>{
            if(pending!==intent)return;
            if(reply?.id===id){selected=id;opaque=isOpaque;pending=null;entered=true;originHref=typeof reply.origin==='string'?reply.origin:originHref;native('enter');cardsDirty=true;check()}
            else{pending=null;block()}
        });
        setTimeout(()=>{if(pending===intent){pending=null;block()}},1500);
    }
    function choose(context) {
        if(!context)return;
        if(selected || pending){if(context.kind==='reel' && context.id!==selected && context.id!==pending?.id)block();return}
        rememberOrigin(context);
        if(context.kind==='reel')arm(context.id);
        else{deferred={id:context.id,time:performance.now()};schedule()}
    }
    function resolveDeferred() {
        if(!deferred || selected || pending)return;
        if(performance.now()-deferred.time>10000){deferred=null;return}
        const reader=currentReader();
        if(reader) {
            pinTrack(reader.track);
            firstVideo=reader.video; firstMediaSource=firstVideo.currentSrc || firstVideo.getAttribute('src') || '';
            const id=videoIdentity(reader.video) || deferred.id || contentID(location.href);
            arm(id || ('hf_' + crypto.randomUUID().replaceAll('-','')), !id);
            return;
        }
        const id=deferred.id || contentID(location.href);
        if(!id)return;
        const media=[...document.querySelectorAll('video')].find(video=>visible(video) &&
            (videoIdentity(video)===id || contentID(location.href)===id));
        if(media)arm(id);
    }
    async function refresh(event) {
        const generation=++refreshGeneration,reply=await native('ready');
        if(generation!==refreshGeneration)return;
        ready=!!reply || !window.webkit?.messageHandlers?.horsFluxReel;
        if(!ready)return;
        if(!reply?.id && !pending && (tap || pointerTap))return;
        if(reply?.blocked){block();return}
        if(reply?.id){
            selected=reply.id; opaque=reply.opaque===true; originHref=typeof reply.origin==='string'?reply.origin:originHref;
            if(event?.persisted && originHref===location.href && !viewerRoute()){leave();return}
        } else if(!pending){
            selected=null;
            if(reply?.intent)deferred={id:typeof reply.candidate==='string'?reply.candidate:null,time:performance.now()};
            else if(!viewerRoute())clear();
        }
        check();
    }
    function check() {
        framePending=false;
        if(!document.documentElement || !document.body)return;
        if(authentication()){document.getElementById('horsflux-single-reel-block')?.remove();state('idle');return}
        resolveDeferred();
        // A reader opened without a trusted selection must not stay unprotected.
        if(!selected && !pending && !deferred && currentReader()){block();return}
        if (opaque && viewerTrack && !viewerTrack.isConnected) {
            if (!currentReader()) leave();
            else block();
            return;
        }
        if(location.href!==previousURL){
            const before=previousURL; previousURL=location.href;
            const id=contentID(location.href);
            if(selected && id && id!==selected){block();return}
            if(!viewerRoute() && (blocked || exitRequested || (originHref===location.href && contentID(before)))){leave();return}
            if(ready)native('route',{viewer:!!(selected || pending)});
        }
        if(viewerRoute()){
            if(!ready){pauseAll();state('pending');return}
            const id=contentID(location.href);
            if(pending && pending.id===id && !selected){state('pending');return}
            if(!id || !selected || id!==selected){block();return}
        }
        if(selected && !entered){entered=true;native('enter')}
        if(selected && !blocked)state('active');
        if(selected){
            if (!trackLock || !viewerTrack?.isConnected) {
                const reader = currentReader(viewerRoute());
                if (reader) pinTrack(reader.track);
            }
            const media=[...document.querySelectorAll('[role="dialog"] video')].find(video=>visible(video));
            if(media && !modal && videoIdentity(media)===selected)modal=media.closest('[role="dialog"]');
            if(exitRequested && ((modal && !modal.isConnected) || (viewerTrack && !viewerTrack.isConnected))){leave();return}
        }
        if(active()){
            if(blocked){pauseAll();return}
            inspectActiveCard();
            const region=modal?.isConnected?modal:document;
            [...region.querySelectorAll('video')].slice(0,12).forEach(video=>inspectVideo(video));
        }
    }
    function schedule(){if(!framePending){framePending=true;requestAnimationFrame(check)}}
    function stop(event){event.preventDefault();event.stopImmediatePropagation()}
    function beginTap(event,x,y){
        if(!event.isTrusted || authentication() || editable(event.target))return null;
        const context=eventContext(event); if(context)rememberOrigin(context);
        return {x,y,time:performance.now(),context};
    }
    function endTap(event,gesture,x,y){
        if(!event.isTrusted || !gesture || performance.now()-gesture.time>800 || Math.hypot(x-gesture.x,y-gesture.y)>12)return;
        choose(gesture.context || eventContext(event));
    }

    // Window capture precedes website capture/delegation. Some Instagram views act on
    // touchend/pointerup and suppress click entirely; a trusted tap still authorizes one clip.
    window.addEventListener('pointerdown',event=>{if(event.isPrimary)pointerTap=beginTap(event,event.clientX,event.clientY)},true);
    window.addEventListener('pointerup',event=>{endTap(event,pointerTap,event.clientX,event.clientY);pointerTap=null},true);
    window.addEventListener('pointercancel',()=>{pointerTap=null},true);
    window.addEventListener('click',event=>{
        if(authentication())return;
        const target=targetElement(event.target);
        if(target?.closest('#horsflux-single-reel-block'))return;
        const context=eventContext(event);
        if(context && event.isTrusted){
            if(selected && context.kind==='reel' && context.id!==selected){stop(event);block();return}
            choose(context);
        }
        if(!active() || commentsRegion(target))return;
        const anchor=target?.closest('a[href]');
        if(anchor && !contentID(anchor.getAttribute('href')))exitRequested=true;
        const button=target?.closest('button,[role="button"]'),label=button?.getAttribute('aria-label') || '';
        if(/^(close|fermer|back|retour)$/i.test(label))exitRequested=true;
        if(!target?.closest('[aria-orientation="horizontal"]') && /^(?:(?:next|previous|suivant|précédent)(?:\s+(?:reel|video|vidéo))?|(?:reel|vidéo)\s+(?:suivant|précédent))$/i.test(label)){stop(event);block()}
    },true);
    window.addEventListener('touchstart',event=>{
        if(event.touches?.length!==1){touch=tap=null;return}
        const point=event.touches[0]; tap=beginTap(event,point.clientX,point.clientY);
        touch=active() && !blocked ? {x:point.clientX,y:point.clientY,exempt:commentsRegion(event.target)} : null;
    },{capture:true,passive:true});
    window.addEventListener('touchmove',event=>{
        if(!active() || !touch || touch.exempt || event.touches?.length!==1)return;
        const p=event.touches[0],dx=Math.abs(p.clientX-touch.x),dy=Math.abs(p.clientY-touch.y);
        if(dy>12 && dy>dx*1.3){stop(event);if(dy>=52)block()}
    },{capture:true,passive:false});
    window.addEventListener('touchend',event=>{
        const p=event.changedTouches?.[0]; if(p)endTap(event,tap,p.clientX,p.clientY);
        touch=tap=null;
    },true);
    window.addEventListener('touchcancel',()=>{touch=tap=null},true);
    window.addEventListener('wheel',event=>{
        if(!active() || blocked || commentsRegion(event.target) || Math.abs(event.deltaX)>Math.abs(event.deltaY) || Math.abs(event.deltaY)<1)return;
        stop(event);const now=performance.now();if(now-lastWheelTime>350)wheelDistance=0;lastWheelTime=now;
        wheelDistance+=Math.abs(event.deltaY)*(event.deltaMode===1?16:event.deltaMode===2?innerHeight:1);
        if(wheelDistance>=80)block();
    },{capture:true,passive:false});
    window.addEventListener('keydown',event=>{
        if(event.key===' ' && targetElement(event.target)?.closest('video,button,[role="button"]'))return;
        if(active() && !blocked && !commentsRegion(event.target) && ['ArrowDown','ArrowUp','PageDown','PageUp','Home','End',' '].includes(event.key)){stop(event);block()}
        if(event.key==='Escape')exitRequested=true;
    },true);
    window.addEventListener('play',event=>{if(event.target instanceof HTMLVideoElement)inspectVideo(event.target,true)},true);
    window.addEventListener('scroll',()=>{if(active())schedule()},{capture:true,passive:true});
    const observer=new MutationObserver(()=>{cardsDirty=true;schedule()});
    observer.observe(document,{childList:true,subtree:true,attributes:true,attributeFilter:['href','src','aria-current','aria-hidden']});
    addEventListener('horsflux:route', () => {
        // Read the new route before another history call can replace it in the
        // same frame. The frame check remains responsible for layout and media.
        if (!authentication() && selected && location.href !== originHref) {
            const id = contentID(location.href);
            if (id && id !== selected) block();
        }
        schedule();
    });
    addEventListener('popstate',schedule);
    document.addEventListener('DOMContentLoaded',refresh,{once:true});
    function start(event){if(timer===null)timer=setInterval(()=>{schedule()},200);refresh(event)}
    addEventListener('pagehide',()=>{clearInterval(timer);timer=null;refreshGeneration++});
    addEventListener('pageshow',start);start();
})();
