# 직장인이지만 농부입니다

열린 itch.io 체험판에서는 도트 검수 화면이 먼저 표시됩니다. 체험 진행은 새로고침하면 초기화됩니다. 우측 상단 본편 버튼으로 기존 저장을 불러옵니다.

현재 본편은 v0.42입니다. 밭을 누르면 아래에서 작물과 파종을 선택할 수 있습니다. 첫 판매 후 농장 상단에서 추가 밭을 임대할 수 있습니다. 직원에게 재파종할 작물을 정하고 포장 작업대의 자동 판매·배송을 켜 보세요. 내 농장에서는 수확 후 자금 범위에서 씨앗을 사고 다시 심습니다. 계약 배송은 20초 뒤 도착하며 도착 시 한 번만 정산합니다. 목표 7개, 거래처 4곳, 품질·냉장 투자도 이용할 수 있습니다.

- `IdleWeekendFarm-v0.42-itch.zip`: itch.io HTML5 업로드용. 직접 더블클릭 실행용이 아닙니다.
- `IdleWeekendFarm-v0.40-Windows-x64.zip`: 압축을 모두 풀고 `IdleWeekendFarm.exe` 실행. Windows 64비트용이며 실제 Windows 구동 검증은 대기 중입니다.

직장 생활을 하며 주말농장을 운영하는 모바일 세로형 방치 경영 게임입니다. v0.10.1에서는 농장 지도에서 밭을 선택해 씨를 뿌리고 수확합니다. 농장 아저씨가 길을 따라 이동하며 자라는 작물에 물을 줍니다.

작업 재개 시 [현재 상태](docs/current_status.md)를 먼저 확인합니다.

## 실행과 테스트

Godot 4.7.2에서 검증했습니다. 저장소 루트에서 아래 명령을 실행하거나 Godot 에디터에서 `project.godot`을 가져와 프로젝트 실행(F5)을 누릅니다.

요약 검증: `python3 tools/check.py` (전체), `python3 tools/check.py play` (장면 흐름만), `python3 tools/check.py orders` (납품 규칙만), `python3 tools/check.py automation` (자동 운영만). 원본 로그는 `build/checks/`에 보관합니다.

```sh
godot --headless --editor --import --quit
godot --path .
godot --path . -- --dev
godot --headless --path . --script res://tests/farm_test.gd
godot --headless --path . --script res://tests/playtest.gd -- --dev
```

- **첫 플레이** — 씨앗 가게에서 상추 씨앗을 구매하고 농장 지도에서 빈 밭을 선택해 심습니다. 성장 후 수확해 판매소에서 판매하면 추가 밭 임대가 열립니다.
- **개발 속도** — `--dev`로 실행하면 ×1, ×30, ×120과 농장 시간 +1일 버튼이 표시됩니다. 개발 실행은 `user://developer`에 별도 저장합니다.
- **저장** — 평소에는 `user://farm-0.save`, `user://farm-1.save`에 교대로 저장합니다. 브라우저 빌드는 동일한 브라우저와 같은 사이트 주소에서 저장을 복원합니다. 테스트는 별도 파일을 사용합니다.

## itch.io 자동 업데이트

GitHub main의 게임 변경은 [Publish itch.io demo](https://github.com/jiglobal0626-byte/idle-weekend-farm/actions/workflows/itch-publish.yml) 작업에서 테스트·빌드 후 html5 채널로 자동 업로드합니다. 최초 채널의 브라우저 실행 설정만 itch.io 편집 페이지에서 한 번 지정합니다. [배포 설정](docs/itch_release.md)

## 빌드

에디터와 버전이 일치하는 공식 Godot 내보내기 템플릿을 설치한 다음 실행합니다. `build/`은 Git에서 제외합니다.

```sh
mkdir -p build/linux build/web build/windows
godot --headless --export-release Linux build/linux/IdleWeekendFarm.x86_64
godot --headless --export-release Web build/web/index.html
godot --headless --export-release Windows build/windows/IdleWeekendFarm.exe
python3 -m http.server 3000 --directory build/web
```

Linux에서는 실행 파일에 권한이 없을 경우 `chmod +x`로 권한을 설정합니다. 웹 빌드는 HTTP 서버에서 실행합니다. Android와 iOS는 출시 대상이며 이번 버전은 Web·Linux에서 실행을 확인했고 Windows용 패키지도 내보냈습니다.

## 인수인계

- [게임 설계와 밸런스](docs/game_design.md)
- [버전별 로드맵](docs/roadmap.md)
- [변경 기록](docs/changelog.md)
- [테스트 결과](docs/test_report.md)
- [저장소 개발 규칙](AGENTS.md)

한글 UI 글꼴은 Noto Sans CJK KR Regular에서 게임에 사용하는 글리프를 추린 서브셋입니다. 한글 문구를 추가할 때 `scripts/*.gd`의 문자로 서브셋을 다시 생성하거나 호환되는 글꼴을 넣고 화면을 확인합니다. [글꼴 라이선스](assets/WeekendSans-LICENSE.txt)
