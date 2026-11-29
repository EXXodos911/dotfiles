#!/usr/bin/env bash
# Clipboard history in fuzzel. Images get a thumbnail, made once and cached.
thumbs="${XDG_CACHE_HOME:-$HOME/.cache}/cliphist/thumbs"
mkdir -p "$thumbs"
find "$thumbs" -type f -mtime +7 -delete # evicted entries; live ones are remade

menu() {
    cliphist list | while IFS=$'\t' read -r id preview; do
        if [[ $preview == '[[ binary data'*' ]]' ]]; then
            t="$thumbs/$id.png"
            [[ -s $t ]] || cliphist decode "$id" | magick - -thumbnail '160x160>' "png:$t" 2>/dev/null
            printf '%s\t%s\0icon\x1f%s\n' "$id" "$preview" "$t"
        else
            printf '%s\t%s\n' "$id" "$preview"
        fi
    done
}

sel=$(menu | fuzzel --dmenu --with-nth 2 --match-nth 2 --no-sort --counter \
    --placeholder 'Search clipboard…') || exit 0
cliphist decode <<<"$sel" | wl-copy
