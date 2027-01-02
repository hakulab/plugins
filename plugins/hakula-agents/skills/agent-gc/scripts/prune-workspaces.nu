#!/usr/bin/env nu

# ==================================================================================================
# Prune Workspaces
# ==================================================================================================
# Remove stale local workspace entries from Claude Code, Codex, and Antigravity CLI config files.
# Strictly remove-only: never adds, enables, or modifies trust or permission values. Runs as a
# read-only dry-run unless `--apply` is passed.
# ==================================================================================================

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
  let text = (open --raw $path | into string)
  let data = ($text | from json)
  if not (is-record $data) {
    error make {msg: $"($path): expected top-level JSON object"}
  }
  $data
}

def parse-exclude-prefixes [raw: string]: nothing -> list<string> {
  $raw
  | split row ","
  | each {|prefix| $prefix | str trim }
  | where {|prefix| $prefix | is-not-empty }
}

def is-excluded [path: string, prefixes: list<string>]: nothing -> bool {
  $prefixes | any {|prefix|
    let bare = ($prefix | str trim --right --char "/")
    ($path | str starts-with $prefix) or (($bare | is-not-empty) and $path == $bare)
  }
}

def is-stale [path: string, prefixes: list<string>]: nothing -> bool {
  (
    ($path | str starts-with "/")
    and (not (is-excluded $path $prefixes))
    and (not ($path | path exists))
  )
}

# --------------------------------------------------------------------------------------------------
# Planning
# --------------------------------------------------------------------------------------------------
def plan-claude [path: path, prefixes: list<string>]: nothing -> record {
  let data = (read-json-object $path)
  if ("projects" not-in $data) or not (is-record $data.projects) {
    return {
      kind: "claude"
      rel_path: ".claude.json"
      path: $path
      removed: []
      retained: []
      updated: null
    }
  }

  let keys = ($data.projects | columns)
  let removed = ($keys | where {|key| is-stale $key $prefixes })
  let retained = ($keys | where {|key| not (is-stale $key $prefixes) })
  let updated = (
    if ($removed | is-empty) {
      null
    } else {
      $data
      | upsert projects ($data.projects | reject ...$removed)
      | to json --indent 2
      | $"($in)\n"
    }
  )

  {
    kind: "claude"
    rel_path: ".claude.json"
    path: $path
    removed: $removed
    retained: $retained
    updated: $updated
  }
}

def parse-toml-header [line: string]: nothing -> oneof<record, nothing> {
  if $line !~ '^\s*\[' {
    return null
  }
  let parsed = (try { $line | from toml } catch { null })
  if $parsed != null and (is-record $parsed) { $parsed } else { null }
}

def codex-project-path [header: record]: nothing -> oneof<string, nothing> {
  if "projects" not-in $header {
    return null
  }
  let projects = $header.projects
  if (is-record $projects) and ($projects | columns | length) == 1 {
    $projects | columns | first
  } else {
    null
  }
}

def flush-pending [kept: list<string>, pending: list<string>]: nothing -> list<string> {
  if ($pending | is-empty) {
    return $kept
  }
  let needs_sep = (
    ($kept | is-not-empty)
    and not ($kept | last | str trim | is-empty)
  )
  if ($pending | any {|line| $line | str trim | str starts-with "#" }) {
    let lead = (
      if $needs_sep and ($pending | first | str trim | is-empty) { [""] } else { [] }
    )
    let tail = ($pending | skip while {|line| $line | str trim | is-empty })
    $kept | append $lead | append $tail
  } else if $needs_sep {
    $kept | append ""
  } else {
    $kept
  }
}

def plan-codex [path: path, prefixes: list<string>]: nothing -> record {
  let text = (open --raw $path | into string)
  let parsed = ($text | from toml)
  if not (is-record $parsed) {
    error make {msg: $"($path): expected TOML document"}
  }

  mut kept: list<string> = []
  mut pending: list<string> = []
  mut skipping = false
  mut removed: list<string> = []
  mut retained: list<string> = []

  for line in ($text | lines) {
    let header = (parse-toml-header $line)
    if $header != null {
      let project_path = (codex-project-path $header)
      if $project_path != null and (is-stale $project_path $prefixes) {
        $removed = ($removed | append $project_path)
        $skipping = true
        $pending = []
      } else {
        if $project_path != null {
          $retained = ($retained | append $project_path)
        }
        if $skipping {
          $kept = (flush-pending $kept $pending)
          $pending = []
          $skipping = false
        }
        $kept = ($kept | append $line)
      }
    } else if $skipping {
      let trimmed = ($line | str trim)
      if ($trimmed | is-empty) or ($trimmed | str starts-with "#") {
        $pending = ($pending | append $line)
      } else {
        $pending = []
      }
    } else {
      $kept = ($kept | append $line)
    }
  }

  let removed_uniq = ($removed | uniq)
  let retained_uniq = ($retained | uniq)
  let updated = (
    if ($removed_uniq | is-empty) {
      null
    } else {
      if $skipping {
        while ($kept | is-not-empty) and ($kept | last | str trim | is-empty) {
          $kept = ($kept | drop 1)
        }
      }
      if ($kept | is-empty) {
        ""
      } else {
        let body = ($kept | str join "\n")
        if ($text | str ends-with "\n") { $"($body)\n" } else { $body }
      }
    }
  )

  {
    kind: "codex"
    rel_path: ".codex/config.toml"
    path: $path
    removed: $removed_uniq
    retained: $retained_uniq
    updated: $updated
  }
}

