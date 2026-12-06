#!/usr/bin/env bash
# A command-line client for the Beamcast JSON API.
set -euo pipefail

HOST="${BEAMCAST_HOST:-https://beamcast.trobanga.de}"
CURL="${BEAMCAST_CURL:-curl}"

STATUS=""
BODY=""

usage() {
    cat >&2 <<'TEXT'
bc.sh — a client for the Beamcast JSON API.

  check <file>              parse a deck without saving it
  list                      list your presentations
  new <title> [file]        create a presentation, optionally with a deck
  pull <slug> [file]        download the deck source
  push <slug> <file>        upload the deck source
  rename <slug> <title>     change the title
  rm <slug>                 delete a presentation
  print <slug> [file]       read the print page as HTML (to stdout or a file)
  pdf <slug> [file]         download the deck as a PDF, one page per slide (default <slug>.pdf)
  images                    list your stored pictures
  image <file>              upload a picture, print its /i/<id> mark
  rm-image <id>             delete a stored picture
  palettes                  list the palettes your decks may name (your own, then shared ones as <handle>/<name>)
  pull-palette <name> [file]  download a palette as JSON
  push-palette <file>       create or replace the palette a JSON file names
  rm-palette <name>         delete one of your palettes
  usage                     show your storage usage and its limits
  version                   show the version of the instance (needs no token)

BEAMCAST_TOKEN holds the API token. BEAMCAST_HOST overrides the host.
TEXT
}

# A run with nothing to do explains itself, whether a token is set or not.
if [[ $# == 0 || "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 2
fi

# The version endpoint stands outside the token check: a client reads it
# before it has a token.
if [[ -z "${BEAMCAST_TOKEN:-}" && "${1:-}" != "version" ]]; then
    echo "set BEAMCAST_TOKEN to your Beamcast API token" >&2
    exit 2
fi

# Send one request and split the answer: the body into BODY, the HTTP status
# code into STATUS. curl prints the code on a line of its own at the end.
send() {
    local method="$1" path="$2" answer auth=()
    shift 2
    [[ -z "${BEAMCAST_TOKEN:-}" ]] || auth=(-H "Authorization: Bearer $BEAMCAST_TOKEN")
    answer="$("$CURL" -sS -X "$method" "$HOST$path" ${auth[@]+"${auth[@]}"} \
        -w '\n%{http_code}' "$@")"
    STATUS="${answer##*$'\n'}"
    BODY="${answer%$'\n'*}"
}

# The API answers a refusal with `errors: [{line, message, related}]`, where
# the line is the line of the deck source the parser stopped on, and related
# the other lines the same error concerns.
check_status() {
    [[ "$STATUS" == 2* ]] && return 0

    local reported
    reported="$(jq -r '.errors[]? |
        if .line then "line \(.line): \(.message)" else .message end' \
        <<<"$BODY" 2>/dev/null)" || true

    # A refusal from the reverse proxy is an HTML page, and one from an endpoint
    # that answers no `errors` array is JSON of another shape. Either way
    # the body itself is the only account of what happened.
    [[ -n "$reported" ]] || reported="$BODY"

    printf 'HTTP %s\n%s\n' "$STATUS" "$reported" >&2
    exit 1
}

# A deck that parses may carry warnings (BC-24), `warnings: [{line, message}]`:
# a plot whose area is too small for its parts is drawn smaller than the
# deck's text. They block nothing; they go to stderr, so what the command
# prints on stdout stays the same.
report_warnings() {
    jq -r '.warnings[]? | "warning: line \(.line): \(.message)"' <<<"$BODY" >&2 || true
}

# The deck source as a JSON object, escaped by jq rather than by hand.
source_body() {
    jq -Rs '{source: .}' "$1"
}

case "${1:-}" in
check)
    send POST /api/v1/parse \
        -H "Content-Type: application/json" \
        --data-binary "$(source_body "$2")"
    check_status
    jq -r '"\(.slides) slides"' <<<"$BODY"
    report_warnings
    ;;
push)
    send PUT "/api/v1/presentations/$2/source" \
        -H "Content-Type: application/json" \
        --data-binary "$(source_body "$3")"
    check_status
    echo "pushed $3 to $2"
    report_warnings
    ;;
pull)
    send GET "/api/v1/presentations/$2/source"
    check_status
    # The source endpoint answers text, so the body goes out as it arrived.
    if [[ -n "${3:-}" ]]; then
        printf '%s\n' "$BODY" >"$3"
        echo "pulled $2 into $3" >&2
    else
        printf '%s\n' "$BODY"
    fi
    ;;
image)
    # The store takes the raw bytes as the body. A multipart form does not
    # work: its envelope is not a picture.
    send POST /api/v1/images \
        -H "X-Filename: $(basename "$2")" \
        --data-binary "@$2"
    check_status
    jq -r '.url' <<<"$BODY"
    ;;
