status is-interactive || exit

# wget replacement
type -q xh; and alias wget "xh -dF"

# httpie replacement
type -q xh; and alias http xh

type -q posting; and alias web posting

type -q chiko; and alias web-grpc chiko

abbr ssync "rsync -avzP -e ssh"

# network stats shortcuts
alias opencons "lsof -PiTCP -s TCP:^LISTEN"
alias openports "lsof -PiTCP -s TCP:LISTEN"

function __sing_service --description 'Run sing-box-service (the homelab repo service.sh, put on PATH by its link.sh); "__sing_service sudo <cmd>" for root'
    # Resolved here rather than by sudo: sudo's secure_path drops ~/.local/bin.
    set -l svc (command -s sing-box-service)
    if test -z "$svc"
        echo "sing-box-service is not on PATH -- run networking/link.sh from the homelab repo" >&2
        return 1
    end
    if test "$argv[1]" = sudo
        sudo $svc $argv[2..]
    else
        $svc $argv
    end
end

function sing_status --description 'Show sing-box TUN state without touching it'
    # launchctl print works unprivileged, so status never prompts for a password.
    __sing_service status
end

function sing_log --description 'Tail the sing-box daemon log (sing_log 100 for more)'
    __sing_service log $argv[1]
end

function sing_stop --description 'Stop the sing-box TUN and restore normal routing'
    __sing_service sudo stop
end

function sing_kill --description 'Hard stop a wedged sing-box: SIGKILL, unregister, verify routing'
    # Separate from sing_stop on purpose. SIGKILL skips sing-box's own route
    # teardown, so this is the tool for a hung daemon, not the everyday stop.
    __sing_service sudo panic
end

function sing_start --description 'Start the sing-box TUN and verify the tunnel carries traffic'
    __sing_service sudo start; or return 1
    __sing_verify
end

function sing_restart --description 'Restart the sing-box TUN daemon and verify the tunnel still carries traffic'
    # No sudo for the read: launchctl print works unprivileged, and prompting
    # here would ask for a password just to discover the job is missing.
    if not launchctl print system/local.sing-box >/dev/null 2>&1
        echo "sing_restart: local.sing-box is not loaded -- run '__sing_service sudo install'" >&2
        return 1
    end

    # kickstart -k rather than bootout/bootstrap: it replaces the process in
    # place, so launchd keeps owning the job and the utun teardown races nobody.
    sudo launchctl kickstart -k system/local.sing-box; or return 1

    __sing_verify
end

function __sing_verify --description 'Report sing-box pid, transport and exit IP; used by sing_start and sing_restart'
    set -l pid (launchctl print system/local.sing-box 2>/dev/null \
        | string match -r 'pid = \d+' | string replace 'pid = ' '')
    if test -z "$pid"
        echo "  sing-box  NOT RUNNING -- see /var/log/sing-box.log" >&2
        return 1
    end
    printf '  %-10s pid=%s, %s utun\n' sing-box $pid (ifconfig | grep -c '^utun')

    # Which outbound carries TCP is the setting most likely to be wrong after a
    # regeneration, and nothing else surfaces it. Read it from the config the
    # daemon just loaded rather than assuming.
    set -l cfg /opt/homebrew/etc/sing-box/config.json
    if test -r $cfg
        set -l final (jq -r '.route.final' $cfg 2>/dev/null)
        set -l udp (jq -r '[.route.rules[]|select(.network=="udp")|.outbound][0] // "rejected"' $cfg 2>/dev/null)
        printf '  %-10s tcp=%s udp=%s\n' transport $final $udp
    end

    # Poll rather than sleeping a fixed interval. Tearing down and re-creating
    # the utun device and its routes takes appreciably longer than the process
    # takes to appear, so a single early check reports a dead tunnel that is
    # merely still starting.
    for i in (seq 8)
        set -l trace (curl -s --max-time 6 https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)
        set -l ip (printf '%s\n' $trace | string match -r '^ip=.*' | string replace 'ip=' '')
        if test -n "$ip"
            set -l loc (printf '%s\n' $trace | string match -r '^loc=.*' | string replace 'loc=' '')
            printf '  %-10s %s (%s) after %ss\n' exit $ip $loc (math $i x 3)
            return 0
        end
        sleep 3
    end
    printf '  %-10s NO ROUTE after 24s -- sing_log, then sing_kill to get back online\n' exit >&2
    return 1
end