def plan-gemini [path: path, prefixes: list<string>]: nothing -> record {
  let data = (read-json-object $path)
  if ("trustedWorkspaces" not-in $data) or not (is-json-list $data.trustedWorkspaces) {
    return {
      kind: "gemini"
      rel_path: ".gemini/antigravity-cli/settings.json"
      path: $path
      removed: []
      retained: []
      updated: null
    }
  }

  mut removed: list<string> = []
  mut retained: list<any> = []
  for entry in $data.trustedWorkspaces {
    if ($entry | describe) == "string" and (is-stale $entry $prefixes) {
      $removed = ($removed | append $entry)
    } else {
      $retained = ($retained | append $entry)
    }
  }

  let updated = (
    if ($removed | is-empty) {
      null
    } else {
      $data
      | upsert trustedWorkspaces $retained
      | to json --indent 2
      | $"($in)\n"
    }
  )

  {
    kind: "gemini"
    rel_path: ".gemini/antigravity-cli/settings.json"
    path: $path
    removed: $removed
    retained: $retained
    updated: $updated
  }
}

def plan-targets [home_dir: path, prefixes: list<string>]: nothing -> list<record> {
  let claude_path = ($home_dir | path join ".claude.json")
  let codex_path = ($home_dir | path join ".codex/config.toml")
  let gemini_path = ($home_dir | path join ".gemini/antigravity-cli/settings.json")

  [
    (if ($claude_path | path exists) { plan-claude $claude_path $prefixes })
    (if ($codex_path | path exists) { plan-codex $codex_path $prefixes })
    (if ($gemini_path | path exists) { plan-gemini $gemini_path $prefixes })
  ]
  | compact
}

# --------------------------------------------------------------------------------------------------
# Transactions
# --------------------------------------------------------------------------------------------------
def write-atomic [path: path, content: string]: nothing -> nothing {
  let tmp = (mktemp -t "prune-workspaces.XXXXXX" --tmpdir-path ($path | path dirname))
  try {
    ^cp -p $path $tmp
    $content | save --force $tmp
    mv --force $tmp $path
  } catch {|err|
    rm --force $tmp
    error make {msg: $"failed to write ($path): ($err.msg)"}
  }
}

def verify-plan [plan: record]: nothing -> nothing {
  match $plan.kind {
    "claude" => {
      let parsed = (read-json-object $plan.path)
      if ("projects" not-in $parsed) or not (is-record $parsed.projects) {
        error make {msg: $"($plan.path): verification failed, missing projects object"}
      }
      if ($plan.removed | any {|key| $key in $parsed.projects }) {
        error make {msg: $"($plan.path): verification failed, stale project still present"}
      }
      if ($plan.retained | any {|key| $key not-in $parsed.projects }) {
        error make {msg: $"($plan.path): verification failed, retained project missing"}
      }
    }

    "codex" => {
      let text = (open --raw $plan.path | into string)
      let parsed = ($text | from toml)
      if not (is-record $parsed) {
        error make {msg: $"($plan.path): verification failed, expected TOML document"}
      }
      let projects = ($parsed.projects? | default {})
      if not (is-record $projects) {
        error make {msg: $"($plan.path): verification failed, projects is not a table"}
      }
      let cols = ($projects | columns)
      if ($plan.removed | any {|key| $key in $cols }) {
        error make {msg: $"($plan.path): verification failed, stale project still present"}
      }
      if ($plan.retained | any {|key| $key not-in $cols }) {
        error make {msg: $"($plan.path): verification failed, retained project missing"}
      }
    }

    "gemini" => {
      let parsed = (read-json-object $plan.path)
      if ("trustedWorkspaces" not-in $parsed) or not (is-json-list $parsed.trustedWorkspaces) {
        error make {msg: $"($plan.path): verification failed, trustedWorkspaces is not a list"}
      }
      let actual = ($parsed.trustedWorkspaces | where {|entry| ($entry | describe) == "string" })
      let retained_strings = ($plan.retained | where {|entry| ($entry | describe) == "string" })
      if ($plan.removed | any {|entry| $entry in $actual }) {
        error make {msg: $"($plan.path): verification failed, stale workspace still present"}
      }
      if ($retained_strings | any {|entry| $entry not-in $actual }) {
        error make {msg: $"($plan.path): verification failed, retained workspace missing"}
      }
    }
  }
}

