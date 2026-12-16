#!/bin/sh
# Usage: sh preview.sh PATH [LINE]
file=${1:-}
[ -n "$file" ] || exit 0

if [ -d "$file" ]; then
    exec fd --max-depth 1 --hidden --exclude .git --color=always -- . "$file"
fi
if [ ! -f "$file" ]; then
    printf '%s\n[missing]\n' "$file"
    exit 0
fi

# Avoid special arguments such as a literal "-" or a 7-Zip list file.
case $file in
    -*|@*) file=./$file ;;
esac
case $(printf '%s' "${file##*.}" | tr '[:upper:]' '[:lower:]') in
    png|jpg|jpeg|gif|bmp|webp|svg|ico|tif|tiff|avif|qoi)
        if command -v chafa >/dev/null 2>&1; then
            exec chafa --format=symbols --colors=full --animate=off \
                --size="${FZF_PREVIEW_COLUMNS:-60}x${FZF_PREVIEW_LINES:-30}" -- "$file"
        fi ;;
    zip|7z|rar|tar|gz|tgz|bz2|xz|zst|whl|jar|nupkg)
        for tool in 7zz 7z; do
            if command -v "$tool" >/dev/null 2>&1; then
                exec "$tool" l -ba -- "$file"
            fi
        done ;;
esac

case ${2:-} in
    ''|0*|*[!0-9]*) set -- --line-range=1:400 ;;
    *) set -- --highlight-line="$2" --line-range="$(( $2 > 12 ? $2 - 12 : 1 )):$(( $2 + 12 ))" ;;
esac
exec bat --decorations=always --style=numbers --paging=never --color=always "$@" -- "$file"
