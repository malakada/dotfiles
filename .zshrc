# For ENV variables such as $PATH, use ~/.zshenv
# Everything else can go in here.

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# These need to be defined BEFORE sourcing Oh My Zsh

plugins=(
  git-prompt
  gitfast
  lol
  tmux
  tmuxinator
  zsh-syntax-highlighting
)

export ZSH="$HOME/.oh-my-zsh"
source ~/.zshenv.secrets
source $ZSH/oh-my-zsh.sh
source ~/.magnolia-aliases.zsh

echo "Welcome to Zsh!"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.

# for arrow key up/down history search
bindkey '\e[A' history-search-backward
bindkey '\e[B' history-search-forward

# For z to work
. /opt/homebrew/etc/profile.d/z.sh

# aliases!
alias als='nvim ~/.zshrc'
alias znv='nvim ~/.zshenv'
alias src='source ~/.zshenv && source ~/.zshrc'
alias ls='ls -ahlG'
alias k3000='kill -9 $(lsof -ti:3000)'
alias poof="printf '\e[H\e[2J\e[3J'" # better clear
alias signoff="git rebase --exec 'git commit --amend --no-edit -S' main"

# if this is problem it's because we use redis in docker for magnolia-monitor:
alias redis-cli='docker exec -i magnolia-monitor-redis-1 redis-cli'


# rails aliases
alias rs='rails s'
alias rc='rails c'
alias rn='gem exec nextgen create'

# docker aliases
alias dockerboom='docker system prune -a; docker rmi $(docker images -a -q); docker volume prune'
alias dcr='docker-compose restart'

# git aliases
alias gs='git status'
alias gl='git log --date-order --all --graph --format="%C(green)%h%Creset %C(yellow)%an%Creset %C(blue bold)%ar%Creset %C(red bold)%d%Creset%s"'
alias gco='git checkout'
alias gcb='git checkout -b'
alias gap='git add -p'
alias gc='git commit'
alias gcm='git commit -m'
alias gca='git commit --amend'
alias psh='git push'
alias pshf='git push -f'
alias accio='git pull'
alias gpu='git push -u origin $(git rev-parse --abbrev-ref HEAD)'
alias brb='git add -A && gcm "WIP" && gco develop'
alias gra='git rebase --abort'
alias grc='git rebase --continue'
alias grm='git rebase main'
alias shit='!CURRENT=$(git rev-parse --abbrev-ref HEAD) && git reset --hard origin/$(git rev-parse --abbrev-ref HEAD)'
alias pull='git pull'

# Rails-specific stuff
alias dbreset="bundle exec rake db:reset && bundle exec rake db:seed_convenience"
alias fresh="git checkout main; git pull --prune; bundle install; rails db:migrate"
alias refresh="fresh"

# Workplace-specific workflows
alias goodmorningut="git checkout main; git pull --prune; bundle install && yarn install --pure-lockfile && yarn install --check-files && yarn postinstall && bundle exec rake db:migrate db:test:prepare && git checkout db/structure.sql"
alias yout="goodmorningut"
alias sk="bundle exec sidekiq -C config/sidekiq.yml"
alias webpack="bin/webpack-dev-server"

# export RUBY_CONFIGURE_OPTS="--with-openssl-dir=$(/opt/homebrew/bin/brew --prefix openssl@1.1)"
eval "$(/opt/homebrew/bin/brew shellenv)"

. "$HOME/.cargo/env"

# For ngrok
if command -v ngrok &>/dev/null; then
  eval "$(ngrok completion)"
fi

# source $HOMEBREW_PREFIX/opt/chruby/share/chruby/chruby.sh # Or run `brew info chruby` to find out installed directory
# source $HOMEBREW_PREFIX/opt/chruby/share/chruby/auto.sh

# libpq is keg-only, which means it was not symlinked into /opt/homebrew,
# because conflicts with postgres formula.
#
# If you need to have libpq first in your PATH, run:
#   echo 'export PATH="/opt/homebrew/opt/libpq/bin:$PATH"' >> ~/.zshrc
#
# For compilers to find libpq you may need to set:
#   export LDFLAGS="-L/opt/homebrew/opt/libpq/lib"
#   export CPPFLAGS="-I/opt/homebrew/opt/libpq/include"
#
# For pkg-config to find libpq you may need to set:
#   export PKG_CONFIG_PATH="/opt/homebrew/opt/libpq/lib/pkgconfig"

# The next line updates PATH for the Google Cloud SDK.
if [ -f '/Users/malak/google-cloud-sdk/path.zsh.inc' ]; then . '/Users/malak/google-cloud-sdk/path.zsh.inc'; fi

# The next line enables shell command completion for gcloud.
if [ -f '/Users/malak/google-cloud-sdk/completion.zsh.inc' ]; then . '/Users/malak/google-cloud-sdk/completion.zsh.inc'; fi

PATH="/Users/malak/perl5/bin${PATH:+:${PATH}}"; export PATH;
PERL5LIB="/Users/malak/perl5/lib/perl5${PERL5LIB:+:${PERL5LIB}}"; export PERL5LIB;
PERL_LOCAL_LIB_ROOT="/Users/malak/perl5${PERL_LOCAL_LIB_ROOT:+:${PERL_LOCAL_LIB_ROOT}}"; export PERL_LOCAL_LIB_ROOT;
PERL_MB_OPT="--install_base \"/Users/malak/perl5\""; export PERL_MB_OPT;
PERL_MM_OPT="INSTALL_BASE=/Users/malak/perl5"; export PERL_MM_OPT;

## asdf stuff
# append completions to fpath
fpath=(${ASDF_DATA_DIR:-$HOME/.asdf}/completions $fpath)
# initialise completions with ZSH's compinit
autoload -Uz compinit && compinit
# path -- didn't work in ~/.zshenv for some reason
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

# Fix tmuxinator gem environment issue
if [[ -n "$TMUX" ]]; then
  unset GEM_HOME
  unset GEM_PATH
fi

# bun completions
[ -s "/Users/malak/.bun/_bun" ] && source "/Users/malak/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"
