# ── Clas alvo (Torneio de clas e Coliseu do cla). Separado dos aliados ──
# IDs: ~/.twm/clas_alvo.txt   Nomes: $TMP/alvos.txt
al_alvos_carregar() {
    # so copia a lista gravada pela opcao "r" do menu; nao acessa o jogo
    echo 0 > "$TMP/alvo_trocas"
    if [ -s "$HOME/.twm/alvos_nomes.txt" ]; then
        cp "$HOME/.twm/alvos_nomes.txt" "$TMP/alvos.txt"
        printf "Alvos: %s nomes\n" "$(grep -c . "$TMP/alvos.txt")"
    else
        rm -f "$TMP/alvos.txt"
    fi
}
# 0 = trocar de alvo. Aliado sempre troca; fora do cla alvo troca ate 3 vezes
al_trocar() {
    al_alvo_aliado "$1" && return 0
    [ -s "$TMP/alvos.txt" ] || return 1
    _av_nome=`grep -o -E '([[:upper:]][[:lower:]]{0,15}( [[:upper:]][[:lower:]]{0,13})?)[[:space:]][^[:alnum:]]s' "$1" 2>/dev/null | sed -n 's,\ [<]s,,;s,\ ,_,;2p'`
    [ -n "$_av_nome" ] || return 1
    if grep -q -x -F -- "$_av_nome" "$TMP/alvos.txt"; then echo 0 > "$TMP/alvo_trocas"; return 1; fi
    _av_n=`cat "$TMP/alvo_trocas" 2>/dev/null`
    case "$_av_n" in ''|*[!0-9]*) _av_n=0 ;; esac
    if [ "$_av_n" -ge 3 ]; then echo 0 > "$TMP/alvo_trocas"; return 1; fi
    echo $((_av_n + 1)) > "$TMP/alvo_trocas"
}

