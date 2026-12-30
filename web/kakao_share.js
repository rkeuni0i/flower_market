// 카카오톡을 바로 열어 선물 링크를 보낸다. 공유 창이 없는 브라우저에서도 된다.
window.kakaoShare = {
  // 누른 직후에 카카오톡을 열 수 있도록 화면을 열 때 미리 받아 둔다.
  load(key) {
    return this.loading ??= new Promise((ok, fail) => {
      const s = document.createElement('script');
      s.src = 'https://t1.kakaocdn.net/kakao_js_sdk/2.8.5/kakao.min.js';
      s.integrity = 'sha384-v6JKY3z4FUkWq21oZDHZe74YvuPk/WUrVLrDHTBojHXClOSa3iXy7sCXPY1jkFbj';
      s.crossOrigin = 'anonymous';
      s.onload = () => { Kakao.isInitialized() || Kakao.init(key); ok(); };
      s.onerror = () => { this.loading = null; s.remove(); fail(new Error('카카오 SDK를 받지 못했다')); };
      document.head.append(s);
    });
  },
  async send(key, title, link, image) {
    await this.load(key);
    // 카카오는 링크를 메시지 안에 여러 번 적고 전체 크기를 제한한다. 재 보니 링크가
    // 사진 메시지는 484자, 글 메시지는 903자, 휴대폰 링크만 넣은 글은 1628자까지 된다.
    const to = link.length <= 850 ? { webUrl: link, mobileWebUrl: link } : { mobileWebUrl: link };
    const description = '눌러서 꽃다발과 메시지를 열어 보세요';
    await Kakao.Share.sendDefault({
      ...(link.length <= 450
        ? { objectType: 'feed', content: { title, description, imageUrl: image, link: to } }
        : { objectType: 'text', text: title + '\n' + description, link: to }),
      buttonTitle: '꽃다발 보기',
    });
  },
};
