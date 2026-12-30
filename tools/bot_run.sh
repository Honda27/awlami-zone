#!/bin/bash
# bot_run.sh — استيراد على لفّات (نفس مسار build_apk) بعدين اللاعب، في رن واحد.
#
# ليه موجود: خطوة «Import (optional)» في run.yml بتعمل استيراد لفة واحدة، وده مقيس
# بـrss 15136 ميجا على رانر ١٦ جيجا ⇒ الهوست بيقتل الرامر (exit 143 + shutdown signal).
# فبنشغّل نفس اللفّات الأربعة اللي البناء بيعملها، وبعدها bot_play.sh مباشرة.
# الاستخدام من run.yml:  script=tools/bot_run.sh · import=false
set -uo pipefail
exec bash "$(dirname "$0")/build_apk.sh" bot
