#!/bin/bash
# bot_play.sh — لاعب مكتوب بالكود: تجربة كاملة للعبة من غير تليفون.
# اللعبة بتشتغل على شاشة افتراضية، البوت بيدّي InputEvent حقيقية (لمس على أزرار الـHUD
# + دراج جويسستيك + دراج نظر) بترتيب معروف، وبيصوّر كادر قبل وبعد كل خطوة.
# البوابة هنا بتحكم على كل خطوة برقم — أي خطوة مابتعملش تغيير أكبر من ضجيج الفريم = الرن فاشل.
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
DISP=${SHOT_DISPLAY:-:99}
mkdir -p /tmp/run-out
LOG=/tmp/bot.log
EXPECT=7

OGG=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c oggvorbisstr || true)
SCN=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c '\.scn$' || true)
echo "IMPORT_CHECK oggvorbisstr=$OGG scenes=$SCN"
[ "${OGG:-0}" -gt 0 ] && [ "${SCN:-0}" -gt 0 ] || { echo "IMPORT_CHECK FAIL — شجرة مش مستوردة"; exit 1; }

Xvfb "$DISP" -screen 0 2560x1200x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 2
export DISPLAY="$DISP"
# ٣٠-١٢: الرن الأول للبوت عاش ٦٣٨ ثانية بلا فريم واحد — يعني Godot مالقاش شاشة ونزل على
# درايفر headless من غير ما يقول. بنتأكد الشاشة شغالة الأول، وبنثبّت --display-driver x11
# عشان لو مافيش شاشة الرن يفشل بصوت عالي بدل ما يشتغل أعمى ويقول «الخطوات فشلت».
DISP_OK=0
if command -v xdpyinfo >/dev/null 2>&1; then
  for i in 1 2 3; do
    if xdpyinfo -display "$DISP" >/dev/null 2>&1; then DISP_OK=1; break; fi
    sleep 1
  done
  echo "DISPLAY_CHECK display=$DISP xdpyinfo=$DISP_OK xvfb_pid=$XPID"
  if [ "$DISP_OK" != "1" ]; then
    echo "DISPLAY_CHECK FAIL — مفيش شاشة على $DISP (Godot كان هينزل headless ويقعد ١٠ دقايق بلا فريم)"
    tail -5 /tmp/xvfb.log
    kill "$XPID" 2>/dev/null || true
    exit 1
  fi
else
  kill -0 "$XPID" 2>/dev/null && DISP_OK=1
  echo "DISPLAY_CHECK display=$DISP xdpyinfo=missing xvfb_alive=$DISP_OK"
fi
echo "RUN bot renderer=opengl3 display=$DISP res=844x390"
timeout 780 "$G" --path "$PROJ" --display-driver x11 --rendering-driver opengl3 --resolution 844x390 \
  -- --mode=solo --perf --bot --touch --seed=12345 > "$LOG" 2>&1
RC=$?
echo "BOT_WALL rc=$RC"
# أي كلام من المحرك عن الشاشة/الدرايفر — أول حاجة تتقرا في اللوج
grep -aiE 'DisplayServer|Unable to create|Video driver|OpenGL API|fallback' "$LOG" | head -4 || true
kill "$XPID" 2>/dev/null || true

echo "== البوت =="
grep -aE '^BOT_ARMED |^BOT_GAME |^BOT_NOISE |^BOT_INPUT |^BOT_BEGIN |^BOTSTEP |^BOT_WALK |^BOT_SUMMARY |^BOT_DONE |^BOT_ABORT |^BOT_TIMEOUT ' "$LOG" | head -60
echo "== أرقام اللعبة اللي البوت استند عليها =="
grep -aE 'PLANE drop_at_s=|CHUTE_OPEN |CHUTE_SHOW who=(Player|player)|LANDED .*who=Player|FIRST60_GRANT |SHOT |PICKUP_CANDIDATES |FIRE_REJECT ' "$LOG" | head -25
echo "== الكوادر =="
ls -l /tmp/run-out/bot_*.png 2>/dev/null | awk '{print "FRAME", $5, $9}' | head -30
echo "BOT_FRAMES $(ls -1 /tmp/run-out/bot_*.png 2>/dev/null | wc -l)"
if [ "$RC" != "0" ]; then echo "BOT_TAIL:"; tail -8 "$LOG" | cut -c1-220; fi

