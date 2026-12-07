#!/usr/bin/env bash
# Pick a branch or worktree from every git repo under $PWD and open its changes in nvim + diffview.
#   worktree  -> new window in the worktree, diff of working tree vs merge-base with the default branch
#   branch    -> new window in the repo, diff of default...branch (default branch itself: its last commit)
set -euo pipefail

TAB=$'\t'
max_depth="${GIT_DIFFVIEW_DEPTH:-3}"

repo_name() {
  local common="$1" name
  name=$(basename "$common")
  case "$name" in .git | .bare) name=$(basename "$(dirname "$common")") ;; esac
  echo "${name%.git}"
}

default_base() {
  local common="$1" ref
  ref=$(git --git-dir="$common" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)
  if [ -n "$ref" ]; then echo "$ref"; return; fi
  for ref in main master develop; do
    if git --git-dir="$common" show-ref --verify --quiet "refs/heads/$ref"; then echo "$ref"; return; fi
  done
}

list_common_dirs() {
  find "$PWD" -maxdepth "$max_depth" \( -name node_modules -o -name .venv -o -name Pods \) -prune -o \
    \( -name .git -o -type d -name '*.git' \) -print 2>/dev/null |
    while IFS= read -r g; do
      if [ -d "$g" ] && [ "$(basename "$g")" != .git ]; then git -C "$g" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true
      else git -C "$(dirname "$g")" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true; fi
    done | sort -u
}

emit_row() {
  local name="$1" common="$2" ref="$3" wt="$4" tag="$5" mode="${6:-}"
  printf '\033[1;34m%-22s\033[0m %-45s \033[33m%s\033[0m\t%s\t%s\t%s\t%s\n' "$name" "$ref" "$tag" "$common" "$ref" "$wt" "$mode"
}

# Rows: display <TAB> common <TAB> ref <TAB> worktree path (empty when none)
# Checked-out branches come first in both scopes, the main checkout's branch on top,
# so switching scope keeps the current branch at the top of each repo.
# scope "local": worktrees, then other local branches. scope "origin": origin/<checked-out branch>, then the rest.
# scope "changes": only worktrees with uncommitted changes.
list_rows() {
  local scope="$1" common name line wt_path wt_ref ref seen remotes i n
  local -a wt_refs wt_paths
  while IFS= read -r common; do
    name=$(repo_name "$common")
    wt_refs=() wt_paths=() wt_path="" wt_ref=""
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in
        "worktree "*) wt_path="${line#worktree }"; wt_ref="" ;;
        "branch "*) wt_ref="${line#branch refs/heads/}" ;;
        "detached") wt_ref="HEAD" ;;
        "bare") wt_path="" ;;
        "")
          if [ -n "$wt_path" ] && [ -n "$wt_ref" ]; then
            wt_refs+=("$wt_ref") wt_paths+=("$wt_path")
          fi
          wt_path="" wt_ref=""
          ;;
      esac
    done < <(git --git-dir="$common" worktree list --porcelain; echo)

    seen=$'\n'
    if [ "$scope" = changes ]; then
      for i in "${!wt_refs[@]}"; do
        n=$(git -C "${wt_paths[i]}" status --porcelain | wc -l)
        [ "$((n))" -gt 0 ] || continue
        emit_row "$name" "$common" "${wt_refs[i]}" "${wt_paths[i]}" "[$((n)) changed] ${wt_paths[i]/#$HOME/~}" changes
      done
    elif [ "$scope" = local ]; then
      for i in "${!wt_refs[@]}"; do
        emit_row "$name" "$common" "${wt_refs[i]}" "${wt_paths[i]}" "[worktree] ${wt_paths[i]/#$HOME/~}"
        seen+="${wt_refs[i]}"$'\n'
      done
      while IFS= read -r ref; do
        [[ "$seen" == *$'\n'"$ref"$'\n'* ]] && continue
        emit_row "$name" "$common" "$ref" "" ""
      done < <(git --git-dir="$common" for-each-ref --format='%(refname:short)' refs/heads)
    else
      remotes=$(git --git-dir="$common" for-each-ref --format='%(refname)' refs/remotes | grep -v '/HEAD$' | sed 's|^refs/remotes/||')
      for i in "${!wt_refs[@]}"; do
        ref="origin/${wt_refs[i]}"
        grep -qxF "$ref" <<<"$remotes" || continue
        emit_row "$name" "$common" "$ref" "" "[checked out] ${wt_paths[i]/#$HOME/~}"
        seen+="$ref"$'\n'
      done
      while IFS= read -r ref; do
        [ -z "$ref" ] && continue
        [[ "$seen" == *$'\n'"$ref"$'\n'* ]] && continue
        emit_row "$name" "$common" "$ref" "" ""
      done <<<"$remotes"
    fi
  done < <(list_common_dirs)
}

