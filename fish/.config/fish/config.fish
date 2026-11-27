# Commands to run in interactive sessions can go here
if status is-interactive
    # No greeting
    set fish_greeting

    # Use starship
    function starship_transient_prompt_func
        starship module character
    end
    if test "$TERM" != "linux"
        set -gx STARSHIP_CONFIG $HOME/.config/starship.toml
        starship init fish | source
        # matugen-repaint: re-send the current palette each prompt so windows that missed a push self-heal
        function _matugen_repaint --on-event fish_prompt
            test -f $HOME/.local/state/quickshell/user/generated/terminal/sequences.txt
            and cat $HOME/.local/state/quickshell/user/generated/terminal/sequences.txt >/dev/tty 2>/dev/null
        end
        enable_transience
    end
    
    # Colors
    if test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
        cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt
    end

    # Aliases
    # kitty doesn't clear properly so we need to do this weird printing
    alias clear "printf '\033[2J\033[3J\033[1;1H'"
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    alias pamcan pacman
    alias fancy "env BLESH=1 bash"
    alias q 'qs -c ii'
    if test "$TERM" != "linux"
        alias ls 'eza --icons=auto'
    end
    if test "$TERM" = "xterm-kitty"
        alias ssh 'kitten ssh'
    end
end
set -gx PATH $HOME/.local/bin $PATH
