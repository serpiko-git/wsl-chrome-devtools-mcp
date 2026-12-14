#!/usr/bin/env bash
# WSL Claude Code + Windows Chrome DevTools MCP 준비물 점검
# 사용: bash scripts/check-env.sh

ok()   { printf '  \033[32m[OK]\033[0m %s\n' "$1"; }
ng()   { printf '  \033[31m[NG]\033[0m %s\n' "$1"; FAIL=1; }
info() { printf '  \033[36m[..]\033[0m %s\n' "$1"; }
FAIL=0

# cmd.exe 를 Windows 폴더에서 실행해 UNC 경고를 피함
win() { (cd /mnt/c 2>/dev/null && cmd.exe /c "$1" 2>/dev/null | tr -d '\r'); }

echo "1) WSL"
if grep -qi microsoft /proc/version 2>/dev/null; then ok "WSL 환경"; else ng "WSL이 아닌 것 같습니다"; fi

echo "2) WSL interop (cmd.exe)"
if command -v cmd.exe >/dev/null 2>&1; then ok "cmd.exe 실행 가능"; else ng "cmd.exe 없음 → /etc/wsl.conf [interop] enabled=true, appendWindowsPath=true 후 wsl --shutdown"; fi

echo "3) Windows Node.js / npx"
NODE_V=$(win "node -v")
NPX_V=$(win "npx -v")
if [[ "$NODE_V" == v* ]]; then ok "Windows node $NODE_V"; else ng "Windows에 node 없음 → Windows에 Node.js LTS 설치 후 WSL 터미널 재시작"; fi
if [[ -n "$NPX_V" && "$NPX_V" != *"'"* ]]; then ok "Windows npx $NPX_V"; else ng "Windows npx 없음"; fi

echo "4) Windows Chrome"
CHROME=""
for p in "/mnt/c/Program Files/Google/Chrome/Application/chrome.exe" \
         "/mnt/c/Program Files (x86)/Google/Chrome/Application/chrome.exe"; do
  [[ -f "$p" ]] && CHROME="$p"
done
if [[ -z "$CHROME" ]]; then
  WINUSER=$(win "echo %USERNAME%")
  p="/mnt/c/Users/$WINUSER/AppData/Local/Google/Chrome/Application/chrome.exe"
  [[ -f "$p" ]] && CHROME="$p"
fi
if [[ -n "$CHROME" ]]; then ok "Chrome: $CHROME"; else ng "Windows Chrome을 찾지 못함"; fi

echo "5) Claude Code (WSL)"
if command -v claude >/dev/null 2>&1; then ok "$(claude --version 2>/dev/null)"; else ng "WSL에 claude 없음"; fi

echo "6) MCP 등록 상태"
if command -v claude >/dev/null 2>&1; then
  OUT=$(claude mcp get chrome-devtools 2>&1)
  if echo "$OUT" | grep -q "Connected"; then ok "chrome-devtools 연결됨"
  elif echo "$OUT" | grep -qi "not found\|No MCP server"; then info "아직 등록 안 됨 → README 3-4 실행"
  else info "등록돼 있지만 연결 안 됨:"; echo "$OUT" | sed 's/^/      /'
  fi
fi

echo
if [[ $FAIL -eq 0 ]]; then echo "준비 완료"; else echo "위의 [NG] 항목을 먼저 해결하세요"; exit 1; fi
