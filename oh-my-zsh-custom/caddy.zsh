#!/usr/bin/env zsh

# Caddy web server aliases
# https://caddyserver.com/docs/command-line

CADDY_CONFIG="${CADDYCONFIG:-/etc/caddy/Caddyfile}"

alias caddyedit='sudoedit "$CADDY_CONFIG"'
alias caddyfmt='sudo caddy fmt --overwrite --config "$CADDY_CONFIG"'
# As the service user, not root: validate opens the log files, so root would create a new one that
# the service cannot write to. It also shows config files and keys that `caddy` cannot read.
alias caddyvalidate='sudo -u caddy caddy validate --config "$CADDY_CONFIG"'
alias caddyreload='sudo systemctl reload caddy'
