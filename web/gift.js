// 선물 링크(#/gift/…)를 앱을 받지 않고 바로 보여 준다. 앱은 7MB라 처음 여는
// 휴대폰에서 오래 걸린다. 그림을 놓는 방법은 lib/widgets/bouquet_picture.dart와 같다.
(function () {
  const D = window.giftData;
  const ROUTE = '#/gift/';

  /** 링크를 읽는다. 잘리거나 고쳐졌으면 null이다. 형식은 lib/models/gift.dart에 있다. */
  function decode(code) {
    try {
      const raw = atob(code.replace(/-/g, '+').replace(/_/g, '/'));
      const bytes = Uint8Array.from(raw, (c) => c.charCodeAt(0));
      const data = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes));
      if (!Array.isArray(data) || data.slice(1).some((v) => typeof v !== 'string')) return null;
      // 1은 예전에 보낸 링크다.
      const packed = data[0] === 2 && data.length === 9;
      if (!packed && !(data[0] === 1 && data.length === 8)) return null;
      const [size, wrap, ribbon] = data.slice(1);
      const [to, from, message] = data.slice(-3);
      const list = packed ? unpack(data[4], data[5]) : data[4].split(';').map((s) => s.split(','));
      if (!list || !has(D.sizes, size)) return null;
      const stems = [];
      for (const p of list) {
        if (p.length !== 5 || !has(D.flowers, p[0])) continue;
        const x = parseInt(p[2], 10) / 1000, y = parseInt(p[3], 10) / 1000;
        if (isNaN(x) || isNaN(y)) return null;
        if (stems.length < D.sizes[size][1]) {
          stems.push({ id: p[0], x: clamp(x, 0, 1), y: clamp(y, 0, D.height), flipped: p[4] === '1' });
        }
      }
      if (!stems.length) return null;
      return {
        size, stems, to, from, message,
        wrap: has(D.wraps, wrap) ? wrap : Object.keys(D.wraps)[0],
        ribbon: has(D.ribbons, ribbon) ? ribbon : Object.keys(D.ribbons)[0],
      };
    } catch (e) {
      return null;
    }
  }

  const DIGITS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

  /** 여섯 글자로 줄인 줄기를 [꽃, 순서, x, y, 뒤집힘]으로 편다. */
  function unpack(kinds, text) {
    const names = kinds.split(',');
    const n = [...text].map((c) => DIGITS.indexOf(c));
    if (n.length % 6 || n.includes(-1)) return null;
    const list = [];
    for (let i = 0; i < n.length; i += 6) {
      if (n[i] >= names.length) return null;
      list.push([names[n[i]], n[i + 1] >> 1, n[i + 2] * 64 + n[i + 3], n[i + 4] * 64 + n[i + 5], String(n[i + 1] & 1)]);
    }
    return list;
  }

  const has = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

  /** 링크 속 글은 누구나 바꿀 수 있으니 늘 글자로만 넣는다. */
  function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  }

  /** 그림 너비를 1로 본 자리에 사진을 놓는다. */
  function photo(src, x, y, w, h) {
    const e = el('img');
    e.src = 'assets/assets/' + src + '.webp';
    e.alt = '';
    place(e, x, y, w, h);
    return e;
  }
  function place(e, x, y, w, h) {
    e.style.left = x * 100 + '%';
    e.style.top = (y / D.height) * 100 + '%';
    e.style.width = w * 100 + '%';
    e.style.height = (h / D.height) * 100 + '%';
  }

  function stem(s) {
    const f = D.flowers[s.id];
    const w = f.width, h = w / f.aspect;
    const headX = (s.flipped ? 1 - f.headX : f.headX) * w, headY = f.headY * h;
    const baseX = (s.flipped ? 1 - f.baseX : f.baseX) * w;
    const angle = Math.atan2(D.tie[1] - s.y, D.tie[0] - s.x) - Math.atan2(h - headY, baseX - headX);
    const box = el('div');
    place(box, s.x - headX, s.y - headY, w, h);
    box.style.transformOrigin = (headX / w) * 100 + '% ' + f.headY * 100 + '%';
    box.style.transform = 'rotate(' + angle + 'rad)';
    const img = photo('flowers/' + s.id, 0, 0, 1, D.height);
    if (s.flipped) img.style.transform = 'scaleX(-1)';
    box.append(img);
    return box;
  }

  function picture(gift) {
    const [rx, ry, rw, rh] = D.wrapRect;
    const [waistX, waistY, waistWidth] = D.wraps[gift.wrap].waist;
    const [aspect, knotX, knotY, waistScale] = D.ribbons[gift.ribbon];
    const w = waistWidth * rw * waistScale, h = w / aspect;
    const art = el('div', 'art');
    art.style.transform = 'scale(' + D.sizes[gift.size][0] + ')';
    // 묶은 자리 아래로 내려간 줄기만 가린다.
    const stems = el('div', 'stems');
    stems.style.clipPath = 'inset(-100% -100% ' + (1 - (D.tie[1] + 0.04) / D.height) * 100 + '% -100%)';
    stems.append(...gift.stems.map(stem));
    art.append(
      photo('wraps/' + gift.wrap, rx, ry, rw, rh),
      stems,
      photo('wraps/' + gift.wrap + '_front', rx, ry, rw, rh),
      photo('ribbons/' + gift.ribbon, rx + waistX * rw - knotX * w, ry + waistY * rh - knotY * h, w, h),
    );
    const tile = el('div', 'tile');
    tile.style.background = D.wraps[gift.wrap].scene;
    tile.setAttribute('role', 'img');
    tile.setAttribute('aria-label', '선물 받은 꽃다발');
    tile.append(art);
    return tile;
  }

  function page(gift) {
    const main = el('main');
    if (!gift) {
      main.append(el('p', 'broken', '선물 링크를 열 수 없어요. 링크가 잘리지 않았는지 보낸 사람에게 확인해 주세요.'));
      return main;
    }
    const kinds = Object.keys(D.flowers).filter((id) => gift.stems.some((s) => s.id === id));
    main.append(el('h1', '', gift.to ? gift.to + '에게' : '꽃다발이 도착했어요'), picture(gift));
    if (gift.message || gift.from) {
      const note = el('div', 'message');
      if (gift.message) note.append(el('p', '', gift.message));
      if (gift.from) note.append(el('p', 'from', gift.from + ' 드림'));
      main.append(note);
    }
    const meanings = kinds.filter((id) => D.flowers[id].meaning);
    if (meanings.length) {
      main.append(el('h2', '', '담긴 꽃말'));
      for (const id of meanings) main.append(el('p', '', D.flowers[id].name + ': ' + D.flowers[id].meaning));
    }
    main.append(el('h2', '', '꽃을 받으면 이렇게 돌봐 주세요'));
    D.careTips.forEach((tip, i) => main.append(el('p', 'tip', i + 1 + '. ' + tip)));
    if (kinds.includes('lily')) main.append(el('p', 'warning', D.lilyWarning));
    return main;
  }

  /** 선물 링크면 화면을 만들고 true를 돌려준다. [openApp]은 앱을 받기 시작한다. */
  window.showGift = function (openApp) {
    if (!location.hash.startsWith(ROUTE)) return false;
    const root = el('div');
    root.id = 'gift';
    const logo = el('img', 'logo');
    logo.src = 'icons/logo.svg';
    logo.alt = 'oddbud';
    const header = el('header');
    header.append(logo);
    const button = el('button', '', '나도 꽃다발 만들기');
    const footer = el('footer');
    footer.append(button);
    root.append(header, page(decode(location.hash.slice(ROUTE.length))), footer);
    const reload = () => location.reload();
    button.onclick = () => {
      removeEventListener('hashchange', reload);
      history.replaceState(null, '', location.pathname);
      root.remove();
      openApp();
    };
    // 같은 창에서 다른 선물 링크를 열 때.
    addEventListener('hashchange', reload);
    document.body.append(root);
    return true;
  };
})();
