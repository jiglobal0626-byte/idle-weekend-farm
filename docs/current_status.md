# 작업 재개 상태

- 본편 v0.40: 직원 재파종·보호 잔액·포장 작업대·자동 판매/배송·20초 도착 정산. 게임 검사209개 통과. 저장 v6, v1~v5 호환.
- 배포 자동화 연결 완료: GitHub Secret BUTLER_API_KEY, 공식 API 대상 탐색, 테스트/빌드, Butler html5 업로드, 인증된 완료 빌드 확인. 배포 도구 검사8개 통과.
- itch.io 대상: weekendvi/idle-weekend-farm. URL https://weekendvi.itch.io/idle-weekend-farm . game_id 5714791. 제목 직농-체험판.
- 확인한 업로드 버전: 0.40-81c18a6. 배포 작업51278560795와 Godot validation51278560821 모두 성공.
- 최초 설정 대기: https://itch.io/game/edit/5714791 에서 새 html5 업로드의 브라우저 실행 체크 및 공개 체험용 Public 저장. 공개 페이지는 아직404이며 실제 웹 실행 전환은 미확인. 사용자에게 설정 완료 여부를 물어둔 상태다.
- 이후 main의 게임 코드/장면/에셋/버전 변경은 자동 배포된다. 문서만 바꾸면 재업로드하지 않는다. 같은 html5 채널을 유지한다.
- 공개 latest API는 초안/비공개 게임에서 invalid game(400)을 반환한다. 완료 검증은 BUTLER_API_KEY를 사용하는 butler --json status의 head.state=completed와 userVersion으로 한다. 공개 여부/브라우저 선택과 업로드 검증은 별개다.
- 로컬 Git에는 HEAD가 없다. 확인한 원격 기준은 81c18a625afbb29d84ba58e9bc9535c090501b94. 최신 SHA/tree는 build/last_publish.json 또는 GitHub main 확인. shell 인증은 다른 계정으로 실패하므로 연결된 jiglobal0626-byte GitHub 계정으로 base tree와 변경 파일만 게시한다.
- 정식 출시 대상은 Android/iOS. 실제 Windows/모바일 실행은 미검증. Web420×840/360×740 확인. Windows/웹 ZIP은 build/IdleWeekendFarm-v0.40-*.zip.
- 자동 운영은 미접속 정산 시 최대8시간. 계약 선택은 수동. 다음 게임 범위는 v0.50 계절·병충해·이벤트다.
- Excel Windows 프로토타입은 보류. 기존 귀농생활 프로젝트는 수정하지 않는다.
