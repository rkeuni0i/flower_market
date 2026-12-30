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
    const to = { webUrl: link, mobileWebUrl: link };
    await Kakao.Share.sendDefault({
      objectType: 'feed',
      content: { title, description: '눌러서 꽃다발과 메시지를 열어 보세요', imageUrl: image, link: to },
      buttonTitle: '꽃다발 보기', // 메시지 크기에 한도가 있어 링크를 한 번만 넣는다.
    });
  },
};
