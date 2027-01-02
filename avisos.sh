#!/usr/bin/env bash
# Publicacao automatica pelo Buffer (desde 26/12/2026). So o canal de acompanhamento (dono) recebe avisos; quem postava a mao nao recebe mais.
# push: se existir kit/aviso.txt (linha 1 = titulo, resto = texto), envia na hora, sem repetir o mesmo titulo no dia
# schedule (18h): avisa so se o kit de hoje nao chegou ao site ou nao foi confirmado | manual: aviso de teste
set -euo pipefail
export TZ=America/Sao_Paulo
HOJE=$(date +%F); DATA=$(cat kit/data.txt); CANAL_OK=$(tr -d '[:space:]' < canal.txt); N="${NTFY:-https://ntfy.sh}"
enviar(){ # titulo texto
  jq -n --arg t "$CANAL_OK" --arg ti "$1" --arg m "$2" --arg c "$SITE" \
   '{topic:$t,title:$ti,message:$m,click:$c,priority:4,actions:[{action:"view",label:"Ver postagens",url:$c}]}' |
  curl -fsS -m 25 --retry 3 --retry-all-errors -H 'Content-Type: application/json' -d @- "$N/" >/dev/null; }
case "$EVENTO" in
 push)
  [ "$DATA" = "$HOJE" ] || { echo "kit nao e de hoje"; exit 0; }
  [ -s kit/aviso.txt ] || { echo "sem aviso neste envio"; exit 0; }
  T=$(head -1 kit/aviso.txt); M=$(tail -n +2 kit/aviso.txt)
  ja=$(curl -fsS -m 25 --retry 3 --retry-all-errors "$N/$CANAL_OK/json?poll=1&since=all" | jq -rs --arg t "$T" --argjson ini "$(date -d "$HOJE 00:00" +%s)" '[.[]|select(.title==$t and .time>=$ini)]|length' || echo 0)
  ja=${ja##*$'\n'}; if [ "${ja:-0}" -gt 0 ]; then echo "aviso de hoje ja existe"; exit 0; fi
  enviar "$T" "$M"; echo "aviso enviado: $T";;
 schedule)
  if [ "$DATA" != "$HOJE" ]; then enviar "Sem kit hoje" "O kit de hoje nao chegou ao site e pode nao ter sido agendado no Instagram."
  elif [ ! -s kit/aviso.txt ]; then enviar "Kit sem confirmação" "O kit de hoje esta no site, mas o agendamento no Instagram nao foi confirmado."
  else echo "tudo certo"; fi;;
 *) enviar "Teste de aviso" "Funcionou. Toque para ver as postagens.";;
esac
