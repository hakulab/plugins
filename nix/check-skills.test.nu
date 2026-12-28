# ==================================================================================================
# Skill Check Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const CHECK_SCRIPT = (path self "check-skills.nu")

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------
def default-plugin-meta [name: string]: nothing -> record {
  {
    name: $name
    version: "1.0.0"
    description: $"Example ($name) plugin"
    author: {
      name: "Example"
      url: "https://example.com"
    }
    repository: "https://example.com/plugins"
    license: "MIT"
  }
}

def default-package-meta [name: string]: nothing -> record {
  {
    name: $name
    version: "1.0.0"
    description: $"Example ($name) plugin"
    authors: ["Example"]
    repository: "https://example.com/plugins"
    license: "MIT"
  }
}

def write-plugin [root: path, spec: record]: nothing -> nothing {
  let plugin_dir = ($root | path join "plugins" $spec.name)
  let claude_dir = ($plugin_dir | path join ".claude-plugin")
  let skill_name = ($spec.skill? | default $"($spec.name)-skill")
  let skill_dir = ($plugin_dir | path join "skills" $skill_name)
  mkdir $claude_dir $skill_dir

  let plugin_json = if "plugin_json" in $spec {
    if ($spec.plugin_json | describe) == "string" {
      $spec.plugin_json
    } else {
      $spec.plugin_json | to json --indent 2
    }
  } else {
    default-plugin-meta $spec.name | to json --indent 2
  }
  $plugin_json | save -f ($claude_dir | path join "plugin.json")

  if "package_toml" in $spec {
    if $spec.package_toml != null {
      let package_toml = if ($spec.package_toml | describe) == "string" {
        $spec.package_toml
      } else {
        $spec.package_toml | to toml
      }
      $package_toml | save -f ($plugin_dir | path join "package.toml")
    }
  } else {
    default-package-meta $spec.name
    | to toml
    | save -f ($plugin_dir | path join "package.toml")
  }

  (
    $"
    ---
    name: ($skill_name)
    description: Example ($skill_name) skill
    ---

    # ($skill_name)
    "
    | str dedent
    | save -f ($skill_dir | path join "SKILL.md")
  )
}

def make-repo [dir_name: string, plugins: list<record>]: nothing -> path {
  let root = ($env.TMPDIR | path join $dir_name)
  mkdir ($root | path join ".claude-plugin")

  {
    name: "example-plugins"
    description: "Example plugins"
    owner: {
      name: "Example"
      url: "https://example.com"
    }
    plugins: (
      $plugins
      | each {|plugin|
        {
          name: $plugin.name
          source: $"./plugins/($plugin.name)"
        }
      }
    )
  }
  | to json --indent 2
  | save -f ($root | path join ".claude-plugin/marketplace.json")

  for plugin in $plugins {
    write-plugin $root $plugin
  }

  $root
}

def split-diagnostics [stderr: string]: nothing -> list<string> {
  $stderr
  | lines
  | reduce --fold [] {|line, acc|
    let is_continuation = (
      ($acc | is-not-empty)
      and (
        ($line | is-empty)
        or ($line =~ '^\s')
        or ($line | str starts-with "Error: ")
      )
    )
    if $is_continuation {
      let last = ($acc | last)
      $acc
      | drop 1
      | append $"($last)\n($line)"
    } else {
      $acc | append $line
    }
  }
}

# --------------------------------------------------------------------------------------------------
# Tests
# --------------------------------------------------------------------------------------------------
def "test valid repo passes" [] {
  let root = (
    make-repo "valid" [
      {
        name: "alpha"
        skill: "demo"
      }
    ]
  )

  let result = (run-script $CHECK_SCRIPT $root)

  assert equal $result.exit_code 0 $result.stderr
  assert equal $result.stderr ""
  assert equal $result.stdout "1 skills in 1 plugins passed\n"
}

