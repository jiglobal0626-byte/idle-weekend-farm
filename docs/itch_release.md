# itch.io 체험판 배포

정식 출시는 iOS App Store와 Android Google Play가 목표다. itch.io는 브라우저 체험판 배포 채널이다. 현재 준비 버전은 v0.40이다.

## 패키지

Godot Web 프리셋은 스레드를 사용하지 않는다. index.html은 ZIP 루트에 있고 런타임 파일은 상대 경로로 참조한다.

```sh
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python tools/package_itch.py build/web build/IdleWeekendFarm-v0.40-itch.zip
```

패키징 도구는 index.html과 Godot 파일 크기 정보를 검사하고 itch.io의 파일 개수·크기 제한을 검증한다.

## 게시 설정

- 제목은 「직농-체험판」이다.
- Project URL은 idle-weekend-farm이다. Kind of project를 HTML로 지정한다.
- 업로드한 ZIP의 This file will be played in the browser 항목을 선택한다.
- PC 임베드 크기는 420 × 840이다. Click to play와 Fullscreen button을 사용한다.
- 먼저 Draft에서 iframe 실행, 파종·성장·판매, 재접속 저장을 확인하고 공개한다.
- Mobile friendly는 Android Chrome과 iPhone Safari에서 실행·터치·저장을 확인한 뒤 활성화한다.

## 페이지 설명

직장에 다니면서 주말농장을 운영하는 모바일 방치형 농장 경영 게임입니다. 씨앗을 사고 작물을 재배해 판매하며 내 농지와 직원에 투자해 보세요.

처음 심는 상추는 15초 뒤 수확할 수 있습니다. 판매가 쌓일수록 새 작물의 성장 시간이 늘어납니다. 자리를 비운 동안에도 작물이 자라고 월급이 쌓입니다. 첫 판매 후 경영 탭에서 대출, 농지 구매, 직원 고용을 이용할 수 있습니다.

새 빌드는 직원 재파종·자동 판매·20초 배송이 포함된 v0.40이며 그래픽과 경제 수치는 개발 중입니다. 정식 출시는 iOS와 Android를 목표로 합니다. 진행은 같은 브라우저의 저장소에 보관됩니다.

## 현재 상태

ZIP 생성과 로컬 Web 실행을 확인했다. itch.io의 기존 체험판에 올릴 v0.40 ZIP을 준비했다. itch.io에서 새 ZIP이 적용됐는지는 검증 대기 중이다.

공식 HTML5 업로드 안내 https://itch.io/docs/creators/html5

Windows 직접 실행판은 build/IdleWeekendFarm-v0.40-Windows-x64.zip이다. itch.io 자동 업로드용 인증 연결은 사용자와 다음 작업에서 진행하기로 했다. API 키를 소스나 대화에 남기지 않는다.

## GitHub Actions 자동 배포

워크플로: .github/workflows/itch-publish.yml. main의 게임 코드·장면·에셋·버전 변경 시 실행하며 Actions의 Publish itch.io demo → Run workflow로도 실행한다. 저장소 Actions Secret BUTLER_API_KEY를 사용한다. 키를 조회하거나 로그에 출력하지 않는다.

공식 API https://api.itch.io/profile/games에서 수정 권한이 있는 idle-weekend-farm 경로를 찾는다. 하나로 정해지지 않으면 실패하며, 필요한 경우에만 저장소 Variable ITCH_TARGET을 계정/idle-weekend-farm으로 지정한다. 테스트 후 Godot Web ZIP을 만들고 공식 Butler로 html5 채널에 올린다. 사용자 버전은 게임 버전과 커밋 앞7자리로 기록해 같은 버전 수정도 구분한다. 인증된 Butler status 결과의 완료된 head 빌드와 사용자 버전으로 반영을 확인한다. 비공개/초안 게임에도 작동한다.

최초 Butler 채널 업로드는 itch.io 편집 페이지에서 html5 항목의 This file will be played in the browser를 한 번 지정해야 한다. 프로젝트 종류는 HTML로 유지한다. 기존 수동 ZIP이 실행 파일로 지정돼 있다면 새 html5 채널로 선택을 옮긴다. 이후에는 같은 채널이 자동 갱신된다. 업로드 성공과 브라우저 실행 파일 선택 완료는 별도로 확인한다.

## 연결 결과

실제 대상은 weekendvi/idle-weekend-farm, game_id5714791이다. https://weekendvi.itch.io/idle-weekend-farm . GitHub Actions51278560795에서 0.40-81c18a6 업로드와 인증된 완료 빌드 검증이 성공했다. 게임209개 및 배포 유틸리티8개 검사도 통과했다. Secret은 정상 사용됐으며 원문을 조회하거나 저장하지 않았다.

최초 편집 페이지는 https://itch.io/game/edit/5714791 . 새 html5 업로드를 브라우저 실행 파일로 선택하고 공개 체험판이면 Public으로 저장한다. 사용자가 저장을 확인했으나 공개 페이지는 HTTP 404였다. GitHub Actions에서 Check itch.io visibility를 수동 실행하면 업로드 없이 재검사한다. 공개 latest API는 이 상태에서400 invalid game을 반환하므로 검증에 쓰지 않는다.
