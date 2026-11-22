#!/usr/bin/env bash
#
# Диагностика дисплея и окна киоска. Запускать от пользователя киоска:
#   DISPLAY=:0 ./scripts/display-info.sh

set -u

export DISPLAY="${DISPLAY:-:0}"
export XAUTHORITY="${XAUTHORITY:-${HOME}/.Xauthority}"

echo "== xrandr =="
if command -v xrandr >/dev/null 2>&1; then
    xrandr --current 2>&1 || true
else
    echo "xrandr не установлен"
fi

echo
echo "== dimensions =="
if command -v xdpyinfo >/dev/null 2>&1; then
    xdpyinfo 2>/dev/null | grep -E 'dimensions|resolution' || true
else
    echo "xdpyinfo не установлен"
fi

echo
echo "== X window tree =="
if command -v xwininfo >/dev/null 2>&1; then
    xwininfo -root -tree 2>/dev/null | head -60 || true
else
    echo "xwininfo не установлен"
fi

echo
echo "== chromium processes =="
ps -eo pid,args 2>/dev/null | grep '[c]hromium' | head -10 || true