def "test package manifest missing and parity errors follow manifest order" [] {
  let mismatched_pkg = {
    name: "other"
    version: "2.0.0"
    description: "Other description"
    authors: []
    repository: "https://example.com/other"
  }
  let root = (
    make-repo "parity-order" [
      {
        name: "alpha"
        package_toml: null
      }
      {
        name: "beta"
        plugin_json: (default-plugin-meta "beta" | reject repository)
        package_toml: $mismatched_pkg
      }
    ]
  )
  let alpha_pkg = ($root | path join "plugins/alpha/package.toml")
  let beta_pkg = ($root | path join "plugins/beta/package.toml")

  let result = (run-script $CHECK_SCRIPT $root)

  assert equal $result.exit_code 1
  assert equal $result.stdout ""
  assert equal ($result.stderr | lines) [
    $"($alpha_pkg): missing"
    $'($beta_pkg): name "other" differs from plugin.json "beta"'
    $'($beta_pkg): version "2.0.0" differs from plugin.json "1.0.0"'
    $'($beta_pkg): description "Other description" differs from plugin.json "Example beta plugin"'
    $"($beta_pkg): authors must be a non-empty list of non-empty strings"
    $'($beta_pkg): repository "https://example.com/other" differs from plugin.json null'
    $'($beta_pkg): license null differs from plugin.json "MIT"'
  ]
}

def "test package authors validation" [] {
  let cases = [
    [slug authors exit_code];
    ["omitted" null 0]
    ["scalar" "Example" 1]
    ["empty-list" [] 1]
    ["blank-entry" ["Example" "  "] 1]
    ["non-string-entry" ["Example" 1] 1]
  ]

  for case in $cases {
    let pkg = if $case.authors == null {
      default-package-meta "alpha" | reject authors
    } else {
      default-package-meta "alpha" | upsert authors $case.authors
    }
    let root = (
      make-repo $"authors-($case.slug)" [
        {
          name: "alpha"
          package_toml: $pkg
        }
      ]
    )
    let pkg_path = ($root | path join "plugins/alpha/package.toml")

    let result = (run-script $CHECK_SCRIPT $root)

    assert equal $result.exit_code $case.exit_code $case.slug
    if $case.exit_code == 0 {
      assert equal $result.stderr "" $case.slug
      assert equal $result.stdout "1 skills in 1 plugins passed\n" $case.slug
    } else {
      assert equal $result.stdout "" $case.slug
      assert equal ($result.stderr | lines) [
        $"($pkg_path): authors must be a non-empty list of non-empty strings"
      ] $case.slug
    }
  }
}

def "test malformed manifests collect errors across sibling plugins" [] {
  let root = (
    make-repo "malformed" [
      {
        name: "bad-json"
        plugin_json: '{"name":'
      }
      {
        name: "empty-json"
        plugin_json: ""
      }
      {
        name: "bad-toml"
        package_toml: "version = ["
      }
      {
        name: "missing-toml"
        package_toml: null
      }
    ]
  )
  let bad_json = ($root | path join "plugins/bad-json/.claude-plugin/plugin.json")
  let empty_json = ($root | path join "plugins/empty-json/.claude-plugin/plugin.json")
  let bad_toml = ($root | path join "plugins/bad-toml/package.toml")
  let missing_toml = ($root | path join "plugins/missing-toml/package.toml")

  let result = (run-script $CHECK_SCRIPT $root)

  assert equal $result.exit_code 1
  assert equal $result.stdout ""
  let diagnostics = (split-diagnostics $result.stderr)
  assert equal ($diagnostics | length) 4 $result.stderr
  assert ($diagnostics.0 | str starts-with $"($bad_json): ") $diagnostics.0
  assert str contains $diagnostics.0 "EOF while parsing a value"
  assert equal $diagnostics.1 $"($empty_json): manifest is not a JSON object"
  assert ($diagnostics.2 | str starts-with $"($bad_toml): ") $diagnostics.2
  assert str contains $diagnostics.2 "TOML parse error"
  assert equal $diagnostics.3 $"($missing_toml): missing"
}
