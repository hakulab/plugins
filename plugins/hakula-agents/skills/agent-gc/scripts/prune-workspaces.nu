#!/usr/bin/env nu

# ==================================================================================================
# Prune Workspaces
# ==================================================================================================
# Remove stale local workspace entries from Claude Code, Codex, and Antigravity CLI config files.
# Strictly remove-only: never adds, enables, or modifies trust or permission values. Runs as a
# read-only dry-run unless `--apply` is passed.
# ==================================================================================================

const EMPTY_DELTA = {
  removed: []
  retained: []
  updated: null
}

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------
def is-record [val: any]: nothing -> bool {
  $val | describe | str starts-with "record"
}

def is-json-list [val: any]: nothing -> bool {
  let kind = ($val | describe)
  ($kind | str starts-with "list") or ($kind | str starts-with "table")
}

def read-json-object [path: path]: nothing -> record {
  let data = (open --raw $path | into string | from json)
  if not (is-record $data) { error make {msg: $"($path): expected top-level JSON object"} }
  $data
}

def is-stale [path: string, prefixes: list<string>]: nothing -> bool {
  if not ($path | str starts-with "/") { return false }
  # Check exclusions before `path exists` so unmounted or hung mount prefixes are never stat'd.
  let excluded = (
    $prefixes
    | any {|prefix|
      let bare = ($prefix | str trim --right --char "/")
      ($path | str starts-with $prefix) or (($bare | is-not-empty) and $path == $bare)
    }
  )
  (not $excluded) and (not ($path | path exists))
}

# --------------------------------------------------------------------------------------------------
# Planning
# --------------------------------------------------------------------------------------------------
def plan-claude [path: path, prefixes: list<string>]: nothing -> record {
  let data = (read-json-object $path)
  if not (is-record $data.projects?) { return $EMPTY_DELTA }

  let keys = ($data.projects | columns)
  let removed = ($keys | where {|key| is-stale $key $prefixes })
  let retained = ($keys | where {|key| not (is-stale $key $prefixes) })
  let updated = if ($removed | is-not-empty) {
    $data
    | upsert projects ($data.projects | reject ...$removed)
    | to json --indent 2
    | $"($in)\n"
  }
  {
    removed: $removed
    retained: $retained
    updated: $updated
  }
}

def toml-header [line: string]: nothing -> oneof<record, nothing> {
  if $line !~ '^\s*\[' { return null }
  let parsed = (try { $line | from toml } catch { null })
  if (is-record $parsed) { $parsed }
}

def flush-pending [kept: list<string>, pending: list<string>]: nothing -> list<string> {
  if ($pending | is-empty) { return $kept }
  let sep = (($kept | is-not-empty) and not ($kept | last | str trim | is-empty))
  if ($pending | any {|line| $line | str trim | str starts-with "#" }) {
    let lead = if $sep and ($pending | first | str trim | is-empty) { [""] } else { [] }
    $kept | append $lead | append ($pending | skip while {|line| $line | str trim | is-empty })
  } else if $sep {
    $kept | append ""
  } else {
    $kept
  }
}

def plan-codex [path: path, prefixes: list<string>]: nothing -> record {
  let text = (open --raw $path | into string)
  let _ = ($text | from toml)

  mut kept: list<string> = []
  mut pending: list<string> = []
  mut skipping = false
  mut removed: list<string> = []
  mut retained: list<string> = []

  for line in ($text | lines) {
    let header = (toml-header $line)
    if $header != null {
      let projects = $header.projects?
      let proj = if (is-record $projects) and ($projects | columns | length) == 1 {
        $projects | columns | first
      }
      if $proj != null and (is-stale $proj $prefixes) {
        $removed = ($removed | append $proj)
        $skipping = true
        $pending = []
      } else {
        if $proj != null { $retained = ($retained | append $proj) }
        if $skipping {
          $kept = (flush-pending $kept $pending)
          $pending = []
          $skipping = false
        }
        $kept = ($kept | append $line)
      }
    } else if $skipping {
      let trimmed = ($line | str trim)
      $pending = if ($trimmed | is-empty) or ($trimmed | str starts-with "#") {
        $pending | append $line
      } else {
        []
      }
    } else {
      $kept = ($kept | append $line)
    }
  }

  let removed_uniq = ($removed | uniq)
  let updated = if ($removed_uniq | is-not-empty) {
    let final = if $skipping {
      $kept | reverse | skip while {|line| $line | str trim | is-empty } | reverse
    } else {
      $kept
    }
    if ($final | is-empty) {
      ""
    } else {
      $"($final | str join "\n")(if ($text | str ends-with "\n") { "\n" } else { "" })"
    }
  }
  {
    removed: $removed_uniq
    retained: ($retained | uniq)
    updated: $updated
  }
}

