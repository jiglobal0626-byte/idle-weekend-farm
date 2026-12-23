# Excel 농장 검증판

Windows PC와 설치된 데스크톱 Excel이 필요합니다. 압축을 풀고 ExcelFarm.exe를 실행하면 별도 Excel 통합 문서가 열립니다. 기존 업무 파일은 열거나 수정하지 않습니다.

위쪽은 농장입니다. 초록색 셀이 중앙 통로를 순찰합니다. 아래쪽 파란 Action 셀에 P를 입력하고 Enter를 누르면 해당 밭에 상추를 심습니다. 약 15초 후 Ready가 되면 같은 칸에 H를 입력해 수확합니다. 수확량은 Harvested 열에 표시됩니다.

이 버전은 Windows x64 실행 파일 형태의 검증판입니다. 검증판의 진행은 실행 중 메모리에 유지됩니다. 기존 Godot 게임 저장과 연결되지 않습니다.

모델 검사 명령은 `ExcelFarm.exe --test`입니다.

소스에서 Windows x64 실행 파일을 빌드하는 명령입니다.

```sh
dotnet publish ExcelFarm.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true
```
