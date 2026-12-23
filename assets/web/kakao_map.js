// 카카오맵을 그리고 Flutter와 JSON 문자열로 이야기한다.
// 받는 말: view, spots, select, search, find, touch / 보내는 말: ready, error, idle, tap, places, found
window.flowerMap = function (el, key, emit) {
  el.style.isolation = 'isolate'; // 지도 안의 층이 검색창 위로 올라오지 않게 한다.
  let map, places, hand = false, me, overlays = new Map(), waiting = [], job = 0;
  const say = (type, data) => emit(JSON.stringify({ type, ...data }));
  const at = (p) => new kakao.maps.LatLng(p.lat, p.lng);
  const place = (d) => ({
    id: d.id, name: d.place_name, address: d.road_address_name || d.address_name,
    phone: d.phone, url: d.place_url, lat: +d.y, lng: +d.x,
  });

  const load = () => new Promise((ok, fail) => {
    if (window.kakao?.maps?.Map) return ok();
    const s = document.createElement('script');
    s.src = 'https://dapi.kakao.com/v2/maps/sdk.js?autoload=false&libraries=services&appkey=' + encodeURIComponent(key);
    s.onload = () => (window.kakao?.maps ? kakao.maps.load(ok) : fail());
    s.onerror = fail;
    document.head.append(s);
  });

  function draw(spot, selected) {
    const b = document.createElement('button');
    b.type = 'button';
    b.setAttribute('aria-label', spot.name);
    const label = spot.shop || selected;
    b.textContent = label ? spot.name : '';
    b.style.cssText = label
      ? 'border:0;border-radius:6px;padding:7px 11px;font:700 13px Pretendard,-apple-system,sans-serif;white-space:nowrap;cursor:pointer;box-shadow:0 3px 10px #0004;'
        + (selected ? 'background:#151515;color:#FFEE32' : 'background:#FFEE32;color:#151515')
      : 'border:3px solid #fff;border-radius:50%;width:20px;height:20px;padding:0;cursor:pointer;background:#151515;box-shadow:0 2px 6px #0005';
    b.onclick = (e) => { e.stopPropagation(); say('tap', { id: spot.id }); };
    return b;
  }

  function mark(id, selected) {
    const o = overlays.get(id);
    if (!o) return;
    o.view.setContent(draw(o.spot, selected));
    o.view.setZIndex(selected ? 30 : o.spot.shop ? 20 : 10);
  }

  let current;
  const commands = {
    view(m) { map.setLevel(m.level); map.setCenter(at(m)); },
    pan(m) { map.panTo(at(m)); },
    spots(m) {
      overlays.forEach((o) => o.view.setMap(null));
      overlays = new Map(m.items.map((spot) => [spot.id, {
        spot,
        view: new kakao.maps.CustomOverlay({ map, position: at(spot), content: draw(spot, false), yAnchor: 0.5, clickable: true }),
      }]));
      mark((current = m.selected), true);
      me?.setMap(null);
      if (m.me) {
        const dot = document.createElement('div');
        dot.style.cssText = 'width:16px;height:16px;border-radius:50%;background:#2F6BFF;border:4px solid #fff;box-shadow:0 2px 8px #0005';
        me = new kakao.maps.CustomOverlay({ map, position: at(m.me), content: dot, yAnchor: 0.5, zIndex: 5 });
      }
    },
    select(m) { mark(current, false); mark((current = m.id), true); },
    // 이 지점 둘레의 실제 꽃집. 없으면 넓혀서 한 번 더 찾는다.
    search(m) {
      const mine = ++job;
      const run = (radius) => {
        const items = [];
        places.keywordSearch('꽃집', (data, status, page) => {
          if (mine !== job) return;
          if (status === kakao.maps.services.Status.OK) items.push(...data.map(place));
          if (status === kakao.maps.services.Status.ERROR) return say('places', { items, failed: true });
          if (page?.hasNextPage) return page.nextPage();
          if (!items.length && radius < 20000) return run(20000);
          say('places', { items });
        }, { location: at(m), radius, sort: kakao.maps.services.SortBy.DISTANCE });
      };
      run(3000);
    },
    find(m) {
      places.keywordSearch(m.query, (data, status) =>
        say('found', { query: m.query, place: status === 'OK' ? place(data[0]) : null }), { size: 1 });
    },
    touch(m) { el.style.pointerEvents = m.on ? '' : 'none'; },
  };

  let started = false;
  const watch = new ResizeObserver(() => {
    if (!el.offsetWidth || !el.offsetHeight) return;
    if (map) { const c = map.getCenter(); map.relayout(); map.setCenter(c); return; }
    if (started) return;
    started = true;
    load().then(() => {
      map = new kakao.maps.Map(el, { center: new kakao.maps.LatLng(37.5665, 126.978), level: 5 });
      places = new kakao.maps.services.Places();
      kakao.maps.event.addListener(map, 'dragstart', () => { hand = true; });
      el.addEventListener('wheel', () => { hand = true; }, { passive: true });
      kakao.maps.event.addListener(map, 'idle', () => {
        const c = map.getCenter();
        say('idle', { lat: c.getLat(), lng: c.getLng(), hand });
        hand = false;
      });
      waiting.forEach((m) => commands[m.type]?.(m));
      waiting = [];
      say('ready', {});
    }).catch(() => say('error', {}));
  });
  watch.observe(el);

  return {
    send(json) { const m = JSON.parse(json); map ? commands[m.type]?.(m) : waiting.push(m); },
    dispose() { watch.disconnect(); job++; },
  };
};