def plan-gemini [path: path, prefixes: list<string>]: nothing -> record {
  let data = (read-json-object $path)
  if not (is-json-list $data.trustedWorkspaces?) { return $EMPTY_DELTA }

  let stale = {|entry| ($entry | describe) == "string" and (is-stale $entry $prefixes) }
  let removed = ($data.trustedWorkspaces | where $stale)
  let retained = ($data.trustedWorkspaces | where {|entry| not (do $stale $entry) })
  let updated = if ($removed | is-not-empty) {
    $data
    | upsert trustedWorkspaces $retained
    | to json --indent 2
    | $"($in)\n"
  }
  {
    removed: $removed
    retained: $retained
    updated: $updated
  }
}

def plan-targets [home_dir: path, prefixes: list<string>]: nothing -> list<record> {
  [
    [kind rel_path];
    ["claude" ".claude.json"]
    ["codex" ".codex/config.toml"]
    ["gemini" ".gemini/antigravity-cli/settings.json"]
  ]
  | each {|target|
    let path = ($home_dir | path join $target.rel_path)
    if ($path | path exists) {
      let delta = match $target.kind {
        "claude" => { plan-claude $path $prefixes }
        "codex" => { plan-codex $path $prefixes }
        "gemini" => { plan-gemini $path $prefixes }
      }
      $target | insert path $path | merge $delta
    }
  }
  | compact
}

# --------------------------------------------------------------------------------------------------
# Transactions
# --------------------------------------------------------------------------------------------------
def replace-atomic [target: path, source: path, content?: string]: nothing -> nothing {
  let tmp = (mktemp -t "prune-workspaces.XXXXXX" --tmpdir-path ($target | path dirname))
  try {
    ^cp -p $source $tmp
    if $content != null { $content | save -rf $tmp }
    mv -f $tmp $target
  } catch {|err|
    rm -f $tmp
    error make {msg: $"failed to write ($target): ($err.msg)"}
  }
}

def verify-plan [plan: record]: nothing -> nothing {
  let entries = match $plan.kind {
    "claude" => { (read-json-object $plan.path).projects | columns }
    "codex" => {
      (open --raw $plan.path | into string | from toml).projects? | default {} | columns
    }
    "gemini" => {
      (read-json-object $plan.path).trustedWorkspaces
      | where {|entry| ($entry | describe) == "string" }
    }
  }
  let retained = ($plan.retained | where {|entry| ($entry | describe) == "string" })
  if ($plan.removed | any {|entry| $entry in $entries }) {
    error make {msg: $"($plan.path): verification failed, stale entry still present"}
  }
  if ($retained | any {|entry| $entry not-in $entries }) {
    error make {msg: $"($plan.path): verification failed, retained entry missing"}
  }
}

def restore-backups [
  backup_dir: path
  plans: list<record<rel_path: string, path: path>>
]: nothing -> nothing {
  let errors = (
    $plans
    | each {|plan|
      let backup = ($backup_dir | path join $plan.rel_path)
      if not ($backup | path exists) {
        $"missing backup file: ($backup)"
      } else {
        try {
          replace-atomic $plan.path $backup
          null
        } catch {|err| $"($plan.path): ($err.msg)" }
      }
    }
    | compact
  )
  if ($errors | is-not-empty) { error make {msg: ($errors | str join "; ")} }
}