# Atomically restore backed-up target files from `backup_dir`.
export def restore-backups [
  backup_dir: path
  plans: list<record<rel_path: string, path: path>>
]: nothing -> nothing {
  let errors = (
    $plans
    | each {|plan|
      let backup_file = ($backup_dir | path join $plan.rel_path)
      if not ($backup_file | path exists) {
        $"missing backup file: ($backup_file)"
      } else {
        try {
          let tmp = (
            mktemp -t "prune-workspaces.restore.XXXXXX" --tmpdir-path ($plan.path | path dirname)
          )
          try {
            ^cp -p $backup_file $tmp
            mv --force $tmp $plan.path
          } catch {|err|
            rm --force $tmp
            error make {msg: $err.msg}
          }
          null
        } catch {|err|
          $"($plan.path): ($err.msg)"
        }
      }
    }
    | compact
  )
  if ($errors | is-not-empty) {
    error make {msg: ($errors | str join "; ")}
  }
}

def apply-plans [state_root: path, plans: list<record>]: nothing -> nothing {
  let to_apply = ($plans | where {|plan| $plan.removed | is-not-empty })
  if ($to_apply | is-empty) {
    return
  }

  mkdir $state_root
  ^chmod 700 $state_root
  let stamp = (date now | format date "%Y%m%dT%H%M%S")
  let backup_dir = ($state_root | path join $"($stamp)-($nu.pid)")
  mkdir $backup_dir
  ^chmod 700 $backup_dir

  try {
    for plan in $to_apply {
      let backup_file = ($backup_dir | path join $plan.rel_path)
      mkdir ($backup_file | path dirname)
      ^cp -p $plan.path $backup_file
    }
  } catch {|err|
    rm --recursive --force $backup_dir
    print -e $"Error: failed to back up target files: ($err.msg)"
    exit 1
  }

  try {
    for plan in $to_apply {
      write-atomic $plan.path $plan.updated
    }
    for plan in $to_apply {
      verify-plan $plan
    }
  } catch {|err|
    try {
      restore-backups $backup_dir $to_apply
    } catch {|restore_err|
      print -e $"Error: ($err.msg)"
      print -e $"Rollback failed: ($restore_err.msg)"
      print -e $"Backups preserved at: ($backup_dir)"
      exit 1
    }
    rm --recursive --force $backup_dir
    print -e $"Error: ($err.msg)"
    print -e "Rolled back all modified files from backup."
    exit 1
  }

  rm --recursive --force $backup_dir
}

# --------------------------------------------------------------------------------------------------
# Output
# --------------------------------------------------------------------------------------------------
def pluralize [count: int, singular: string, plural: string]: nothing -> string {
  if $count == 1 { $singular } else { $plural }
}

def print-report [plans: list<record>, apply: bool, as_json: bool]: nothing -> nothing {
  let total_removed = (
    $plans
    | each {|plan| $plan.removed | length }
    | append 0
    | math sum
  )

  if $as_json {
    let report = {
      mode: (if $apply { "apply" } else { "dry-run" })
      removed_count: $total_removed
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
    print ($report | to json)
    return
  }

  if $total_removed == 0 {
    print "No stale local workspace entries found."
    return
  }

  let changed = ($plans | where {|plan| $plan.removed | is-not-empty })
  for plan in $changed {
    let count = ($plan.removed | length)
    let word = (pluralize $count "entry" "entries")
    print $"($plan.path): ($count) stale ($word)"
    for entry in $plan.removed {
      print $"  - ($entry)"
    }
  }

  let files = ($changed | length)
  let entry_word = (pluralize $total_removed "entry" "entries")
  let file_word = (pluralize $files "file" "files")
  if $apply {
    print $"Removed ($total_removed) stale ($entry_word) across ($files) ($file_word)."
  } else {
    print $"Dry run: ($total_removed) stale ($entry_word) across ($files) ($file_word). Rerun with --apply to remove them."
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
  let prefixes = (parse-exclude-prefixes $exclude_prefix)
  let plans = (plan-targets $home_dir $prefixes)

  if $apply {
    apply-plans $state_root $plans
  }

  print-report $plans $apply $json
}
