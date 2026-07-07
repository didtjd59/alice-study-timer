# Alice — 스터디 타이머 🐇

문제 풀 때 문제당 시간을 재고, 모의고사 볼 때 유형별 시간을 관리하는 학습 타이머.
같은 기능을 두 가지 형태로 담고 있다.

| | 위치 | 형태 |
|---|---|---|
| **Alice** | [`menubar/`](menubar/) | macOS 메뉴 막대 상주 앱 (Swift, 단일 파일) |
| **PWA** | 루트 (`index.html`) | 브라우저 설치형 웹앱 |

## 기능

- **문제풀이 모드** — 문제당 목표 시간(분)을 정하고 "다음 문제"로 랩타임 기록.
  문제별 소요 시간 · 목표 대비 차이(±) · 합계/평균이 쌓인다.
- **모의고사 모드** — 유형별 배정 시간을 구성해 두고 시작하면 유형마다 카운트다운.
  끝나면 계획 대비 실제 소요 시간 비교표가 나온다. 유형 구성은 자동 저장.
- 5분마다 알림음, 목표/배정 시간 초과 시 빨간색 표시 + 경고음.
- 메뉴 막대에 현재 타이머가 실시간 표시 (시계토끼 아이콘 옆).
- 기록·설정은 자동 저장되어 재시작해도 유지.

## Alice (메뉴 막대 앱) 빌드

```sh
cd menubar
xcrun swiftc -swift-version 5 -O -o StudyTimer main.swift

# 앱 아이콘 생성 (선택 — AppIcon.icns 재생성)
swift make_appicon.swift
iconutil -c icns alice.iconset -o AppIcon.icns

# .app 번들 조립
APP="Alice.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp StudyTimer "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
cp AppIcon.icns "$APP/Contents/Resources/"
codesign --force --deep -s - "$APP"

cp -R "$APP" ~/Applications/ && open ~/Applications/"$APP"
```

- 좌클릭: 타이머 패널 열기/닫기 · 우클릭: 종료 메뉴
- 아이콘(토끼 머리 + 시계 얼굴)은 코드로 그린 벡터. `render_icon.swift`로 미리보기 렌더 가능.

## PWA 실행

```sh
python3 -m http.server 8787 --directory .
# 브라우저에서 http://localhost:8787 → 주소창의 설치 아이콘으로 설치
```

설치하면 독립 창으로 실행되고 서비스 워커 캐시로 오프라인에서도 동작한다.

---

🤖 Built with [Claude Code](https://claude.com/claude-code)
