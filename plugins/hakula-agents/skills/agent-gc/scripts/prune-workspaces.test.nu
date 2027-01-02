# ==================================================================================================
# Prune Workspaces Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT = path self "./prune-workspaces.nu"

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------
def make-fixture [name: string = "case"]: nothing -> record {
  let root = ($env.TMPDIR | path join $name)
  let home = ($root | path join "home")
  let existing = ($root | path join "workspaces/active-app")
  mkdir $home $existing
  {
    root: $root
    home: $home
    state: ($root | path join "state")
    existing: $existing
    missing: ($root | path join "workspaces/deleted-app")
    claude: ($home | path join ".claude.json")
    codex: ($home | path join ".codex/config.toml")
    gemini: ($home | path join ".gemini/antigravity-cli/settings.json")
  }
}

def write-target [path: path, content: string]: nothing -> nothing {
  mkdir ($path | path dirname)
  $content | save -rf $path
}

def write-pair [fx: record]: nothing -> record {
  let claude = (
    {
      projects: {
        ($fx.existing): {hasTrustDialogAccepted: true}
        ($fx.missing): {hasTrustDialogAccepted: false}
      }
    }
    | to json --raw
  )
  let codex = (
    $'
    [projects."($fx.existing)"]
    trust_level = "trusted"

    [projects."($fx.missing)"]
    trust_level = "trusted"
    '
    | str dedent
  )
  write-target $fx.claude $claude
  write-target $fx.codex $codex
  {
    claude: $claude
    codex: $codex
  }
}

def --wrapped run-prune [home: path, state: path, ...args: string]: nothing -> record {
  run-script $SCRIPT --home $home --state-dir $state ...$args
}

def read-raw [path: path]: nothing -> string {
  open --raw $path | into string
}

def file-mode [path: path]: nothing -> string {
  ls -laD $path | first | get mode
}

def assert-entries [dir: path, expected: list<string>]: nothing -> nothing {
  assert equal (ls -a $dir | get name | path basename | sort) $expected
}

