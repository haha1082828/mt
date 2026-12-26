# al_nome_aliado <nome>: o nome (linha inteira) esta em allies.txt?
al_nome_aliado() {
    [ -n "$1" ] && grep -q -x -F -- "$1" "$TMP/allies.txt" 2>/dev/null
}
# al_alvo_aliado <html>: o alvo atual e aliado (por nome ou por cla)?
al_alvo_aliado() {
    _aa_n=`grep -o -E '([[:upper:]][[:lower:]]{0,15}( [[:upper:]][[:lower:]]{0,13})?)[[:space:]][^[:alnum:]]s' "$1" 2>/dev/null | sed -n 's,\ [<]s,,;s,\ ,_,;2p'`
    al_nome_aliado "$_aa_n" && return 0
    _aa_c=`cat CLAN 2>/dev/null`
    [ -n "$_aa_c" ] && grep -q -F -- "$_aa_c" "$TMP/callies.txt" 2>/dev/null
}

altars_fight() {
  cd "$TMP" || return 1
  apply_event altars
  LA=4
  echo "25" > HPER
  echo "15" > RPER
  rm -f FULL

  cf_access() {
    local html="$TMP/src.html"
    [ -f "$html" ] || return 1
    
    # Extrações consolidadas mantendo os mesmos destinos originais
    grep -o -E '(/[a-z]+/[a-z]{0,4}at[a-z]{0,3}k/?[?]r[=][0-9]+)' "$html" | sed -n 1p > ATK 2>/dev/null
    grep -o -E '(/[a-z]+/at[a-z]{0,3}k[a-z]{3,6}/?[?]r[=][0-9]+)' "$html" | sed -n 1p > ATKRND 2>/dev/null
    grep -o -E '(/altars/dodge/?[?]r[=][0-9]+)' "$html" | sed -n 1p > DODGE 2>/dev/null
    grep -o -E '(/altars/heal/?[?]r[=][0-9]+)' "$html" | sed -n 1p > HEAL 2>/dev/null
    grep -o -E '([[:upper:]][[:lower:]]{0,20}( [[:upper:]][[:lower:]]{0,17})?)[[:space:]]\(' "$html" | sed -n 's,\ [(],,;s,\ ,_,;2p' > CLAN 2>/dev/null
    grep -o -E "(hp)[^A-Za-z0-9]{1,4}[0-9]{1,6}" "$html" | grep -o -E '[0-9]+' | head -n 1 > HP 2>/dev/null
    grep -o -E "(nbsp)[^A-Za-z0-9]{1,2}[0-9]{1,6}" "$html" | grep -o -E '[0-9]+' | head -n 1 > HP2 2>/dev/null
    
    if [ ! -s FULL ]; then
      cat HP > FULL 2>/dev/null
    fi

    read -r ush < HP 2>/dev/null
    read -r rper < RPER 2>/dev/null
    read -r full < FULL 2>/dev/null
    read -r hper < HPER 2>/dev/null

    awk -v ush="${ush:-0}" -v rper="${rper:-0}" 'BEGIN { printf "%.0f", ush * rper / 100 + ush }' > RHP
    awk -v ush="${full:-0}" -v hper="${hper:-0}" 'BEGIN { printf "%.0f", ush * hper / 100 }' > HLHP

    if grep -q -o '/dodge/' "$html"; then
      sessao_marcar
      printf "Em batalha - HP: %s\n" "${ush:-0}"
    else
      echo 1 > BREAK_LOOP
      printf "Battle over!\n"
      sleep 2s
    fi
  }

  cf_access
  : > BREAK_LOOP; cat HP > old_HP
  FIRST_DODGE=1
  FIRST_HEAL=1
  echo $(($(date +%s) - 20)) > last_dodge
  echo $(($(date +%s) - 90)) > last_heal
  echo $(($(date +%s) - LA)) > last_atk

  FIGHT_BREAK=$(($(date +%s) + 600))
  until [ -s "BREAK_LOOP" ] || [ "$(date +%s)" -gt "$FIGHT_BREAK" ]; do
    cf_access
    if ! grep -q -o 'txt smpl grey' "$TMP/src.html" && \
       ([ "$FIRST_DODGE" -eq 1 ] || { [ "$(($(date +%s) - $(cat last_dodge)))" -gt 20 ] && [ "$(($(date +%s) - $(cat last_dodge)))" -lt 300 ]; }) && \
       awk -v ush="$(cat HP)" -v oldhp="$(cat old_HP)" 'BEGIN { exit !(ush < oldhp) }'; then
      (
        run_curl_exec "${URL}$(cat DODGE)" > "$TMP/src.html"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      cat HP > old_HP; date +%s > last_dodge
      FIRST_DODGE=0

    elif awk -v ush="$(cat HP)" -v hlhp="$(cat HLHP)" 'BEGIN { exit !(ush < hlhp) }' && \
         ([ "$FIRST_HEAL" -eq 1 ] || { [ "$(($(date +%s) - $(cat last_heal)))" -gt 90 ] && [ "$(($(date +%s) - $(cat last_heal)))" -lt 300 ]; }); then
      (
        run_curl_exec "${URL}$(cat HEAL)" > "$TMP/src.html"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      cat HP > old_HP
      date +%s > last_heal
      FIRST_HEAL=0

    elif awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }' && \
         ! grep -q -o 'txt smpl grey' "$TMP/src.html" && \
         awk -v rhp="$(cat RHP)" -v enh="$(cat HP2)" 'BEGIN { exit !(rhp < enh) }' || \
         awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }' && \
         ! grep -q -o 'txt smpl grey' "$TMP/src.html" && \
         [ -s ATKRND ] && al_trocar "$TMP/src.html"; then
      (
        run_curl_exec "${URL}$(cat ATKRND)" > "$TMP/src.html"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      date +%s > last_atk

    elif awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }'; then
      (
        run_curl_exec "${URL}$(cat ATK)" > "$TMP/src.html"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      date +%s > last_atk
    else
      (
        run_curl_exec "${URL}/altars" > "$TMP/src.html"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      sleep 1s
    fi
  done

  unset cf_access _random FIRST_DODGE FIRST_HEAL
  func_unset
  apply_event altars
  printf "Altars ok\n"
  sleep 10s
  [ -t 1 ] && clear
}

altars_start() {
    al_alvos_carregar 2>/dev/null
  case `date +%H:%M` in
  (13:5[5-9]|20:5[5-9])
    fetch_page "/altars/?close=reward" "$TMP/src.html"
    fetch_page "/altars/enterFight" "$TMP/src.html"
    printf "Ancient Altars will be started...\n"

    until (case `date +%M` in (55|56|57|58|59) exit 1;; esac); do
      sleep 2
    done

    fetch_page "/altars/enterFight" "$TMP/src.html"
    printf "Altars will be started...\n"
    link_acao "$TMP/src.html" altars > "$TMP/ACCESS" 2>/dev/null
    printf " Entering...\n"
    printf " Waiting...\n"
    BREAK=$(($(date +%s) + 30))
    until grep -q -o 'altars/dodge/' "$TMP/ACCESS" || [ "$(date +%s)" -gt "$BREAK" ]; do
      printf "%s\n ...\n%s\n" "$URL" "`cat "$TMP/ACCESS"`"
      fetch_page "/altars" "$TMP/src.html"
      link_acao "$TMP/src.html" altars > "$TMP/ACCESS" 2>/dev/null
      sleep 3
    done
    altars_fight
    ;;
  esac
}
