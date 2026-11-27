#!/usr/bin/env bash
set -euo pipefail

# Temporary previews avoid keeping a second persistent copy of clipboard images.
preview_dir=$(mktemp -d "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/cliphist-menu.XXXXXX")
trap 'rm -rf -- "$preview_dir"' EXIT

cliphist list > "$preview_dir/history"
if [[ ! -s "$preview_dir/history" ]]; then
    fuzzel --dmenu --prompt-only 'Clipboard history is empty' || true
    exit 0
fi

# cliphist 0.7 exposes image formats in its binary entry descriptions.
while IFS= read -r entry; do
    id=${entry%%$'\t'*}
    preview=${entry#*$'\t'}
    image_file=
    label=$preview
    if [[ "$id" =~ ^[0-9]+$ && "$preview" =~ ^\[\[\ binary\ data.*(jpg|jpeg|png|bmp|webp|gif|tiff) ]]; then
        image_file="$preview_dir/$id.${BASH_REMATCH[1]}"
        if ! printf '%s\n' "$entry" | cliphist decode > "$image_file"; then
            image_file=
        fi
    elif [[ "$id" =~ ^[0-9]+$ && ( "$preview" == /* || "$preview" == file://* ) ]]; then
        # A copied file path is text, but can still have an image thumbnail.
        # Decode the full entry: list previews may truncate long paths.
        candidate=$(printf '%s\n' "$entry" | cliphist decode)
        if [[ "$candidate" == file://* ]]; then
            candidate=$(printf '%s' "$candidate" | python -c 'import sys, urllib.parse as u; p=u.urlsplit(sys.stdin.read()); print(u.unquote(p.path) if p.netloc in ("", "localhost") else "", end="")')
        fi
        if [[ "$candidate" == /* && "$candidate" != *$'\n'* && -f "$candidate" && \
            "${candidate,,}" =~ \.(png|jpe?g|bmp|webp|gif|tiff?)$ ]]; then
            image_file=$candidate
            label="${candidate##*/}"
        fi
    fi
    if [[ -n "$image_file" ]]; then
            # Fuzzel supports PNG icons; bound preview size even for large captures.
            thumbnail_file="$preview_dir/$id-thumb.png"
            if command -v magick >/dev/null 2>&1 && \
                magick "$image_file[0]" -auto-orient -thumbnail '160x160>' \
                "$thumbnail_file" 2>/dev/null; then
                printf '%s\t%s\0icon\x1f%s\n' "$id" "$label" "$thumbnail_file"
                continue
            elif [[ "$image_file" == *.png ]]; then
                printf '%s\t%s\0icon\x1f%s\n' "$id" "$label" "$image_file"
                continue
            fi
    fi
    printf '%s\n' "$entry"
done < "$preview_dir/history" > "$preview_dir/menu"

# Keep entry IDs for decoding, while displaying and searching only the preview.
if ! selected=$(fuzzel --dmenu --only-match --with-nth 2 --match-nth 2 \
    --placeholder 'Search clipboard…' --counter --no-sort < "$preview_dir/menu"); then
    exit 0
fi
[[ -n "$selected" ]] || exit 0

# Decode successfully before touching the clipboard; Escape leaves it intact.
printf '%s\n' "$selected" | cliphist decode > "$preview_dir/selected"
wl-copy < "$preview_dir/selected"
