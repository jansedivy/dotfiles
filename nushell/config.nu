$env.config.show_banner = false

$env.config.buffer_editor = 'nvim'

$env.config.history.file_format = 'sqlite'
$env.config.history.isolation = true

$env.config.highlight_resolved_externals = true
$env.config.color_config.shape_external_resolved = 'green'
$env.config.color_config.shape_internalcall = 'green'
$env.config.color_config.shape_external = 'red_bold'
$env.config.color_config.shape_externalarg = 'white'

# export PATH="/Users/jansedivy/.nodenv/shims:${PATH}"
$env.PATH = $env.PATH? | prepend ($env.HOME | path join '.nodenv/shims')
$env.PATH = $env.PATH? | prepend ($env.HOME | path join '.cargo/bin')

if ('/opt/homebrew' | path type) == 'dir' {
  $env.HOMEBREW_PREFIX = '/opt/homebrew'
  $env.HOMEBREW_CELLAR = '/opt/homebrew/Cellar'
  $env.HOMEBREW_REPOSITORY = '/opt/homebrew'
  $env.PATH = $env.PATH? | prepend [
    '/opt/homebrew/bin'
    '/opt/homebrew/sbin'
  ]
  $env.PATH = $env.PATH | prepend '/opt/homebrew/opt/rustup/bin'
  $env.MANPATH = $env.MANPATH? | prepend '/opt/homebrew/share/man'
  $env.INFOPATH = $env.INFOPATH? | prepend '/opt/homebrew/share/info'
}

$env.PATH = $env.PATH? | append ($env.HOME | path join '.local/bin')
$env.PATH = $env.PATH? | append ($env.HOME | path join '.bun/bin')
$env.PATH = $env.PATH? | append ($env.HOME | path join '.cargo/bin')

$env.PNPM_HOME = ($env.HOME | path join "Library/pnpm")
$env.PATH = ($env.PATH | split row (char esep) | prepend ($env.PNPM_HOME | path join "bin") )

$env.NO_HISTORY = ["fg", "gap"]

alias d = cd ~/Documents/scratch/

alias fg = job unfreeze

alias vi = nvim

alias dt = cd ~/.dotfiles

alias u = cd ..
alias uu = cd ../..

alias gap = git add --all -p
alias gp = git push --no-verify
alias gpf = git push --no-verify --force-with-lease
alias amend = git commit --amend --verbose --no-verify

alias rd = npm run dev
alias rb = npm run build

def --wrapped g [...rest] {
  if ($rest | is-empty) {
    git status
  } else {
    git ...$rest
  }
}

def fbr [] {
    let branches = (git branch --all
        | lines
        | str trim
        | where { |line| not ($line | str starts-with "*") }
        | each { |line| $line | str replace "remotes/origin/" "" }
        | uniq
    )

    if ($branches | is-empty) {
        error make { msg: "No branches found" }
    }

    let selected = ($branches | to text | fzf --height=40% --reverse | str trim)

    if ($selected | is-empty) {
        return
    }

    git checkout $selected
}

module pdev {
  def report [state: string, msg: string] {
    let encoded = ($msg | encode base64)
    print -n $"\e]7501;state=($state):app=pdev:msg=($encoded)\e\\"
  }

  export def main [] {
    mut name = (git branch --show-current | str trim)
    if $name == "gitbutler/workspace" {
      $name = (but status --json | from json | get stacks.branches | flatten | get name | str join ", ")
    }

    rex window rename $"dev: ($name)"
    report working Building

    ^./build.sh
    if $env.LAST_EXIT_CODE != 0 {
      report error "Build failed"
      return
    }

    let split = (rex split -c $env.PWD --focus=false --json -- nu | from json)
    rex send -b ($split.block_ids | first) "pdev serve Desktop pnpm --dir apps/desktop run dev\r"
    rex send -b $env.REX_BLOCK "pdev serve Editor pnpm --dir lib/editor run dev\r"
  }

  export def status [state: string, msg: string] {
    report $state $msg
  }

  export def --wrapped serve [name: string, ...command] {
    report working $"($name) running"

    let code = try {
      run-external ...($command | each { into string })
      0
    } catch {
      $env.LAST_EXIT_CODE
    }

    match $code {
      0 => { report done $"($name) stopped" }
      130 | -2 => { report idle $"($name) interrupted" }
      _ => { report error $"($name) exited with code ($code)" }
    }
  }
}

use pdev

def --env wt [branch: string, --above (-A): string = "origin/main"] {
  but worktree new $branch -A $above
  if $env.LAST_EXIT_CODE != 0 {
    error make { msg: $"Failed to create worktree for ($branch)" }
  }
  let worktree = (but worktree list --json | from json | get active | where refName == $"refs/heads/($branch)" | first)
  cd $worktree.path
}

def --env wdev [branch: string, --above (-A): string = "origin/main"] {
  wt $branch -A $above
  pdev
}

source prompt.nu
source ~/.zoxide.nu