new)
    # The create endpoint parses the source too, so a deck that the parser
    # refuses creates no presentation.
    if [[ -n "${3:-}" ]]; then
        body="$(jq -Rs --arg title "$2" '{title: $title, source: .}' "$3")"
    else
        body="$(jq -n --arg title "$2" '{title: $title}')"
    fi
    send POST /api/v1/presentations \
        -H "Content-Type: application/json" \
        --data-binary "$body"
    check_status
    jq -r '.slug' <<<"$BODY"
    report_warnings
    ;;
list)
    send GET /api/v1/presentations
    check_status
    jq -r '.presentations[] | "\(.slug)\t\(.title)\t\(.updated_at)"' <<<"$BODY"
    ;;
images)
    send GET /api/v1/images
    check_status
    jq -r '.images[] | "\(.url)\t\(.filename // "-")\t\(.byte_size) bytes"' <<<"$BODY"
    ;;
rename)
    # The presentation endpoint updates the title alone. It answers 200 to an
    # unknown field and changes nothing, so nothing else belongs here.
    send PATCH "/api/v1/presentations/$2" \
        -H "Content-Type: application/json" \
        --data-binary "$(jq -n --arg title "$3" '{title: $title}')"
    check_status
    jq -r '"\(.slug)\t\(.title)"' <<<"$BODY"
    ;;
rm)
    send DELETE "/api/v1/presentations/$2"
    check_status
    echo "deleted $2"
    ;;
print)
    # The print page is HTML, the same page the PDF is printed from. It is
    # text, so it goes through BODY like the source does.
    send GET "/api/v1/presentations/$2/print" -H "Accept: text/html"
    check_status
    if [[ -n "${3:-}" ]]; then
        printf '%s\n' "$BODY" >"$3"
        echo "wrote $3" >&2
    else
        printf '%s\n' "$BODY"
    fi
    ;;
pdf)
    # A PDF is binary, so it goes to a file and not through BODY. It goes to
    # a temporary file beside the target first, and only a 2xx answer moves it
    # onto the target: a refusal (429 or 503 when the server builds too many
    # PDFs) or a failed curl leaves a file that is already there as it was.
    # The refusal is text, so the temporary file is read back for check_status.
    out="${3:-$2.pdf}"
    tmp="$(mktemp "$out.XXXXXX")"
    trap 'rm -f "$tmp"' EXIT
    STATUS="$("$CURL" -sS -X GET "$HOST/api/v1/presentations/$2/pdf" \
        -H "Authorization: Bearer $BEAMCAST_TOKEN" \
        -H "Accept: application/pdf" \
        -o "$tmp" -w '%{http_code}')"
    if [[ "$STATUS" != 2* ]]; then
        BODY="$(cat "$tmp" 2>/dev/null || true)"
        check_status
    fi
    # mktemp makes the file private; the PDF gets the mode a new file gets.
    chmod "$(printf '%03o' $((0666 & ~$(umask))))" "$tmp"
    mv "$tmp" "$out"
    echo "wrote $out"
    ;;
usage)
    send GET /api/v1/usage
    check_status
    jq -r '"pictures\t\(.pictures.bytes)" +
            (if .pictures.limit_bytes then " of \(.pictures.limit_bytes) bytes" else " bytes (no limit)" end),
        "presentations\t\(.presentations.count)" +
            (if .presentations.limit then " of \(.presentations.limit)" else " (no limit)" end)' <<<"$BODY"
    ;;
version)
    send GET /api/version
    check_status
    jq -r '.version' <<<"$BODY"
    ;;
rm-image)
    # Nothing sweeps the store, and a slide that names a deleted picture
    # draws nothing.
    send DELETE "/api/v1/images/$2"
    check_status
    echo "deleted /i/$2"
    ;;
palettes)
    send GET /api/v1/palettes
    check_status
    jq -r '.palettes[] | .name' <<<"$BODY"
    ;;
pull-palette)
    send GET "/api/v1/palettes/$2"
    check_status
    if [[ -n "${3:-}" ]]; then
        jq . <<<"$BODY" >"$3"
        echo "pulled $2 into $3" >&2
    else
        jq . <<<"$BODY"
    fi
    ;;
push-palette)
    # The name in the file says which palette: replace it when it exists,
    # create it when not. A palette is never renamed, because decks name it.
    name="$(jq -r '.name' "$2")"
    send PUT "/api/v1/palettes/$name" \
        -H "Content-Type: application/json" \
        --data-binary "@$2"
    if [[ "$STATUS" == 404 ]]; then
        send POST /api/v1/palettes \
            -H "Content-Type: application/json" \
            --data-binary "@$2"
    fi
    check_status
    echo "pushed palette $name"
    ;;
rm-palette)
    # A deck that names it keeps its slides and draws in slate.
    send DELETE "/api/v1/palettes/$2"
    check_status
    echo "deleted palette $2"
    ;;
*)
    echo "unknown command: ${1:-}" >&2
    usage
    exit 2
    ;;
esac
