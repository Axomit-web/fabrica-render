#!/bin/bash
# Renderiza un tramo de fotogramas exactos de un episodio. Se ejecuta como el usuario "render".
# Uso: tramo.sh <dir del canal> <episodio, p. ej. episodes/liquid-paper/index.html> <query> <primer fotograma> <fotograma final (exclusivo)> <n.º de tramo> [fps]
# Deja en <dir>/../salida/: tramo_<k>.mp4, tramo_<k>.log, tramo_<k>.json (estado, tiempos, GPU, driver, WebGL, versiones)
set -u
export CHROME_PATH=/usr/local/bin/chrome-fabrica   # las sesiones ssh de Vast no siempre heredan el ENV de la imagen
DIR=$1; EP=$2; Q=$3; I0=$4; I1=$5; K=$6; FPS=${7:-30}
OUT=$(dirname "$DIR")/salida; mkdir -p "$OUT"
cd "$DIR" || exit 2
[ -e node_modules ] || ln -s /opt/fabrica/node_modules node_modules
T0=$(node -e "console.log(String($I0/$FPS))"); T1=$(node -e "console.log(String($I1/$FPS))")
WEBGL=$(node /opt/fabrica/sonda.mjs 2>&1 | tail -1)
GPU=$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null)
nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits -l 5 > "$OUT/gpu_$K.log" 2>&1 & NV=$!
A=$(date +%s)
node tools/render.mjs "$EP" --q "$Q" --out "$OUT/tramo_$K.mp4" --t0 "$T0" --t1 "$T1" --fps "$FPS" --crf 16 > "$OUT/tramo_$K.log" 2>&1
RC=$?
B=$(date +%s); kill $NV 2>/dev/null
N=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$OUT/tramo_$K.mp4" 2>/dev/null || echo 0)
GU=$(awk '{s+=$1;n++} END {if(n) printf "%.0f", s/n; else print 0}' "$OUT/gpu_$K.log")
node -e '
const [k,i0,i1,rc,n,a,b,gpu,webgl,gu]=process.argv.slice(1);
const fs=require("fs"); const v=fs.readFileSync("/opt/fabrica/VERSIONES","utf8").trim().split("\n");
const esperado=+i1-+i0;
console.log(JSON.stringify({tramo:+k,i0:+i0,i1:+i1,ok:+rc===0&&+n===esperado,rc:+rc,fotogramas:+n,esperados:esperado,
  segundos:+b-+a,s_por_fotograma:+n?+((+b-+a)/+n).toFixed(2):null,gpu,webgl,gpu_uso_medio:+gu,versiones:v}));
' "$K" "$I0" "$I1" "$RC" "$N" "$A" "$B" "$GPU" "$WEBGL" "$GU" > "$OUT/tramo_$K.json"
cat "$OUT/tramo_$K.json"
