# ==================================================================================================
# Prune Workspaces Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]
use ./prune-workspaces.nu [restore-backups]

const SCRIPT = path self "./prune-workspaces.nu"

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------

def make-fixture [name: string = "case"]: nothing -> record {
  let root = ($env.TMPDIR | path join $name)
  let home = ($root | path join "home")
  let state = ($root | path join "state")
  let existing = ($root | path join "workspaces/active-app")
  let missing = ($root | path join "workspaces/deleted-app")
  mkdir $home $existing

  {
    root: $root
    home: $home
    state: $state
    existing: $existing
    missing: $missing
    claude: ($home | path join ".claude.json")
    codex: ($home | path join ".codex/config.toml")
    gemini: ($home | path join ".gemini/antigravity-cli/settings.json")
  }
}

def write-target [path: path, content: string]: nothing -> nothing {
  mkdir ($path | path dirname)
  $content | save --raw --force $path
}

def --wrapped run-prune [home: path, state: path, ...args: string]: nothing -> record {
  (
    run-script $SCRIPT
      --home $home
      --state-dir $state
      ...$args
  )
}

def read-raw [path: path]: nothing -> string {
  open --raw $path | into string
}

# --------------------------------------------------------------------------------------------------
# Dry-run reporting
# --------------------------------------------------------------------------------------------------

