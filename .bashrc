#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# ============================================================
# AI Shell Integration
# A vibecoding project 
# v 0.0.1
# ============================================================

export ANTHROPIC_API_KEY=$(cat ~/.secrets/anthropic_key)

# Core AI function — ask anything with automatic shell context
ai() {
    local query="$*"
    local context
    context="$(cat <<EOF
Current directory: $(pwd)
Shell: bash
OS: $(uname -r)
Recent history:
$(history | tail -20)
EOF
)"

    local payload
    payload=$(jq -n \
        --arg ctx "$context" \
        --arg q "$query" \
        '{
            model: "claude-sonnet-4-20250514",
            max_tokens: 1024,
            messages: [{
                role: "user",
                content: ("Shell context:\n" + $ctx + "\n\nQuestion: " + $q)
            }]
        }')

    curl -s https://api.anthropic.com/v1/messages \
        -H "x-api-key: $ANTHROPIC_API_KEY" \
        -H "anthropic-version: 2023-06-01" \
        -H "content-type: application/json" \
        -d "$payload" \
    | jq -r '.content[0].text'
}

# Capture stderr of any command automatically for aifix
# Usage: cap <your command>  → then aifix if it fails
_AI_LAST_ERROR=""
cap() {
    local tmpfile
    tmpfile=$(mktemp)
    "$@" 2> >(tee "$tmpfile" >&2)
    local exit_code=$?
    _AI_LAST_ERROR=$(cat "$tmpfile")
    rm -f "$tmpfile"
    return $exit_code
}

# aifix — explain and suggest fix for the last captured error
aifix() {
    if [[ -z "$_AI_LAST_ERROR" ]]; then
        echo "No captured error found. Run your command with 'cap' first, e.g.:"
        echo "  cap make"
        echo "  cap ./myscript.sh"
        return 1
    fi

    local payload
    payload=$(jq -n \
        --arg err "$_AI_LAST_ERROR" \
        --arg dir "$(pwd)" \
        --arg hist "$(history | tail -10)" \
        '{
            model: "claude-sonnet-4-20250514",
            max_tokens: 1024,
            messages: [{
                role: "user",
                content: ("I got this error in my terminal.\nDirectory: " + $dir + "\nRecent commands:\n" + $hist + "\n\nError output:\n" + $err + "\n\nExplain what went wrong and give me the exact command(s) to fix it.")
            }]
        }')

    curl -s https://api.anthropic.com/v1/messages \
        -H "x-api-key: $ANTHROPIC_API_KEY" \
        -H "anthropic-version: 2023-06-01" \
        -H "content-type: application/json" \
        -d "$payload" \
    | jq -r '.content[0].text'
}

# aisys — system diagnostics with full context pre-loaded
aisys() {
    local query="${*:-give me a health summary of this system}"
    local sysinfo
    sysinfo="$(cat <<EOF
--- CPU ---
$(top -bn1 | head -5)

--- Memory ---
$(free -h)

--- Disk ---
$(df -h)

--- Recent journal errors ---
$(journalctl -p err -n 20 --no-pager 2>/dev/null)

--- Failed systemd units ---
$(systemctl --failed --no-pager 2>/dev/null)
EOF
)"

    local payload
    payload=$(jq -n \
        --arg sys "$sysinfo" \
        --arg q "$query" \
        '{
            model: "claude-sonnet-4-20250514",
            max_tokens: 1024,
            messages: [{
                role: "user",
                content: ("System info:\n" + $sys + "\n\nQuestion: " + $q)
            }]
        }')

    curl -s https://api.anthropic.com/v1/messages \
        -H "x-api-key: $ANTHROPIC_API_KEY" \
        -H "anthropic-version: 2023-06-01" \
        -H "content-type: application/json" \
        -d "$payload" \
    | jq -r '.content[0].text'
}
