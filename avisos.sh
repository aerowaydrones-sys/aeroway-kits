#!/usr/bin/env bash
# os dois canais (quem posta e acompanhamento) recebem os mesmos avisos
# push: agenda o aviso das 10h | schedule: as 18h cobra se nao houve "Ja postei" | manual: aviso de teste na hora
set -euo pipefail
export TZ=America/Sao_Paulo
HOJE=$(date +%F); DATA=$(cat kit/data.txt); CANAL_OK=$(tr -d '[:space:]' < canal.txt)
: "${CANAL_AVISO:?Falta o segredo CANAL_AVISO}"
enviar(){ # canal titulo texto [momento] ; todo aviso leva os botoes "Ja postei" (avisa o canal de acompanhamento) e "Abrir kit"
  jq -n --arg t "$1" --arg ti "$2" --arg m "$3" --arg c "$SITE" --arg d "${4:-}" --arg ok "https://ntfy.sh/$CANAL_OK" --arg b "${CORPO:-postado $HOJE}" \
   '{topic:$t,title:$ti,message:$m,click:$c,priority:4,actions:[{action:"http",label:"Já postei",url:$ok,method:"POST",headers:{Title:"Kit postado",Tags:"white_check_mark"},body:$b,clear:true},{action:"view",label:"Abrir kit",url:$c}]} + (if $d=="" then {} else {delay:$d} end)' |
  curl -fsS --retry 3 -H 'Content-Type: application/json' -d @- "${NTFY:-https://ntfy.sh}/" >/dev/null; }
case "$EVENTO" in
 push)
  [ "$DATA" = "$HOJE" ] || { echo "kit nao e de hoje"; exit 0; }
  ALVO=$(date -d "$HOJE 10:00" +%s); AGORA=$(date +%s)
  if [ $((ALVO-AGORA)) -gt 30 ]; then Q=$ALVO; else Q=""; fi
  # um aviso por dia em cada canal: se ja houver o de hoje (enviado ou agendado), nao repete
  avisar(){ # canal rotulo titulo texto
    local ja; ja=$(curl -fsS --retry 3 "${NTFY:-https://ntfy.sh}/$1/json?poll=1&scheduled=1&since=all" | jq -rs --arg t "$3" --argjson ini "$(date -d "$HOJE 00:00" +%s)" '[.[]|select(.title==$t and .time>=$ini)|.time]|map(strflocaltime("%H:%M:%S"))|join(" ")' || true)
    if [ -n "$ja" ]; then echo "$2: aviso de hoje ja existe: $ja"; return 0; fi
    enviar "$1" "$3" "$4" "$Q"; echo "$2: aviso enviado (agendado para: ${Q:-agora})"; }
  avisar "$CANAL_AVISO" "quem posta" "Kit de hoje pronto" "Toque para abrir o kit. Depois de postar, toque em Ja postei neste aviso."
  avisar "$CANAL_OK" "acompanhamento" "Kit de hoje pronto" "Toque para abrir o kit. Depois de postar, toque em Ja postei neste aviso.";;
 schedule)
  if [ "$DATA" != "$HOJE" ]; then enviar "$CANAL_OK" "Sem kit hoje" "O kit de hoje nao foi publicado no site."; exit 0; fi
  if curl -fsS --retry 3 "${NTFY:-https://ntfy.sh}/$CANAL_OK/json?poll=1&since=12h" | jq -e -s --arg x "postado $HOJE" 'any(.[]; .message==$x)' >/dev/null; then echo "ja postado"; exit 0; fi
  enviar "$CANAL_AVISO" "Falta postar o kit de hoje" "Toque para abrir. Depois, toque em Ja postei neste aviso."
  enviar "$CANAL_OK" "Falta postar o kit de hoje" "Toque para abrir. Depois, toque em Ja postei neste aviso.";;
 *) if [ "${QUEM:-}" = "kit" ]; then # reenvia o aviso real do dia, com o botao, para quem posta
    [ "$DATA" = "$HOJE" ] && enviar "$CANAL_AVISO" "Kit de hoje: marque aqui" "Depois de postar no Instagram, toque em Ja postei neste aviso."; exit 0; fi
  CORPO="teste do botao: funcionou"
  enviar "$CANAL_OK" "Teste do botao" "Toque em Ja postei. Deve chegar a resposta: funcionou."
  if [ "${QUEM:-}" = "todos" ]; then enviar "$CANAL_AVISO" "Teste do botao" "Toque em Ja postei neste aviso."; fi;;
esac
