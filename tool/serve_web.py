"""build/web 을 내 컴퓨터에서 띄운다: python tool/serve_web.py [포트]

배포용 빌드는 파일을 /flower_market/ 아래에서 찾는다. 그 앞부분을 떼고 찾아
배포용이든 로컬용이든 http://localhost:5199/ 에서 그대로 열리게 한다.
"""

import functools
import http.server
import pathlib
import sys

PREFIX = "/flower_market/"
ROOT = pathlib.Path(__file__).resolve().parent.parent / "build" / "web"


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        if path.startswith(PREFIX):
            path = path[len(PREFIX) - 1 :]
        return super().translate_path(path)

    def end_headers(self):
        # 새로 빌드하면 바로 보이도록 매번 바뀌었는지 묻게 한다.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5199
    http.server.test(
        functools.partial(Handler, directory=str(ROOT)),
        http.server.ThreadingHTTPServer,
        port=port,
        bind="localhost",
    )
