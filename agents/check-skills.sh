#!/usr/bin/env bash
# Checks every skill (run by `nix flake check`, see flake.nix):
#   check-skills.sh <skills folder>...
# For each <folder>/<skill>/SKILL.md:
#   - it starts with a --- frontmatter block
#   - name: is the folder's name; lowercase letters, digits, single hyphens;
#     at most 64 characters (the Agent Skills format)
#   - description: is there, at most 1024 characters (agents read it to
#     decide when to use the skill)
#   - every link to a local file ([text](file.md)) points at a file that
#     exists, or one the rebuild generates ($GENERATED: "skill/file ...")
set -euo pipefail

fail=0
problem() { echo "$1: $2" >&2; fail=1; }

for root in "$@"; do
  for dir in "$root"/*/; do
    skill=$(basename "$dir")
    file="$dir/SKILL.md"
    [ -f "$file" ] || { problem "$skill" "no SKILL.md"; continue; }
    [ "$(head -1 "$file")" = "---" ] || { problem "$skill" "no frontmatter"; continue; }

    # The frontmatter: the lines between the first two ---.
    front=$(awk 'NR == 1 { next } /^---$/ { exit } { print }' "$file")

    name=$(printf '%s\n' "$front" | sed -n 's/^name: *//p')
    [ "$name" = "$skill" ] || problem "$skill" "name is '$name', not the folder's name"
    [[ $name =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || problem "$skill" "name has characters other than a-z 0-9 -"
    [ ${#name} -le 64 ] || problem "$skill" "name longer than 64 characters"

    # description: on its line, or folded over the indented lines after it.
    description=$(printf '%s\n' "$front" | awk '
      /^description:/ { on = 1; sub(/^description: *[>|]?-? */, ""); printf "%s ", $0; next }
      on && /^[ \t]/ { sub(/^[ \t]+/, ""); printf "%s ", $0; next }
      { on = 0 }')
    description=${description%"${description##*[! ]}"} # without trailing spaces
    [ -n "$description" ] || problem "$skill" "no description"
    [ ${#description} -le 1024 ] || problem "$skill" "description longer than 1024 characters (${#description})"

    # Links to files in the skill's folder.
    for md in "$dir"*.md; do
      grep -o '](\([A-Za-z0-9_./-]*\.[a-z]*\))' "$md" | sed 's/^](//; s/)$//' | while read -r target; do
        case "$target" in http*|/*) continue ;; esac
        [ -e "$dir/$target" ] && continue
        case " ${GENERATED:-} " in *" $skill/$target "*) continue ;; esac
        echo "$skill: $(basename "$md") links to $target, which doesn't exist" >&2
        echo fail
      done | grep -q fail && fail=1 || true
    done
  done
done

if [ "$fail" -ne 0 ]; then exit 1; fi
echo "skills OK: $(find "$@" -mindepth 2 -maxdepth 2 -name SKILL.md | wc -l)"
