# 작업 재개 상태

- 본편 v0.40: 직원 자동 재파종·지출/보호 잔액·포장 작업대·자동 판매/배송·20초 도착 정산. 시스템93 + 납품32 + 자동화36 + 플레이48 = 209개 통과. 저장 v6, v1~v5 호환.
- Android/iOS 출시 목표. itch.io HTML5 체험판은 사용자 업로드 완료 보고, 배포 후 실행 검증 미완료.
- itch.io 제목 직농-체험판, 경로 idle-weekend-farm. 전체 공개 URL은 미확보. 오른쪽 앱 브라우저와 Cloud Chrome은 별도 세션이다.
- 다음 작업: 사용자와 itch.io 업로드 인증을 연결해 자동 업데이트 구성. 이후 v0.50 계절·병충해·이벤트 및 실제 기기 실행 점검.
- Excel Windows 프로토타입은 보류. 기존 귀농생활 저장소는 별개.
- 직전 GitHub 기준: d18b93a0c992aa9ac3e446f6d49dfa4169aa448c, tree d2ad3e002775a761cf50124c294e24ccee1f1e99. 게시된 최신 SHA는 GitHub main 또는 build/last_publish.json을 확인한다.
- 이 Cloud 로컬 Git은 HEAD가 없다. 과거 커밋을 위조하지 않는다. 변경 비교는 존재하는 snapshot tree를 기준으로 하되 게시 시에는 최신 main을 먼저 확인한다.
- shell fetch는 Repository not found. 연결된 jiglobal0626-byte GitHub 계정은 동작한다. base tree와 변경 파일만 사용해 게시한다.

- 새 플레이 패키지: build/IdleWeekendFarm-v0.40-itch.zip 및 build/IdleWeekendFarm-v0.40-Windows-x64.zip. v0.40은 아직 itch.io 미업로드. 기존 사용자 업로드 보고는 v0.20.1에 해당한다.

- Web 420×840 / 360×740에서 첫 파종·수확·판매·납품 탭 표시를 확인했다. Windows는 내보내기·ZIP CRC·x64 PE 헤더 확인, 실제 Windows 실행은 미검증. 자동 업로드 인증은 사용자가 다음 작업에서 연결하기로 했다.

- 자동 운영은 한 번 정산 시 최대8시간, 나머지 달력·월급·마지막 작물·진행 배송은 전체 시간 반영. 비용을 보호 잔액 이하로 지출하지 않는다. 계약 선택은 수동이다.

- v0.40 Web에서 경영·포장 자동화·납품 화면을 420×840/360×740으로 확인했다. JS 오류 없음. Web/Windows 내보내기와 ZIP CRC, Windows x64 PE 헤더 확인. 실제 Windows 실행은 미검증.

- 사용자 BUTLER_API_KEY Secret 등록 완료 보고. itch-publish.yml로 API 대상 자동 탐색 → 테스트 → Web 내보내기 → Butler html5 채널 업로드 → 최신 버전 확인을 연결 중이다. 최초 html5 실행 파일 선택 여부는 별도 확인한다.

- API 대상 탐색으로 실제 주소 https://weekendvi.itch.io/idle-weekend-farm 을 확인했다. 첫 html5 업로드 성공. 공개 latest API는 invalid game(HTTP400)을 반환하므로 검증을 인증된 Butler status로 수정했다.