def "test dry-run leaves configs byte-identical and reports human and json output" [] {
  let fx = (make-fixture)
  let claude_raw = (
    {
      theme: "dark"
      projects: {
        ($fx.existing): {hasTrustDialogAccepted: true}
        ($fx.missing): {hasTrustDialogAccepted: false}
        "/Volumes/Backup/app": {hasTrustDialogAccepted: true}
      }
    }
    | to json --raw
  )
  let codex_raw = (
    $'
    model = "gpt-5"

    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($fx.missing)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  let gemini_raw = (
    {
      trustedWorkspaces: [
        $fx.existing
        $fx.missing
        "/mnt/share/app"
      ]
    }
    | to json --raw
  )
  write-target $fx.claude $claude_raw
  write-target $fx.codex $codex_raw
  write-target $fx.gemini $gemini_raw

  let human = (run-prune $fx.home $fx.state)
  assert equal $human.exit_code 0 $human.stderr
  let json_run = (run-prune $fx.home $fx.state --json)
  assert equal $json_run.exit_code 0 $json_run.stderr

  assert equal $human.stderr ""
  assert equal $json_run.stderr ""
  assert equal (read-raw $fx.claude) $claude_raw
  assert equal (read-raw $fx.codex) $codex_raw
  assert equal (read-raw $fx.gemini) $gemini_raw
  assert (not ($fx.state | path exists))

  let expected_human = (
    [
      $"($fx.claude): 1 stale entry"
      $"  - ($fx.missing)"
      $"($fx.codex): 1 stale entry"
      $"  - ($fx.missing)"
      $"($fx.gemini): 1 stale entry"
      $"  - ($fx.missing)"
      "Dry run: 3 stale entries across 3 files. Rerun with --apply to remove them."
    ]
    | str join "\n"
    | $"($in)\n"
  )
  assert equal $human.stdout $expected_human
  assert equal ($json_run.stdout | from json) {
    mode: "dry-run"
    removed_count: 3
    targets: [
      {
        path: $fx.claude
        removed: [$fx.missing]
        retained_count: 2
      }
      {
        path: $fx.codex
        removed: [$fx.missing]
        retained_count: 1
      }
      {
        path: $fx.gemini
        removed: [$fx.missing]
        retained_count: 2
      }
    ]
  }
}

# --------------------------------------------------------------------------------------------------
# Apply and filtering
# --------------------------------------------------------------------------------------------------

def "test apply prunes missing paths and preserves existing, unrelated, and excluded entries" [] {
  let fx = (make-fixture)
  let near_miss = "/Volumes2/missing-app"
  let missing_dots = ($fx.root | path join "workspaces/app.v1/my repo")
  let claude_input = {
    theme: "dark"
    numStartups: 7
    projects: {
      ($fx.existing): {
        hasTrustDialogAccepted: true
        allowedTools: ["Read"]
      }
      ($fx.missing): {hasTrustDialogAccepted: false}
      ($missing_dots): {hasTrustDialogAccepted: true}
      ($near_miss): {hasTrustDialogAccepted: true}
      "/Volumes/Backup/repo": {hasTrustDialogAccepted: true}
      "/Volumes": {hasTrustDialogAccepted: true}
      "/media/usb/repo": {hasTrustDialogAccepted: true}
      "/media": {hasTrustDialogAccepted: true}
      "/mnt/share/repo": {hasTrustDialogAccepted: true}
      "/mnt": {hasTrustDialogAccepted: true}
      "relative/workspace": {hasTrustDialogAccepted: false}
    }
  }
  let codex_input = (
    $'
    model = "gpt-5"

    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($fx.missing)"]
    trust_level = "trusted"

    [projects."/Volumes/Archive/repo"]
    trust_level = "untrusted"

    [projects."/mnt"]
    trust_level = "trusted"
    '
    | str dedent
  )
  let gemini_input = {
    security: {auth: "oauth"}
    trustedWorkspaces: [
      $fx.existing
      $fx.missing
      "/Volumes/External/app"
      "/media"
      {path: "/missing/ignored", note: "object"}
      42
      true
    ]
  }
  write-target $fx.claude ($claude_input | to json --indent 2)
  write-target $fx.codex $codex_input
  write-target $fx.gemini ($gemini_input | to json --indent 2)

  let result = (run-prune $fx.home $fx.state --apply --json)
  assert equal $result.exit_code 0 $result.stderr

  assert equal $result.stderr ""
  assert equal ($result.stdout | from json) {
    mode: "apply"
    removed_count: 5
    targets: [
      {
        path: $fx.claude
        removed: [$fx.missing $missing_dots $near_miss]
        retained_count: 8
      }
      {
        path: $fx.codex
        removed: [$fx.missing]
        retained_count: 3
      }
      {
        path: $fx.gemini
        removed: [$fx.missing]
        retained_count: 6
      }
    ]
  }

  assert equal (open --raw $fx.claude | from json) {
    theme: "dark"
    numStartups: 7
    projects: {
      ($fx.existing): {
        hasTrustDialogAccepted: true
        allowedTools: ["Read"]
      }
      "/Volumes/Backup/repo": {hasTrustDialogAccepted: true}
      "/Volumes": {hasTrustDialogAccepted: true}
      "/media/usb/repo": {hasTrustDialogAccepted: true}
      "/media": {hasTrustDialogAccepted: true}
      "/mnt/share/repo": {hasTrustDialogAccepted: true}
      "/mnt": {hasTrustDialogAccepted: true}
      "relative/workspace": {hasTrustDialogAccepted: false}
    }
  }
  assert equal (open --raw $fx.codex | from toml) {
    model: "gpt-5"
    projects: {
      ($fx.existing): {trust_level: "trusted"}
      "/Volumes/Archive/repo": {trust_level: "untrusted"}
      "/mnt": {trust_level: "trusted"}
    }
  }
  assert equal (open --raw $fx.gemini | from json) {
    security: {auth: "oauth"}
    trustedWorkspaces: [
      $fx.existing
      "/Volumes/External/app"
      "/media"
      {path: "/missing/ignored", note: "object"}
      42
      true
    ]
  }
  assert equal (ls --all $fx.state) []
}

def "test apply honors custom exclude-prefix and empty exclusions" [] {
  let cases = [
    {
      name: "custom prefixes"
      exclude_prefix: "/opt/remote/, /srv/mounted"
      workspaces: [
        "/opt/remote/app"
        "/opt/remote"
        "/opt/remote2/app"
        "/srv/mounted/app"
        "/srv/mounted"
        "/Volumes/Drive/app"
      ]
      expected_removed: [
        "/opt/remote2/app"
        "/Volumes/Drive/app"
      ]
      expected_retained: [
        "/opt/remote/app"
        "/opt/remote"
        "/srv/mounted/app"
        "/srv/mounted"
      ]
    }
    {
      name: "empty exclusions"
      exclude_prefix: ""
      workspaces: [
        "/Volumes/Drive/app"
        "/media/disk/app"
        "/mnt/net/app"
      ]
      expected_removed: [
        "/Volumes/Drive/app"
        "/media/disk/app"
        "/mnt/net/app"
      ]
      expected_retained: []
    }
  ]

  for case in $cases {
    let fx = (make-fixture $case.name)
    write-target $fx.gemini ({trustedWorkspaces: $case.workspaces} | to json --indent 2)

    let result = (
      run-prune $fx.home $fx.state
        --apply
        --exclude-prefix $case.exclude_prefix
        --json
    )
    assert equal $result.exit_code 0 $"($case.name): ($result.stderr)"

    assert equal ($result.stdout | from json) {
      mode: "apply"
      removed_count: ($case.expected_removed | length)
      targets: [
        {
          path: $fx.gemini
          removed: $case.expected_removed
          retained_count: ($case.expected_retained | length)
        }
      ]
    } $case.name
    let actual = (open --raw $fx.gemini | from json).trustedWorkspaces
    assert equal $actual $case.expected_retained $case.name
  }
}

# --------------------------------------------------------------------------------------------------
# Codex TOML formatting
# --------------------------------------------------------------------------------------------------

def "test codex apply preserves comments, formatting, other sections, and trailing layout" [] {
  let fx = (make-fixture)
  let stale_one = ($fx.root | path join "workspaces/stale-one")
  let stale_two = ($fx.root | path join "workspaces/stale-two")
  let stale_last = ($fx.root | path join "workspaces/stale-last")
  let input = (
    $'
    # Top comment
    model = "gpt-5"

    [features]
    shell_snapshot = true

    [[mcp_servers]]
    name = "docs"
    [projects."($stale_one)"]
    # Internal comment removed with stale section
    trust_level = "trusted"

    # Lead comment for kept project
    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($stale_two)"]
    trust_level = "trusted"

    [notice]
    hide_banner = true

    [projects."($stale_last)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  let expected = (
    $'
    # Top comment
    model = "gpt-5"

    [features]
    shell_snapshot = true

    [[mcp_servers]]
    name = "docs"

    # Lead comment for kept project
    [projects."($fx.existing)"]
    trust_level = "trusted"

    [notice]
    hide_banner = true
    '
    | str dedent
  )
  write-target $fx.codex $input

  let result = (run-prune $fx.home $fx.state --apply)
  assert equal $result.exit_code 0 $result.stderr

  assert equal (read-raw $fx.codex) $expected
  let expected_stdout = (
    [
      $"($fx.codex): 3 stale entries"
      $"  - ($stale_one)"
      $"  - ($stale_two)"
      $"  - ($stale_last)"
      "Removed 3 stale entries across 1 file."
    ]
    | str join "\n"
    | $"($in)\n"
  )
  assert equal $result.stdout $expected_stdout
}

def "test codex apply preserves missing trailing newline and handles empty result" [] {
  let no_nl = (make-fixture "no-trailing-newline")
  let no_nl_input = (
    $'
    [projects."($no_nl.missing)"]
    trust_level = "trusted"

    # Kept after initial stale section
    [projects."($no_nl.existing)"]
    trust_level = "trusted"
    '
    | str dedent
    | str trim --right --char "\n"
  )
  let no_nl_expected = (
    $'
    # Kept after initial stale section
    [projects."($no_nl.existing)"]
    trust_level = "trusted"
    '
    | str dedent
    | str trim --right --char "\n"
  )
  write-target $no_nl.codex $no_nl_input

  let no_nl_result = (run-prune $no_nl.home $no_nl.state --apply)
  assert equal $no_nl_result.exit_code 0 $no_nl_result.stderr

  assert equal (read-raw $no_nl.codex) $no_nl_expected
  assert (not ((read-raw $no_nl.codex) | str ends-with "\n"))

  let all_stale = (make-fixture "all-stale")
  let all_stale_input = (
    $'
    [projects."($all_stale.missing)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  write-target $all_stale.codex $all_stale_input

  let all_stale_result = (run-prune $all_stale.home $all_stale.state --apply)
  assert equal $all_stale_result.exit_code 0 $all_stale_result.stderr

  assert equal (read-raw $all_stale.codex) ""
  assert str contains $all_stale_result.stdout "Removed 1 stale entry across 1 file."
}

# --------------------------------------------------------------------------------------------------
# Transactions and rollback
# --------------------------------------------------------------------------------------------------

def "test restore-backups restores original bytes and errors when a backup is missing" [] {
  let fx = (make-fixture)
  let backup_dir = ($fx.root | path join "backup")
  let claude_orig = '{"projects":{"/home/u/src/a":{}}}'
  let codex_orig = (
    '
    [projects."/home/u/src/a"]
    trust_level = "trusted"
    '
    | str dedent
  )
  write-target $fx.claude '{"projects":{}}'
  write-target $fx.codex ""
  write-target ($backup_dir | path join ".claude.json") $claude_orig
  write-target ($backup_dir | path join ".codex/config.toml") $codex_orig
  let plans = [
    {
      rel_path: ".claude.json"
      path: $fx.claude
    }
    {
      rel_path: ".codex/config.toml"
      path: $fx.codex
    }
  ]

  restore-backups $backup_dir $plans

  assert equal (read-raw $fx.claude) $claude_orig
  assert equal (read-raw $fx.codex) $codex_orig
  assert equal (ls --all $fx.home | get name | path basename | sort) [".claude.json" ".codex"]
  assert equal (ls --all ($fx.codex | path dirname) | get name | path basename) ["config.toml"]

  write-target $fx.claude '{"projects":{}}'
  write-target $fx.codex "changed\n"
  rm ($backup_dir | path join ".codex/config.toml")

  let err_msg = (
    try {
      restore-backups $backup_dir $plans
      null
    } catch {|err|
      $err.msg
    }
  )

  assert ($err_msg != null)
  assert str contains $err_msg "missing backup file:"
  assert str contains $err_msg ".codex/config.toml"
  assert equal (read-raw $fx.claude) $claude_orig
  assert equal (read-raw $fx.codex) "changed\n"
}

def "test apply rolls back modified targets and cleans backups when a later write fails" [] {
  let fx = (make-fixture)
  let claude_orig = (
    {
      projects: {
        ($fx.existing): {hasTrustDialogAccepted: true}
        ($fx.missing): {hasTrustDialogAccepted: false}
      }
    }
    | to json --raw
  )
  let codex_orig = (
    $'
    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($fx.missing)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  write-target $fx.claude $claude_orig
  write-target $fx.codex $codex_orig
  # Read-only target makes `write-atomic` fail after `cp -p`, while rollback in a writable
  # directory still succeeds.
  ^chmod 400 $fx.codex

  let result = (run-prune $fx.home $fx.state --apply)

  assert equal $result.exit_code 1
  assert str contains $result.stderr $"Error: failed to write ($fx.codex)"
  assert str contains $result.stderr "Rolled back all modified files from backup."
  assert equal (read-raw $fx.claude) $claude_orig
  assert equal (read-raw $fx.codex) $codex_orig
  assert equal (ls --all $fx.state) []
  assert equal (ls --all $fx.home | get name | path basename | sort) [".claude.json" ".codex"]
  assert equal (ls --all ($fx.codex | path dirname) | get name | path basename) ["config.toml"]
}

def "test apply preserves backups when rollback fails" [] {
  let fx = (make-fixture)
  let claude_orig = (
    {
      projects: {
        ($fx.existing): {hasTrustDialogAccepted: true}
        ($fx.missing): {hasTrustDialogAccepted: false}
      }
    }
    | to json --raw
  )
  let codex_orig = (
    $'
    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($fx.missing)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  write-target $fx.claude $claude_orig
  write-target $fx.codex $codex_orig
  let codex_dir = ($fx.codex | path dirname)
  # Read-only directory lets backup reads succeed but blocks temp creation in both write and
  # rollback.
  ^chmod 500 $codex_dir

  let result = (run-prune $fx.home $fx.state --apply)
  ^chmod 700 $codex_dir

  assert equal $result.exit_code 1
  assert str contains $result.stderr "Rollback failed:"
  assert str contains $result.stderr "Backups preserved at:"
  assert equal (read-raw $fx.claude) $claude_orig
  assert equal (read-raw $fx.codex) $codex_orig

  let backup_dirs = (ls --all $fx.state | get name)
  assert equal ($backup_dirs | length) 1
  let backup_dir = ($backup_dirs | first)
  assert equal (read-raw ($backup_dir | path join ".claude.json")) $claude_orig
  assert equal (read-raw ($backup_dir | path join ".codex/config.toml")) $codex_orig
}

# --------------------------------------------------------------------------------------------------
# Edge cases
# --------------------------------------------------------------------------------------------------

def "test missing config files and missing registry keys are safe no-ops" [] {
  let empty = (make-fixture "empty-home")

  let dry_human = (run-prune $empty.home $empty.state)
  assert equal $dry_human.exit_code 0 $dry_human.stderr
  let apply_json = (run-prune $empty.home $empty.state --apply --json)
  assert equal $apply_json.exit_code 0 $apply_json.stderr

  assert equal $dry_human.stdout "No stale local workspace entries found.\n"
  assert equal ($apply_json.stdout | from json) {
    mode: "apply"
    removed_count: 0
    targets: []
  }
  assert (not ($empty.state | path exists))

  let noop_cases = [
    {
      name: "missing-keys"
      claude: '{"theme":"dark"}'
      codex: (
        '
        model = "gpt-5"
        '
        | str dedent
      )
      gemini: '{"security":{"auth":"oauth"}}'
    }
    {
      name: "wrong-key-types"
      claude: '{"theme":"dark","projects":"not-a-record"}'
      codex: (
        '
        [projects]
        '
        | str dedent
      )
      gemini: '{"trustedWorkspaces":{"not":"a-list"}}'
    }
  ]

  for case in $noop_cases {
    let fx = (make-fixture $case.name)
    write-target $fx.claude $case.claude
    write-target $fx.codex $case.codex
    write-target $fx.gemini $case.gemini

    let result = (run-prune $fx.home $fx.state --apply)
    assert equal $result.exit_code 0 $"($case.name): ($result.stderr)"

    assert equal $result.stdout "No stale local workspace entries found.\n" $case.name
    assert equal (read-raw $fx.claude) $case.claude $case.name
    assert equal (read-raw $fx.codex) $case.codex $case.name
    assert equal (read-raw $fx.gemini) $case.gemini $case.name
    assert (not ($fx.state | path exists)) $case.name
  }
}

def "test malformed config files fail with nonzero exit" [] {
  let cases = [
    {
      name: "claude json array"
      rel_path: ".claude.json"
      content: '["/home/u/src/missing"]'
      expected_err: "expected top-level JSON object"
    }
    {
      name: "claude json string"
      rel_path: ".claude.json"
      content: '"not-an-object"'
      expected_err: "expected top-level JSON object"
    }
    {
      name: "claude invalid json"
      rel_path: ".claude.json"
      content: "{broken"
      expected_err: ""
    }
    {
      name: "gemini json array"
      rel_path: ".gemini/antigravity-cli/settings.json"
      content: '["/home/u/src/missing"]'
      expected_err: "expected top-level JSON object"
    }
    {
      name: "codex invalid toml"
      rel_path: ".codex/config.toml"
      content: '[projects."/home/u/src/missing"'
      expected_err: ""
    }
  ]

  for case in $cases {
    let fx = (make-fixture $case.name)
    write-target ($fx.home | path join $case.rel_path) $case.content

    let result = (run-prune $fx.home $fx.state)

    assert ($result.exit_code != 0) $"($case.name): expected nonzero exit"
    assert ($result.stderr | is-not-empty) $"($case.name): expected stderr output"
    if ($case.expected_err | is-not-empty) {
      assert str contains $result.stderr $case.expected_err $case.name
    }
  }
}
