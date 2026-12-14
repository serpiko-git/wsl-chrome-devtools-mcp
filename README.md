# WSL Claude Code에서 Windows Chrome을 DevTools MCP로 조종하기

WSL2 안에서 돌리는 Claude Code가 **Windows에 설치된 Google Chrome**을 띄우고, [Chrome DevTools MCP](https://github.com/ChromeDevTools/chrome-devtools-mcp)로 페이지 이동 · 스냅샷 · 스크린샷 · 네트워크 · 콘솔 · 성능 분석을 하도록 만드는 설정 가이드입니다.

핵심은 한 줄입니다.

```bash
claude mcp add -s user chrome-devtools -- cmd.exe /c npx -y chrome-devtools-mcp@latest
```

WSL 네트워크 설정(mirrored), 포트 포워딩, 방화벽 변경이 **필요 없습니다.**

## ✨ 이게 왜 필요한가 — "WSL Claude Code에서도 됩니다"

Chrome DevTools MCP는 보통 **Chrome과 같은 OS에서 실행되는 AI 클라이언트**를 기준으로 설명됩니다. 그런데 Windows 개발자 상당수는 Claude Code를 **WSL2(리눅스)** 에 깔아 씁니다. 이 경우 그대로 따라 하면:

- WSL 안에서 `npx chrome-devtools-mcp` 를 돌리면 **Windows Chrome을 못 찾거나**, WSL용 리눅스 Chrome을 따로 깔아야 하고
- Windows Chrome에 붙이려면 mirrored 네트워킹 · 원격 디버깅 포트 · `wsl --shutdown` 같은 **네트워크 작업**이 필요합니다.

이 가이드대로 하면:

| | |
|---|---|
| ✅ **WSL Claude Code 그대로** | 개발은 지금처럼 WSL에서, 브라우저만 Windows Chrome을 씁니다 |
| ✅ **평소 쓰는 Windows Chrome** | 리눅스 Chrome · WSLg 설치 없음 (한글 입력 · 폰트 문제 없음) |
| ✅ **네트워크 설정 0** | NAT 모드 그대로, 포트 · 방화벽 · `.wslconfig` 손대지 않음 |
| ✅ **명령 한 줄** | 등록 후엔 Claude에게 말로 시키면 Chrome이 자동으로 뜸 |
| ✅ **모든 프로젝트 공통** | `-s user` 로 한 번 등록하면 어느 WSL 프로젝트에서든 사용 |

> 즉, **"WSL에서 개발하는 사람도 Claude Code로 Windows Chrome을 보고 · 클릭하고 · 콘솔과 네트워크와 성능을 분석할 수 있다"** 는 것이 이 저장소의 요점입니다.

---

## 목차

1. [동작 원리](#1-동작-원리)
2. [준비물](#2-준비물)
3. [설치 절차](#3-설치-절차)
4. [연결 확인](#4-연결-확인)
5. [실행 · 사용 방법](#5-실행--사용-방법)
6. [옵션 붙이기](#6-옵션-붙이기)
7. [알아둘 점 · 제약](#7-알아둘-점--제약)
8. [문제 해결](#8-문제-해결)
9. [다른 방법과 비교](#9-다른-방법과-비교)
10. [제거](#10-제거)

---

## 1. 동작 원리

```
┌──────────────── WSL2 (Ubuntu) ────────────────┐      ┌──────────────── Windows ────────────────┐
│                                                │      │                                          │
│  Claude Code  ── stdio ──▶ cmd.exe /c npx ... ─┼──────┼─▶ node.exe (chrome-devtools-mcp)         │
│                                                │      │        │  CDP (pipe / localhost)          │
│                                                │      │        ▼                                  │
│                                                │      │   chrome.exe  (MCP 전용 프로필)           │
└────────────────────────────────────────────────┘      └──────────────────────────────────────────┘
```

- WSL은 **Windows 실행 파일을 직접 실행**할 수 있습니다(WSL interop). `cmd.exe`도 그중 하나입니다.
- Claude Code는 MCP 서버를 `cmd.exe /c npx ...`로 실행합니다. 그러면 **MCP 서버(node.exe)는 Windows 쪽에서** 돌고, Claude Code와는 표준 입출력(stdio)으로만 대화합니다.
- MCP 서버가 Windows에 있으니 Chrome도 Windows 프로세스로 띄우고, Chrome과의 통신도 Windows 안에서 끝납니다. 그래서 **WSL ↔ Windows 사이 네트워크가 필요 없습니다.**

---

## 2. 준비물

| 항목 | 위치 | 확인 명령 (WSL에서) | 비고 |
|---|---|---|---|
| Windows 10/11 + WSL2 | – | `wsl.exe -l -v` (Windows) | VERSION 2 |
| Claude Code | **WSL** | `claude --version` | 로그인까지 완료 |
| Node.js (npx 포함) | **Windows** | `cmd.exe /c "node -v && npx -v"` | LTS 권장. 작성자 환경: Node v24.16 / npm 11.13 |
| Google Chrome | **Windows** | `ls "/mnt/c/Program Files/Google/Chrome/Application/chrome.exe"` | 안정(stable) 채널 |
| WSL interop | WSL | `cmd.exe /c ver` | 기본값 ON |

> ⚠️ **Node.js는 WSL이 아니라 Windows에 설치해야 합니다.** WSL에 node가 있어도 이 방식에는 쓰이지 않습니다.

준비물 점검 스크립트: [`scripts/check-env.sh`](scripts/check-env.sh)

```bash
bash scripts/check-env.sh
```

---

## 3. 설치 절차

### 3-1. Windows에 Node.js 설치

- https://nodejs.org 에서 **LTS** 설치 프로그램(.msi)을 받아 설치합니다. 또는 PowerShell에서:

  ```powershell
  winget install OpenJS.NodeJS.LTS
  ```

- 설치 후 **WSL 터미널을 새로 열고**(PATH 반영) 확인합니다.

  ```bash
  cmd.exe /c "node -v && npx -v"
  ```

  `UNC 경로는 지원되지 않습니다…` 같은 경고가 한 줄 먼저 나올 수 있습니다(한글 Windows에서는 글자가 깨져 보이기도 합니다). [7-2](#7-2-unc-경로-경고는-무시해도-됩니다)에서 설명하듯 **무시해도 됩니다.**

### 3-2. Windows에 Chrome 설치

이미 쓰고 있다면 그대로 사용합니다. MCP는 **평소 쓰는 Chrome 프로필을 건드리지 않고** 전용 프로필로 따로 띄웁니다.

### 3-3. (첫 실행 전 권장) 패키지 미리 받아 두기

첫 실행 때 `npx`가 패키지를 내려받느라 시간이 걸려, Claude Code가 연결 실패로 판단할 수 있습니다. 한 번 미리 받아 둡니다.

```bash
cd /mnt/c && cmd.exe /c "npx -y chrome-devtools-mcp@latest --version"
```

> 회사망에서 npm이 막혀 있으면 이 단계에서 실패합니다. Windows 쪽 npm에 사내 프록시/레지스트리를 설정하세요(`npm config set proxy ...`, `npm config set registry ...`).

### 3-4. Claude Code에 MCP 등록 (WSL에서)

```bash
claude mcp add -s user chrome-devtools -- cmd.exe /c npx -y chrome-devtools-mcp@latest
```

- `-s user` : 이 PC의 **모든 프로젝트**에서 사용 (`~/.claude.json`에 저장)
- 특정 프로젝트에서만 쓰려면 `-s project`(팀 공유용 `.mcp.json`에 저장)나 `-s local`로 바꿉니다.
- `--` 뒤가 실제 실행 명령입니다. 옵션을 붙이려면 맨 뒤에 이어 씁니다([6장](#6-옵션-붙이기)).

---

## 4. 연결 확인

```bash
claude mcp get chrome-devtools
```

정상 예시:

```
chrome-devtools:
  Scope: User config (available in all your projects)
  Status: ✔ Connected
  Type: stdio
  Command: cmd.exe
  Args: /c npx -y chrome-devtools-mcp@latest
```

Claude Code 안에서는 `/mcp` 를 입력해 `chrome-devtools` 가 **connected** 인지 볼 수 있습니다.

> 등록 직후 이미 열려 있던 Claude Code 세션에는 반영되지 않습니다. **Claude Code를 새로 시작**하세요.

---

## 5. 실행 · 사용 방법

따로 실행할 것은 없습니다. Claude Code를 켜고 **브라우저 작업을 말로 요청**하면, 첫 도구 호출 때 Windows에 Chrome 창이 뜹니다.

```bash
cd ~/my-project
claude
```

요청 예시:

```text
https://example.com 열어서 페이지 구조를 스냅샷으로 보여줘
```

```text
http://localhost:3000 로그인 페이지에서 콘솔 에러와 실패한 네트워크 요청을 찾아줘
```

```text
이 페이지 성능 트레이스 떠서 LCP가 느린 원인을 분석해줘
```

```text
지금 Chrome에 떠 있는 탭 목록 보여주고, 두 번째 탭으로 전환해줘
```

자주 쓰는 도구:

| 분류 | 도구 |
|---|---|
| 탭 · 이동 | `list_pages` `new_page` `select_page` `navigate_page` `close_page` |
| 화면 읽기 | `take_snapshot`(접근성 트리, 텍스트) `take_screenshot`(이미지) |
| 입력 | `click` `fill` `fill_form` `hover` `press_key` `drag` `upload_file` `handle_dialog` |
| 디버깅 | `list_console_messages` `list_network_requests` `get_network_request` `evaluate_script` |
| 성능 | `performance_start_trace` `performance_stop_trace` `performance_analyze_insight` `lighthouse_audit` |
| 에뮬레이션 | `emulate` `resize_page` |

> 💡 화면 내용을 읽을 때는 **`take_snapshot`(텍스트)** 이 스크린샷보다 가볍고 정확합니다. 스크린샷은 레이아웃 확인용으로 쓰세요.

### 로그인이 필요한 사이트

MCP가 띄운 Chrome은 **전용 프로필**이라 평소 로그인 정보가 없습니다. 뜬 창에서 **사람이 직접 로그인**한 뒤 이어서 작업을 요청하세요. 전용 프로필은 기본적으로 유지되므로(Windows `%USERPROFILE%\.cache\chrome-devtools-mcp\` 아래) 다음에도 로그인 상태가 남아 있을 수 있습니다.

---

## 6. 옵션 붙이기

등록 명령 맨 뒤에 붙입니다. 바꾸려면 지우고 다시 등록합니다.

```bash
claude mcp remove chrome-devtools -s user
claude mcp add -s user chrome-devtools -- cmd.exe /c npx -y chrome-devtools-mcp@latest --isolated --no-usage-statistics
```

| 옵션 | 효과 |
|---|---|
| `--isolated` | 매번 **임시 프로필**로 실행하고 종료 시 삭제 (로그인 · 쿠키가 남지 않음) |
| `--headless` | 창 없이 실행 |
| `--viewport 1280x720` | 시작 창 크기 |
| `--channel canary` | Chrome Canary/Beta/Dev 사용 |
| `--no-usage-statistics` | Google 사용 통계 전송 끄기 (회사 환경 권장) |
| `--redactNetworkHeaders` | 네트워크 헤더 중 민감한 값을 가려서 반환 |
| `--idleTimeout 30m` | 30분 동안 호출이 없으면 Chrome 닫기(다음 호출 때 자동 재실행) |
| `--autoConnect` | 새로 띄우지 않고 **이미 켜 둔 내 Chrome**(144+)에 연결. Chrome에서 `chrome://inspect/#remote-debugging` 으로 원격 디버깅을 먼저 켜야 함 |

전체 옵션 확인:

```bash
cd /mnt/c && cmd.exe /c "npx -y chrome-devtools-mcp@latest --help"
```

---

## 7. 알아둘 점 · 제약

### 7-1. 파일로 저장하는 기능은 WSL 경로를 못 씁니다

MCP 서버가 Windows 프로세스라서 `/home/...` 같은 WSL 경로를 모릅니다. 스냅샷 · 스크린샷을 **파일로 저장(filePath)** 하라고 하면 `not within workspace roots` 같은 오류가 날 수 있습니다.

- 기본은 **파일 저장 없이 결과를 바로 받아서** 쓰면 됩니다(Claude Code가 내용을 직접 봅니다).
- 꼭 파일이 필요하면 MCP에 Windows 폴더를 허용하고(`--workspace=C:\\Users\\<사용자>\\mcp-out`), WSL에서는 `/mnt/c/Users/<사용자>/mcp-out` 으로 읽는 방법을 시도해 볼 수 있습니다. *(작성자 환경에서는 미검증)*

### 7-2. UNC 경로 경고는 무시해도 됩니다

WSL 폴더에서 `cmd.exe` 를 실행하면 현재 폴더가 `\\wsl.localhost\...` 라서 cmd가 "UNC 경로 미지원, Windows 폴더를 기본값으로 사용" 경고를 냅니다. 작업 폴더만 바뀔 뿐 MCP 통신(stdio)에는 영향이 없습니다.

### 7-3. 에이전트가 조종하는 브라우저입니다

- 업무 계정으로 로그인한 상태라면, Claude가 그 권한으로 클릭 · 입력할 수 있다는 뜻입니다. **저장 · 승인 · 삭제 같은 버튼은 누르지 말라고 명시**하거나, 읽기 전용 분석만 시키세요.
- 비밀번호 입력은 사람이 직접 하는 것을 권장합니다.
- `evaluate_script` 로 페이지에서 JavaScript를 실행할 수 있습니다. 필요 없으면 `--no-javascript-evaluation` 으로 끌 수 있습니다.

### 7-4. Windows ↔ WSL 동시 사용

같은 PC의 Windows용 Claude Code(또는 다른 MCP 클라이언트)에서도 chrome-devtools-mcp를 쓰면 같은 전용 프로필을 두고 충돌할 수 있습니다. 한쪽만 쓰거나, 한쪽에 `--isolated` 를 붙이세요.

---

## 8. 문제 해결

| 증상 | 원인 · 해결 |
|---|---|
| `cmd.exe: command not found` | WSL interop가 꺼졌거나 Windows PATH가 빠짐. `/etc/wsl.conf` 에 아래를 넣고 PowerShell에서 `wsl --shutdown` 후 재시작<br>`[interop]`<br>`enabled=true`<br>`appendWindowsPath=true` |
| `'npx'은(는) 내부 또는 외부 명령…이 아닙니다` | Windows에 Node.js 미설치 또는 PATH 미반영. 설치 후 **WSL 터미널 새로 열기** |
| `/mcp` 에서 failed / 타임아웃 | 첫 실행 다운로드가 오래 걸림 → [3-3](#3-3-첫-실행-전-권장-패키지-미리-받아-두기) 실행 후 Claude Code 재시작 |
| npm 다운로드 실패 (회사망) | Windows npm에 프록시/사내 레지스트리 설정 |
| Chrome이 안 뜨거나 "이미 사용 중" | 이전 세션의 Chrome/node가 남아 있음. 작업 관리자에서 chrome-devtools-mcp 프로필 Chrome과 node.exe 종료 후 재시도 (또는 `--isolated`) |
| 도구는 보이는데 페이지 조작이 안 됨 | `list_pages` 로 대상 탭 확인 → `select_page` 로 선택 |
| 보안 프로그램이 차단 | 사내 EDR/백신 정책 확인 (원격 디버깅 · 자동화 Chrome 차단 여부) |

로그가 필요하면 `--logFile C:\\Users\\<사용자>\\mcp.log` 를 붙이고 `NODE_DEBUG=*` 환경 변수를 설정하세요.

---

## 9. 다른 방법과 비교

| | **이 가이드 (Windows 쪽 MCP)** | WSL 쪽 MCP + 원격 디버깅 포트 | WSL 안 Linux Chrome |
|---|---|---|---|
| 실행 위치 | MCP · Chrome 모두 Windows | MCP는 WSL, Chrome은 Windows | 모두 WSL |
| 네트워크 설정 | 불필요 | mirrored 네트워킹 또는 포트 포워딩 필요 | 불필요 |
| Chrome 실행 | MCP가 자동 실행 | `--remote-debugging-port=9222` 로 **사람이 직접** 실행 | MCP가 자동 실행 |
| 화면 | Windows 창 | Windows 창 | WSLg 창 (한글 입력 · 폰트 · HiDPI 이슈 가능) |
| 추천 | ✅ 대부분의 경우 | 이미 켜 둔 Chrome에 붙어야 할 때 | Windows Chrome을 쓸 수 없을 때 |

> 이미 켜 둔 내 Chrome에 붙고 싶다면, 네트워크를 바꾸지 말고 먼저 6장의 `--autoConnect` 를 검토하세요. MCP가 Windows에 있으니 Windows의 localhost 그대로 연결됩니다.

---

## 10. 제거

```bash
claude mcp remove chrome-devtools -s user
```

전용 프로필까지 지우려면 Windows에서 `%USERPROFILE%\.cache\chrome-devtools-mcp` 폴더를 삭제합니다.

---

## 참고

- Chrome DevTools MCP: https://github.com/ChromeDevTools/chrome-devtools-mcp
- Claude Code MCP 문서: https://docs.claude.com/en/docs/claude-code/mcp
- WSL interop: https://learn.microsoft.com/windows/wsl/filesystems#run-windows-tools-from-linux

검증 환경: Windows 11 · WSL2 Ubuntu (NAT 모드) · Claude Code 2.1.346 · Windows Node v24.16.0 · chrome-devtools-mcp@latest (2026-12)

## License

MIT
