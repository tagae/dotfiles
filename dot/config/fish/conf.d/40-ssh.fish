# SSH agent.
#
# Sorts after 30-gnupg.fish, whose agent may provide the socket.

# The socket of a forwarded agent goes away with its SSH connection, while tmux, and what runs in
# it, lives on. So interactive shells reach the agent through a link, which they point at the socket
# of their connection, as tmux does when a client attaches (see tmux.conf). Other shells, such as
# those of Ansible, leave the link alone. The socket of a local agent is never replaced.
if status is-interactive
    and set -q SSH_CONNECTION
    and test -S "$SSH_AUTH_SOCK"
    and test -L ~/.ssh/agent.sock -o ! -e ~/.ssh/agent.sock
    test "$SSH_AUTH_SOCK" = ~/.ssh/agent.sock
    or ln -sfn $SSH_AUTH_SOCK ~/.ssh/agent.sock
    and set -gx SSH_AUTH_SOCK ~/.ssh/agent.sock
end

if test -S ~/.ssh/agent.sock
    # A forwarded agent takes precedence, as long as it is there.
    set -q SSH_CONNECTION
    and test -S "$SSH_AUTH_SOCK"
    or set -gx SSH_AUTH_SOCK ~/.ssh/agent.sock
else if command -sq keychain
    keychain --quiet --eval | source
end