FAIL=0

# ١) أخطاء تصريف = الرن فاشل (نفس بوابة frames4)
N=$(grep -acE 'Parse Error|Compilation failed|Failed to load script' "$LOG" 2>/dev/null); N=${N:-0}
echo "GATE_ERRORS n=$N"
if [ "$N" -gt 0 ]; then grep -aE 'Parse Error|Compilation failed|Failed to load script' "$LOG" | head -5; FAIL=1; fi

# ٢) البوت لازم يكون اتسلّح وشاف اللعبة — وإلا مفيش قياس أصلًا
if ! grep -aq '^BOT_GAME ' "$LOG"; then echo "BOTGATE FAIL — البوت مالقاش اللعبة/الـHUD"; FAIL=1; fi
if ! grep -aq '^BOT_NOISE ' "$LOG"; then echo "BOTGATE FAIL — مفيش أرضية ضجيج مقاسة"; FAIL=1; fi

# ٣) كل خطوة لازم تكون ok=1 — وعددها لازم يبقى $EXPECT
STEPS=$(grep -ac '^BOTSTEP ' "$LOG" 2>/dev/null); STEPS=${STEPS:-0}
BAD=$(grep -a '^BOTSTEP ' "$LOG" 2>/dev/null | grep -c ' ok=0' || true); BAD=${BAD:-0}
echo "BOTGATE steps=$STEPS expected=$EXPECT failing=$BAD"
if [ "$STEPS" -ne "$EXPECT" ]; then echo "BOTGATE FAIL — عدد الخطوات $STEPS مش $EXPECT"; FAIL=1; fi
if [ "$BAD" -gt 0 ]; then grep -a '^BOTSTEP ' "$LOG" | grep ' ok=0'; FAIL=1; fi

# ٤) الملخص: pass=$EXPECT fail=0
SUM=$(grep -a '^BOT_SUMMARY ' "$LOG" | tail -1)
echo "BOTGATE summary=[${SUM:-none}]"
case "$SUM" in
  *"pass=$EXPECT fail=0"*) : ;;
  *) echo "BOTGATE FAIL — الملخص مش pass=$EXPECT fail=0"; FAIL=1 ;;
esac

# ٥) كل خطوة لازم يكون ليها كادر بعد بحجم حقيقي (الصورة نفسها مش بس الرقم)
for i in $(seq 1 "$EXPECT"); do
  n=$(ls -1 /tmp/run-out/bot_step${i}_*_after.png 2>/dev/null | head -1)
  if [ -z "$n" ]; then echo "BOTGATE FAIL — كادر الخطوة $i ناقص"; FAIL=1
  else
    sz=$(stat -c%s "$n"); echo "BOTGATE frame step=$i bytes=$sz $(basename "$n")"
    [ "$sz" -gt 1000 ] || { echo "BOTGATE FAIL — كادر الخطوة $i صغير ($sz)"; FAIL=1; }
  fi
done

if ! grep -aq '^BOT_DONE ' "$LOG"; then echo "BOTGATE FAIL — مفيش BOT_DONE (البوت ماخلّصش)"; FAIL=1; fi

if [ "$FAIL" -ne 0 ]; then echo "BOTGATE FAIL — التجربة مش ناجحة"; exit 1; fi
echo "BOTGATE PASS — $EXPECT خطوات، كل واحدة غيّرت الكادر برقم فوق الضجيج، والملخص pass=$EXPECT fail=0"
exit 0