# --------------------------------------------------------------------------------------------------
# Dry-run and apply
# --------------------------------------------------------------------------------------------------
def "test dry-run leaves configs byte-identical and reports human and json output" [] {
  let fx = (make-fixture)
  let orig = (write-pair $fx)
  let gemini = ({trustedWorkspaces: [$fx.existing $fx.missing "/mnt/share/app"]} | to json --raw)
  write-target $fx.gemini $gemini

  let human = (run-prune $fx.home $fx.state)
  assert equal $human.exit_code 0 $human.stderr
  let json_run = (run-prune $fx.home $fx.state --json)
  assert equal $json_run.exit_code 0 $json_run.stderr

  assert equal $human.stderr ""
  assert equal $json_run.stderr ""
  assert equal (read-raw $fx.claude) $orig.claude
  assert equal (read-raw $fx.codex) $orig.codex
  assert equal (read-raw $fx.gemini) $gemini
  assert (not ($fx.state | path exists))
  assert equal $human.stdout (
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
  assert equal ($json_run.stdout | from json) {
    mode: "dry-run"
    removed_count: 3
    targets: [
      [path removed retained_count];
      [$fx.claude [$fx.missing] 1]
      [$fx.codex [$fx.missing] 1]
      [$fx.gemini [$fx.missing] 2]
    ]
  }
}

def "test apply prunes stale paths, preserves permissions and exclusions, and is idempotent" [] {
  let fx = (make-fixture)
  let near_miss = "/Volumes2/missing-app"
  let missing_dots = ($fx.root | path join "workspaces/app.v1/my repo")
  let claude_kept = {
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
  let claude_stale = {
    ($fx.missing): {hasTrustDialogAccepted: false}
    ($missing_dots): {hasTrustDialogAccepted: true}
    ($near_miss): {hasTrustDialogAccepted: true}
  }
  let gemini_kept = [
    $fx.existing
    "/Volumes/External/app"
    "/media"
    {
      path: "/missing/ignored"
      note: "object"
    }
    42
    true
  ]
  write-target $fx.claude (
    {
      theme: "dark"
      projects: ($claude_kept | merge $claude_stale)
    }
    | to json --indent 2
  )
  ^chmod 600 $fx.claude
  write-target $fx.codex (
    $'
    model = "gpt-6.3-astra"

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
  write-target $fx.gemini (
    {
      security: {auth: "oauth"}
      trustedWorkspaces: ($gemini_kept | insert 1 $fx.missing)
    }
    | to json --indent 2
  )

  let first = (run-prune $fx.home $fx.state --apply --json)
  assert equal $first.exit_code 0 $first.stderr

  assert equal $first.stderr ""
  assert equal ($first.stdout | from json) {
    mode: "apply"
    removed_count: 5
    targets: [
      [path removed retained_count];
      [$fx.claude [$fx.missing $missing_dots $near_miss] 8]
      [$fx.codex [$fx.missing] 3]
      [$fx.gemini [$fx.missing] 6]
    ]
  }
  assert equal (open --raw $fx.claude | from json) {
    theme: "dark"
    projects: $claude_kept
  }
  assert equal (open --raw $fx.codex | from toml) {
    model: "gpt-6.3-astra"
    projects: {
      ($fx.existing): {trust_level: "trusted"}
      "/Volumes/Archive/repo": {trust_level: "untrusted"}
      "/mnt": {trust_level: "trusted"}
    }
  }
  assert equal (open --raw $fx.gemini | from json) {
    security: {auth: "oauth"}
    trustedWorkspaces: $gemini_kept
  }
  assert equal (file-mode $fx.claude) "rw-------"
  assert equal (file-mode $fx.state) "rwx------"
  assert equal (ls -a $fx.state) []

  let snap = {
    claude: (read-raw $fx.claude)
    codex: (read-raw $fx.codex)
    gemini: (read-raw $fx.gemini)
  }
  let second = (run-prune $fx.home $fx.state --apply)
  assert equal $second.exit_code 0 $second.stderr

  assert equal $second.stdout "No stale local workspace entries found.\n"
  assert equal (read-raw $fx.claude) $snap.claude
  assert equal (read-raw $fx.codex) $snap.codex
  assert equal (read-raw $fx.gemini) $snap.gemini
  assert equal (ls -a $fx.state) []
}

def "test apply honors custom exclude-prefix and empty exclusions" [] {
  let cases = [
    [name prefix workspaces removed retained];
    [
      "custom"
      "/opt/remote/, /srv/mounted"
      [
        "/opt/remote/app"
        "/opt/remote"
        "/opt/remote2/app"
        "/srv/mounted/app"
        "/srv/mounted"
        "/Volumes/Drive/app"
      ]
      ["/opt/remote2/app" "/Volumes/Drive/app"]
      ["/opt/remote/app" "/opt/remote" "/srv/mounted/app" "/srv/mounted"]
    ]
    [
      "empty"
      ""
      ["/Volumes/Drive/app" "/media/disk/app" "/mnt/net/app"]
      ["/Volumes/Drive/app" "/media/disk/app" "/mnt/net/app"]
      []
    ]
  ]

  for case in $cases {
    let fx = (make-fixture $case.name)
    write-target $fx.gemini ({trustedWorkspaces: $case.workspaces} | to json --indent 2)

    let res = (run-prune $fx.home $fx.state --apply --exclude-prefix $case.prefix --json)
    assert equal $res.exit_code 0 $"($case.name): ($res.stderr)"

    assert equal ($res.stdout | from json) {
      mode: "apply"
      removed_count: ($case.removed | length)
      targets: [[path removed retained_count]; [$fx.gemini $case.removed ($case.retained | length)]]
    } $case.name
    assert equal (open --raw $fx.gemini | from json).trustedWorkspaces $case.retained $case.name
  }
}

# --------------------------------------------------------------------------------------------------
# Codex TOML formatting
# --------------------------------------------------------------------------------------------------
def "test codex apply preserves comments, sections, formatting, and newline edge cases" [] {
  let fx = (make-fixture "codex-full")
  let no_nl = (make-fixture "no-trailing-newline")
  let all_stale = (make-fixture "all-stale")
  let s1 = ($fx.root | path join "workspaces/stale-one")
  let s2 = ($fx.root | path join "workspaces/stale-two")
  let s3 = ($fx.root | path join "workspaces/stale-last")
  let cases = [
    [name fx input expected summary];
    [
      "comments and sections"
      $fx
      (
        $'
        # Top comment
        model = "gpt-6.3-astra"

        [features]
        shell_snapshot = true

        [[mcp_servers]]
        name = "docs"
        [projects."($s1)"]
        # Internal comment removed with stale section
        trust_level = "trusted"

        # Lead comment for kept project
        [projects."($fx.existing)"]
        trust_level = "trusted"

        [projects."($s2)"]
        trust_level = "trusted"

        [notice]
        hide_banner = true

        [projects."($s3)"]
        trust_level = "trusted"
        '
        | str dedent
      )
      (
        $'
        # Top comment
        model = "gpt-6.3-astra"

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
      "Removed 3 stale entries across 1 file."
    ]
    [
      "no trailing newline"
      $no_nl
      (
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
      (
        $'
        # Kept after initial stale section
        [projects."($no_nl.existing)"]
        trust_level = "trusted"
        '
        | str dedent
        | str trim --right --char "\n"
      )
      "Removed 1 stale entry across 1 file."
    ]
    [
      "all stale"
      $all_stale
      (
        $'
        [projects."($all_stale.missing)"]
        trust_level = "trusted"
        '
        | str dedent
      )
      ""
      "Removed 1 stale entry across 1 file."
    ]
  ]

  for case in $cases {
    write-target $case.fx.codex $case.input

    let res = (run-prune $case.fx.home $case.fx.state --apply)
    assert equal $res.exit_code 0 $"($case.name): ($res.stderr)"

    assert equal (read-raw $case.fx.codex) $case.expected $case.name
    assert str contains $res.stdout $case.summary $case.name
  }
}

# --------------------------------------------------------------------------------------------------
# Transactions and rollback
# --------------------------------------------------------------------------------------------------
def "test apply rolls back and cleans backups when a later write fails" [] {
  let fx = (make-fixture)
  let orig = (write-pair $fx)
  # Read-only target fails `save` after `cp -p`, while rollback in a writable dir still succeeds.
  ^chmod 400 $fx.codex

  let res = (run-prune $fx.home $fx.state --apply)

  assert equal $res.exit_code 1
  assert str contains $res.stderr $"Error: failed to write ($fx.codex)"
  assert str contains $res.stderr "Rolled back all modified files from backup."
  assert equal (read-raw $fx.claude) $orig.claude
  assert equal (read-raw $fx.codex) $orig.codex
  assert equal (ls -a $fx.state) []
  assert-entries $fx.home [".claude.json" ".codex"]
  assert-entries ($fx.codex | path dirname) ["config.toml"]
}

def "test apply preserves backups when rollback fails" [] {
  let fx = (make-fixture)
  let orig = (write-pair $fx)
  let codex_dir = ($fx.codex | path dirname)
  # Read-only directory allows backup reads but blocks temp creation in both write and rollback.
  ^chmod 500 $codex_dir

  let res = (run-prune $fx.home $fx.state --apply)
  ^chmod 700 $codex_dir

  assert equal $res.exit_code 1
  assert str contains $res.stderr "Rollback failed:"
  assert str contains $res.stderr "Backups preserved at:"
  assert equal (read-raw $fx.claude) $orig.claude
  assert equal (read-raw $fx.codex) $orig.codex
  let backup_dirs = (ls -a $fx.state | get name)
  assert equal ($backup_dirs | length) 1
  let backup = ($backup_dirs | first)
  assert equal (read-raw ($backup | path join ".claude.json")) $orig.claude
  assert equal (read-raw ($backup | path join ".codex/config.toml")) $orig.codex
}

# --------------------------------------------------------------------------------------------------
# Edge cases
# --------------------------------------------------------------------------------------------------
def "test missing files, missing keys, and wrong key types are safe no-ops" [] {
  let empty = (make-fixture "empty-home")
  let dry = (run-prune $empty.home $empty.state)
  assert equal $dry.exit_code 0 $dry.stderr
  let apply_json = (run-prune $empty.home $empty.state --apply --json)
  assert equal $apply_json.exit_code 0 $apply_json.stderr

  assert equal $dry.stdout "No stale local workspace entries found.\n"
  assert equal ($apply_json.stdout | from json) {
    mode: "apply"
    removed_count: 0
    targets: []
  }
  assert (not ($empty.state | path exists))

  let cases = [
    {
      name: "missing-keys"
      claude: '{"theme":"dark"}'
      codex: "model = \"gpt-6.3-astra\"\n"
      gemini: '{"security":{"auth":"oauth"}}'
    }
    {
      name: "wrong-key-types"
      claude: '{"theme":"dark","projects":"not-a-record"}'
      codex: "[projects]\n"
      gemini: '{"trustedWorkspaces":{"not":"a-list"}}'
    }
  ]

  for case in $cases {
    let fx = (make-fixture $case.name)
    write-target $fx.claude $case.claude
    write-target $fx.codex $case.codex
    write-target $fx.gemini $case.gemini

    let res = (run-prune $fx.home $fx.state --apply)
    assert equal $res.exit_code 0 $"($case.name): ($res.stderr)"

    assert equal $res.stdout "No stale local workspace entries found.\n" $case.name
    assert equal (read-raw $fx.claude) $case.claude $case.name
    assert equal (read-raw $fx.codex) $case.codex $case.name
    assert equal (read-raw $fx.gemini) $case.gemini $case.name
    assert (not ($fx.state | path exists)) $case.name
  }
}

def "test malformed config files fail with nonzero exit" [] {
  let cases = [
    {
      name: "claude array"
      rel: ".claude.json"
      content: '["/home/u/src/missing"]'
      err: "expected top-level JSON object"
    }
    {
      name: "claude string"
      rel: ".claude.json"
      content: '"not-an-object"'
      err: "expected top-level JSON object"
    }
    {
      name: "claude invalid json"
      rel: ".claude.json"
      content: "{broken"
      err: ""
    }
    {
      name: "gemini array"
      rel: ".gemini/antigravity-cli/settings.json"
      content: '["/home/u/src/missing"]'
      err: "expected top-level JSON object"
    }
    {
      name: "codex invalid toml"
      rel: ".codex/config.toml"
      content: '[projects."/home/u/src/missing"'
      err: ""
    }
  ]

  for case in $cases {
    let fx = (make-fixture $case.name)
    write-target ($fx.home | path join $case.rel) $case.content

    let res = (run-prune $fx.home $fx.state)

    assert ($res.exit_code != 0) $"($case.name): expected nonzero exit"
    assert ($res.stderr | is-not-empty) $"($case.name): expected stderr"
    if ($case.err | is-not-empty) {
      assert str contains $res.stderr $case.err $case.name
    }
  }
}