def apply-plans [state_root: path, plans: list<record>]: nothing -> nothing {
  let to_apply = ($plans | where {|plan| $plan.removed | is-not-empty })
  if ($to_apply | is-empty) { return }

  let stamp = (date now | format date "%Y%m%dT%H%M%S")
  let backup_dir = ($state_root | path join $"($stamp)-($nu.pid)")
  mkdir $state_root
  ^chmod 700 $state_root
  mkdir $backup_dir
  ^chmod 700 $backup_dir

  try {
    for plan in $to_apply {
      let backup = ($backup_dir | path join $plan.rel_path)
      mkdir ($backup | path dirname)
      ^cp -p $plan.path $backup
    }
  } catch {|err|
    rm -rf $backup_dir
    print -e $"Error: failed to back up target files: ($err.msg)"
    exit 1
  }

  try {
    for plan in $to_apply { replace-atomic $plan.path $plan.path $plan.updated }
    for plan in $to_apply { verify-plan $plan }
  } catch {|err|
    print -e $"Error: ($err.msg)"
    try {
      restore-backups $backup_dir $to_apply
    } catch {|restore_err|
      print -e $"Rollback failed: ($restore_err.msg)"
      print -e $"Backups preserved at: ($backup_dir)"
      exit 1
    }
    rm -rf $backup_dir
    print -e "Rolled back all modified files from backup."
    exit 1
  }

  rm -rf $backup_dir
}

# --------------------------------------------------------------------------------------------------
# Output
# --------------------------------------------------------------------------------------------------
def print-report [plans: list<record>, apply: bool, as_json: bool]: nothing -> nothing {
  let total = ($plans | each {|plan| $plan.removed | length } | append 0 | math sum)
  if $as_json {
    print (
      {
        mode: (if $apply { "apply" } else { "dry-run" })
        removed_count: $total
        targets: (
          $plans
          | each {|plan|
            {
              path: $plan.path
              removed: $plan.removed
              retained_count: ($plan.retained | length)
            }
          }
        )
      }
      | to json
    )
    return
  }

  if $total == 0 {
    print "No stale local workspace entries found."
    return
  }

  let changed = ($plans | where {|plan| $plan.removed | is-not-empty })
  for plan in $changed {
    let n = ($plan.removed | length)
    print $"($plan.path): ($n) stale (if $n == 1 { 'entry' } else { 'entries' })"
    for entry in $plan.removed { print $"  - ($entry)" }
  }

  let files = ($changed | length)
  let entries_word = if $total == 1 { "entry" } else { "entries" }
  let files_word = if $files == 1 { "file" } else { "files" }
  if $apply {
    print $"Removed ($total) stale ($entries_word) across ($files) ($files_word)."
  } else {
    print $"Dry run: ($total) stale ($entries_word) across ($files) ($files_word). Rerun with --apply to remove them."
  }
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Prune stale local workspace entries from supported agent config files.
def main [
  --apply # Apply removals instead of running a dry-run
  --home: string # Override home directory (defaults to `$env.HOME`)
  --state-dir: string # Override backup root directory
  --exclude-prefix: string = "/Volumes/,/media/,/mnt/" # Comma-separated path prefixes to skip
  --json # Emit machine-readable JSON output
] {
  let home_dir = ($home | default --empty ($env.HOME? | default --empty $nu.home-dir))
  let default_state = (
    $env.XDG_STATE_HOME?
    | default --empty ($home_dir | path join ".local/state")
    | path join "agent-gc"
  )
  let state_root = ($state_dir | default --empty $default_state)
  let prefixes = (
    $exclude_prefix
    | split row ","
    | each {|prefix| $prefix | str trim }
    | where {|prefix| $prefix | is-not-empty }
  )
  let plans = (plan-targets $home_dir $prefixes)

  if $apply { apply-plans $state_root $plans }
  print-report $plans $apply $json
}
