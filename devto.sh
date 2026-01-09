#!/usr/bin/env bash

API_URL="https://dev.to/api"
API_KEY="${DEVTO_API_KEY}"

ensure_api_key() {
  if [ -n "$API_KEY" ]; then
    return 0
  fi
  read -rsp "Token DEV.to (API key) : " API_KEY
  echo
  [ -z "$API_KEY" ] && echo "Aucun token fourni." >&2 && return 1
}

auth_headers() {
  echo "-H api-key:${API_KEY} -H Content-Type:application/json"
}

# ---------- LECTURE (GET) ----------

get_articles() {
  curl -s "${API_URL}/articles" \
    | jq '.[] | {id, title, url}'
}

get_single_article() {
  read -rp "ID de l'article : " id
  [ -z "$id" ] && echo "ID manquant." >&2 && return 1

  curl -s "${API_URL}/articles/${id}" \
    | jq '{id, title, url, description, tags}'
}

get_tags() {
  curl -s "${API_URL}/tags" \
    | jq '.[] | {name}'
}

get_comments() {
  read -rp "ID de l'article : " article_id
  [ -z "$article_id" ] && echo "ID manquant." >&2 && return 1

  curl -s "${API_URL}/comments?a_id=${article_id}" \
    | jq '.[] | {id, created_at, body_html}'
}

my_published_articles() {
  ensure_api_key || return 1
  eval curl -s -H "api-key:${API_KEY}" \
    "${API_URL}/articles/me/published" \
    | jq '.[] | {id, title, url, published_at}'
}

my_unpublished_articles() {
  ensure_api_key || return 1
  eval curl -s -H "api-key:${API_KEY}" \
    "${API_URL}/articles/me/unpublished" \
    | jq '.[] | {id, title, url, published}'
}

# ---------- ÉCRITURE (POST / PUT) ----------

publish_article() {
  ensure_api_key || return 1

  read -rp "Titre de l'article : " title
  echo "Body (finir par CTRL+D) :"
  body=$(</dev/stdin)
  tags='["bash","api"]'

  [ -z "$title" ] || [ -z "$body" ] && echo "Titre ou body manquant." >&2 && return 1

  json=$(jq -n --arg t "$title" --arg b "$body" --argjson tags "$tags" \
    '{article: {title:$t, body_markdown:$b, tags:$tags, published:true}}')

  resp=$(eval curl -s -X POST "$(auth_headers)" -d "'${json}'" "${API_URL}/articles")

  if echo "$resp" | jq -e '.id' >/dev/null 2>&1; then
    echo "$resp" | jq '{id, title, url}'
  else
    echo "Erreur publication :" >&2
    echo "$resp" | jq . >&2
  fi
}

update_article() {
  ensure_api_key || return 1

  read -rp "ID de l'article à modifier : " id
  [ -z "$id" ] && echo "ID manquant." >&2 && return 1

  read -rp "Nouveau titre (vide = inchangé) : " title
  echo "Nouveau body (CTRL+D pour finir, vide = inchangé) :"
  body=$(</dev/stdin)

  json=$(jq -n --arg t "$title" --arg b "$body" '
    {article: {}} 
    | if $t != "" then .article.title = $t else . end
    | if $b != "" then .article.body_markdown = $b else . end
  ')

  resp=$(eval curl -s -X PUT "$(auth_headers)" -d "'${json}'" "${API_URL}/articles/${id}")

  if echo "$resp" | jq -e '.id' >/dev/null 2>&1; then
    echo "$resp" | jq '{id, title, url}'
  else
    echo "Erreur mise à jour :" >&2
    echo "$resp" | jq . >&2
  fi
}

# ---------- MENU ----------

main_menu() {
  while true; do
    cat <<EOF
======================================
        Client DEV.to en Bash
======================================
1) get_articles
2) get_single_article
3) publish_article
4) update_article
5) get_tags
6) get_comments
7) my_published_articles
8) my_unpublished_articles
9) quitter
EOF
    read -rp "Choix : " choice

    case "$choice" in
      1) get_articles ;;
      2) get_single_article ;;
      3) publish_article ;;
      4) update_article ;;
      5) get_tags ;;
      6) get_comments ;;
      7) my_published_articles ;;
      8) my_unpublished_articles ;;
      9) exit 0 ;;
      *) echo "Choix invalide." ;;
    esac

    echo
    read -rp "Entrée pour continuer..." _
  done
}

main_menu