preview() {
  local common="$1" ref="$2" wt="${3:-}" mode="${4:-}" base
  if [ "$mode" = changes ]; then
    git -C "$wt" -c color.status=always status --short
    echo
    git -C "$wt" diff --color=always --stat HEAD 2>/dev/null || true
    return
  fi
  base=$(default_base "$common")
  git --git-dir="$common" log --color=always --oneline --decorate -15 "$ref" 2>/dev/null || true
  if [ -n "$base" ] && [ "${ref#origin/}" != "${base#origin/}" ]; then
    echo
    git --git-dir="$common" diff --color=always --stat "$base...$ref" 2>/dev/null || true
  fi
}

diffview_args() {
  local common="$1" ref="$2" wt="$3" mode="${4:-}" base="${5:-}" mb
  if [ -z "$base" ]; then
    if [ "$mode" = changes ]; then echo "DiffviewOpen"; return; fi
    base=$(default_base "$common")
  fi
  if [ -n "$wt" ]; then
    if [ -n "$base" ] && [ "${ref#origin/}" != "${base#origin/}" ] \
      && mb=$(git -C "$wt" merge-base "$base" HEAD 2>/dev/null); then
      echo "DiffviewOpen $mb"
    else
      echo "DiffviewOpen"
    fi
  elif [ -n "$base" ] && [ "${ref#origin/}" != "${base#origin/}" ]; then
    echo "DiffviewOpen $base...$ref"
  else
    echo "DiffviewOpen $ref^!"
  fi
}

if [ "${1:-}" = "--preview" ]; then
  preview "$2" "$3" "${4:-}" "${5:-}"
  exit 0
fi

if [ "${1:-}" = "--rows" ]; then
  list_rows "$2"
  exit 0
fi

if [ "${1:-}" = "--toggle" ]; then
  case "$2" in
    local*) next=origin ;;
    origin*) next=changes ;;
    *) next=local ;;
  esac
  echo "reload($(printf '%q' "$0") --rows $next)+change-prompt($next> )"
  exit 0
fi

command -v fzf >/dev/null || { echo "fzf not found"; exit 1; }

rows=$(list_rows local)
if [ -z "$rows" ]; then
  echo "No git repositories under $PWD (depth $max_depth). Press any key."
  read -n 1 -s
  exit 0
fi

self=$(printf '%q' "$0")
selection=$(
  printf '%s\n' "$rows" | fzf --ansi --reverse --height 100% --delimiter "$TAB" --with-nth 1 \
    --prompt 'local> ' --header 'tab: local > origin > changes  enter: diff vs default branch  ctrl-b: diff vs another branch' \
    --expect ctrl-b \
    --bind "tab:transform:$self --toggle \"\$FZF_PROMPT\"" \
    --preview "$self --preview {2} {3} {4} {5}" --preview-window 'right,50%,border-left'
) || exit 0
key=$(sed -n 1p <<<"$selection")
selection=$(sed -n 2p <<<"$selection")
[ -z "$selection" ] && exit 0

IFS="$TAB" read -r _ common ref wt mode <<<"$selection"

if [ -n "$wt" ]; then
  dir="$wt"
elif [ "$(git --git-dir="$common" rev-parse --is-bare-repository)" = true ]; then
  echo "'$ref' lives in a bare repo with no worktree to open it in. Press any key."
  read -n 1 -s
  exit 0
else
  dir=$(dirname "$common")
fi

base=""
if [ "$key" = ctrl-b ]; then
  base=$(
    {
      default_base "$common"
      git --git-dir="$common" for-each-ref --format='%(refname)' refs/heads refs/remotes | grep -v '/HEAD$' | sed -e 's|^refs/heads/||' -e 's|^refs/remotes/||'
    } | awk 'NF && !seen[$0]++' | fzf --reverse --height 100% --prompt "compare $ref against> " \
      --preview "git --git-dir=$(printf '%q' "$common") log --color=always --oneline --decorate -15 {}"
  ) || exit 0
  [ -z "$base" ] && exit 0
fi

cmd=$(diffview_args "$common" "$ref" "$wt" "$mode" "$base")
nvim_cmd="nvim -c $(printf '%q' "$cmd")"
window="diff:$(repo_name "$common")/$ref"
[ "$mode" = changes ] && window="changes:$(repo_name "$common")/$ref"
[ -n "$base" ] && window="$window vs $base"

if [ -n "${TMUX:-}" ]; then
  tmux new-window -n "$window" -c "$dir" "$nvim_cmd"
else
  cd "$dir" && eval "$nvim_cmd"
fi
