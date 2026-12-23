# 작업 재개 상태

- 본편 v0.30: 거래처 4곳·기한·수량·품질·신선도·보너스, 품질 관리/냉장고 투자. 시스템 93 + 납품 32 + 플레이 44 = 169개 통과. 저장 v5, v1~v4 호환.
- Android/iOS 출시 목표. itch.io HTML5 체험판은 사용자 업로드 완료 보고, 배포 후 실행 검증 미완료.
- itch.io 제목 직농-체험판, 경로 idle-weekend-farm. 전체 공개 URL은 미확보. 오른쪽 앱 브라우저와 Cloud Chrome은 별도 세션이다.
- 다음 작업: 사용자와 itch.io 업로드 인증을 연결해 자동 업데이트 구성. 이후 v0.40 직원·물류 개선 및 실제 기기 실행 점검.
- Excel Windows 프로토타입은 보류. 기존 귀농생활 저장소는 별개.
- 직전 GitHub 기준: b1eec55833dcfe4d5ca9d9332f959820f5f9c34a, tree b7bbc81bfd08c73f9eac859ac8a7cda3bed3572e. 게시된 최신 SHA는 GitHub main 또는 build/last_publish.json을 확인한다.
- 이 Cloud 로컬 Git은 HEAD가 없다. 과거 커밋을 위조하지 않는다. 변경 비교는 존재하는 snapshot tree를 기준으로 하되 게시 시에는 최신 main을 먼저 확인한다.
- shell fetch는 Repository not found. 연결된 jiglobal0626-byte GitHub 계정은 동작한다. base tree와 변경 파일만 사용해 게시한다.

- 새 플레이 패키지: build/IdleWeekendFarm-v0.30-itch.zip 및 build/IdleWeekendFarm-v0.30-Windows-x64.zip. v0.30은 아직 itch.io 미업로드. 기존 사용자 업로드 보고는 v0.20.1에 해당한다.

- Web 420×840 / 360×740에서 첫 파종·수확·판매·납품 탭 표시를 확인했다. Windows는 내보내기·ZIP CRC·x64 PE 헤더 확인, 실제 Windows 실행은 미검증. 자동 업로드 인증은 사용자가 다음 작업에서 연결하기로 했다.