clanfight_fight() {
  cd "$TMP" || return 1
  LA=4
  HPER=25
  RPER=15
  
  rm -f "$TMP/FULL"

cf_access() {
    local src="$TMP/SRC"
    [ -f "$src" ] || return 1
    grep -o -E '(/[a-z]+/[a-z]{0,4}at[a-z]{0,3}k/?[?]r[=][0-9]+)' "$src" | sed -n '1p' > ATK 2>/dev/null
    grep -o -E '(/[a-z]+/at[a-z]{0,3}k[a-z]{3,6}/?[?]r[=][0-9]+)' "$src" | sed -n 1p > ATKRND 2>/dev/null
    grep -o -E '(/clanfight/dodge/?[?]r[=][0-9]+)' "$src" | sed -n 1p > DODGE 2>/dev/null
    grep -o -E '(/clanfight/heal/?[?]r[=][0-9]+)' "$src" | sed -n 1p > HEAL 2>/dev/null
    grep -o -E '(/clanfight/grass/?[?]r[=][0-9]+)' "$src" > GRASS 2>/dev/null
    grep -o -E '([[:upper:]][[:lower:]]{0,20}( [[:upper:]][[:lower:]]{0,17})?)[[:space:]]\(' "$src" | sed -n 's,\ [(],,;s,\ ,_,;2p' > CLAN 2>/dev/null
    grep -o -E "(hp)[^A-Za-z0-9]{1,4}[0-9]{1,6}" "$src" | grep -o -E '[0-9]+' | head -n 1 > HP 2>/dev/null
    grep -o -E "(nbsp)[^A-Za-z0-9]{1,2}[0-9]{1,6}" "$src" | grep -o -E '[0-9]+' | head -n 1 > HP2 2>/dev/null

    if [ ! -s "$TMP/FULL" ]; then
      cat HP > "$TMP/FULL" 2>/dev/null
    fi

    read -r hp < HP 2>/dev/null
    read -r full < "$TMP/FULL" 2>/dev/null

    awk -v ush="${hp:-0}" -v rper="$RPER" 'BEGIN { printf "%.0f", ush * rper / 100 + ush }' > RHP
    awk -v ush="${full:-0}" -v hper="$HPER" 'BEGIN { printf "%.0f", ush * hper / 100 }' > HLHP

    if grep -q -o '/dodge/' "$src"; then
      sessao_marcar
      printf "Em batalha clanfight - HP: %s\n" "${hp:-0}"
    else
      echo 1 > BREAK_LOOP
      printf "Battle is over!\n"
      sleep 2s
    fi
  }

  cf_access
  > BREAK_LOOP
  cat HP > old_HP
  FIRST_DODGE=1
  FIRST_HEAL=1
  echo $(($(date +%s) - 20)) > last_dodge
  echo $(($(date +%s) - 90)) > last_heal
  echo $(($(date +%s) - LA)) > last_atk

  FIGHT_BREAK=$(($(date +%s) + 600))
  until [ -s "BREAK_LOOP" ] || [ "$(date +%s)" -gt "$FIGHT_BREAK" ]; do
    cf_access
    if ! grep -q -o 'txt smpl grey' "$TMP/SRC" && \
       ([ "$FIRST_DODGE" -eq 1 ] || { [ "$(($(date +%s) - $(cat last_dodge)))" -gt 20 ] && [ "$(($(date +%s) - $(cat last_dodge)))" -lt 300 ]; }) && \
       awk -v ush="$(cat HP)" -v oldhp="$(cat old_HP)" 'BEGIN { exit !(ush < oldhp) }'; then
      (
        run_curl_exec "${URL}$(cat DODGE)" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      cat HP > old_HP
      date +%s > last_dodge
      FIRST_DODGE=0

    elif awk -v ush="$(cat HP)" -v hlhp="$(cat HLHP)" 'BEGIN { exit !(ush < hlhp) }' && \
         ([ "$FIRST_HEAL" -eq 1 ] || { [ "$(($(date +%s) - $(cat last_heal)))" -gt 90 ] && [ "$(($(date +%s) - $(cat last_heal)))" -lt 300 ]; }); then
      (
        run_curl_exec "${URL}$(cat HEAL)" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      sleep 0.3s
      (
        run_curl_exec "${URL}$(cat GRASS)" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      cat HP > old_HP
      date +%s > last_heal
      FIRST_HEAL=0

    elif awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }' && \
         ! grep -q -o 'txt smpl grey' "$TMP/SRC" && \
         awk -v rhp="$(cat RHP)" -v enh="$(cat HP2)" 'BEGIN { exit !(rhp < enh) }' || \
         awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }' && \
         ! grep -q -o 'txt smpl grey' "$TMP/SRC" && \
         [ -s ATKRND ] && al_trocar "$TMP/SRC"; then
      (
        run_curl_exec "${URL}$(cat ATKRND)" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      date +%s > last_atk
      sleep 0.3s

    elif awk -v latk="$(($(date +%s) - $(cat last_atk)))" -v atktime="$LA" 'BEGIN { exit !(latk >= atktime) }'; then
      (
        run_curl_exec "${URL}$(cat ATK)" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      date +%s > last_atk
    else
      (
        run_curl_exec "${URL}/clanfight" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      cf_access
      sleep 1s
    fi
  done

  unset cf_access _random FIRST_DODGE FIRST_HEAL
  func_unset
  printf "ClanFight ok\n"
  sleep 10s
  [ -t 1 ] && clear
}

clanfight_start() {
    al_alvos_carregar 2>/dev/null
  [ "${FUNC_clan_fight:-y}" = "y" ] || return 0
  cd "$TMP" || return 1
  case `date +%H:%M` in
  10:5[5-9]|18:5[5-9])
    (
      run_curl_exec "$URL/clanfight/?close=reward" > "$TMP/SRC"
    ) </dev/null > /dev/null 2>&1 &
    time_exit 17
    (
      run_curl_exec "$URL/clanfight/enterFight" > "$TMP/SRC"
    ) </dev/null > /dev/null 2>&1 &
    time_exit 17
    printf "The clan tournament will be started...\n"
    while (case `date +%M:%S` in (59:[3-5][0-9]) exit 1;; esac); do
      sleep 3
    done
    (
      run_curl_exec "$URL/clanfight/enterFight" > "$TMP/SRC"
    ) </dev/null > /dev/null 2>&1 &
    time_exit 17
    link_acao "$TMP/SRC" clanfight > "$TMP/ACCESS" 2>/dev/null
    printf " Entering...\n"
    printf " Waiting...\n"
    BREAK=$(($(date +%s) + 60))
    until grep -q -o 'clanfight/dodge/' "$TMP/ACCESS" || [ "$(date +%s)" -gt "$BREAK" ]; do
      printf " ...\n%s\n" "`cat "$TMP/ACCESS"`"
      (
        run_curl_exec "${URL}/clanfight/" > "$TMP/SRC"
      ) </dev/null > /dev/null 2>&1 &
      time_exit 17
      link_acao "$TMP/SRC" clanfight > "$TMP/ACCESS" 2>/dev/null
      sleep 3
    done
    clanfight_fight
    ;;
  esac
}
