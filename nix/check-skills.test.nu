#!/usr/bin/env nu

# ==================================================================================================
# Skill Check Tests
# ==================================================================================================
# Verifies frontmatter schema validation in `check-skills.nu` against isolated fixture trees.
# ==================================================================================================

use std/assert

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "check-skills.nu")
const PLUGIN_NAME = "demo"
const SKILL_NAME = "sample"

def with-base [extra: string]: nothing -> string {
  $"name: ($SKILL_NAME)\ndescription: A sample skill.\n($extra)"
}

def write-fixture [root: path, frontmatter: string]: nothing -> nothing {
  let marketplace = {
    plugins: [
      {
        name: $PLUGIN_NAME
        source: $"./plugins/($PLUGIN_NAME)"
      }
    ]
  }
  let manifest = {
    name: $PLUGIN_NAME
    version: "1.0.0"
  }

  mkdir ($root | path join ".claude-plugin")
  $marketplace
  | to json
  | save --force ($root | path join ".claude-plugin/marketplace.json")

  let plugin_meta = ($root | path join "plugins" $PLUGIN_NAME ".claude-plugin")
  mkdir $plugin_meta
  $manifest
  | to json
  | save --force ($plugin_meta | path join "plugin.json")

  let skill_dir = ($root | path join "plugins" $PLUGIN_NAME "skills" $SKILL_NAME)
  mkdir $skill_dir
  $"---\n($frontmatter)\n---\n\n# Sample\n"
  | save --force ($skill_dir | path join "SKILL.md")
}

def run-check [frontmatter: string]: nothing -> record {
  let root = (mktemp -d)
  let skill_file = ($root | path join "plugins" $PLUGIN_NAME "skills" $SKILL_NAME "SKILL.md")
  let result = try {
    write-fixture $root $frontmatter
    ^$nu.current-exe --no-config-file $SCRIPT $root | complete
  } catch {|err|
    rm -rf $root
    error make {msg: $err.msg}
  }
  rm -rf $root
  {
    exit_code: $result.exit_code
    stdout: $result.stdout
    stderr: $result.stderr
    file: $skill_file
  }
}

def test-valid-frontmatter []: nothing -> nothing {
  let cases = [
    {
      name: "minimal"
      frontmatter: $"name: ($SKILL_NAME)\ndescription: A sample skill."
    }
    {
      name: "activation always"
      frontmatter: (with-base "activation: always")
    }
    {
      name: "activation on-demand"
      frontmatter: (with-base "activation: on-demand")
    }
    {
      name: "user-invocable true"
      frontmatter: (with-base "user-invocable: true")
    }
    {
      name: "user-invocable false"
      frontmatter: (with-base "user-invocable: false")
    }
    {
      name: "on-files"
      frontmatter: (with-base "on-files: ['**/*.nu', '**/*.nuon']")
    }
    {
      name: "on-tools"
      frontmatter: (with-base "on-tools: ['edit', 'write']")
    }
    {
      name: "combined optional fields"
      frontmatter: (
        with-base (
          [
            "compatibility: claude"
            "license: MIT"
            "metadata:"
            "  author: example"
            "allowed-tools: Read"
            "activation: always"
            "user-invocable: false"
            "on-files: ['**/*.nu']"
            "on-tools: ['edit', 'write']"
          ]
          | str join "\n"
        )
      )
    }
  ]

  for case in $cases {
    let result = (run-check $case.frontmatter)

    assert equal {
      exit_code: $result.exit_code
      stdout: ($result.stdout | str trim)
      stderr: $result.stderr
    } {
      exit_code: 0
      stdout: "1 skills in 1 plugins passed"
      stderr: ""
    } $case.name
  }
}

def test-invalid-frontmatter []: nothing -> nothing {
  let cases = [
    {
      name: "legacy snake_case user_invocable"
      frontmatter: (with-base "user_invocable: true")
      error: 'unknown frontmatter key "user_invocable"'
    }
    {
      name: "legacy snake_case on_files"
      frontmatter: (with-base "on_files: ['**/*.nu']")
      error: 'unknown frontmatter key "on_files"'
    }
    {
      name: "legacy snake_case on_tools"
      frontmatter: (with-base "on_tools: ['edit']")
      error: 'unknown frontmatter key "on_tools"'
    }
    {
      name: "legacy activation on_demand"
      frontmatter: (with-base "activation: on_demand")
      error: "activation must be one of on-demand, always"
    }
    {
      name: "unknown frontmatter key typo"
      frontmatter: (with-base "on-file: ['**/*.nu']")
      error: 'unknown frontmatter key "on-file"'
    }
    {
      name: "version in SKILL.md"
      frontmatter: (with-base "version: '1.0.0'")
      error: "version belongs in plugin.json"
    }
    {
      name: "non-string name"
      frontmatter: "name: 123\ndescription: A sample skill."
      error: $"name 123 differs from its directory ($SKILL_NAME)"
    }
    {
      name: "invalid activation value"
      frontmatter: (with-base "activation: manual")
      error: "activation must be one of on-demand, always"
    }
    {
      name: "non-string activation"
      frontmatter: (with-base "activation: true")
      error: "activation must be one of on-demand, always"
    }
    {
      name: "string user-invocable"
      frontmatter: (with-base "user-invocable: 'true'")
      error: "user-invocable must be a boolean"
    }
    {
      name: "integer user-invocable"
      frontmatter: (with-base "user-invocable: 1")
      error: "user-invocable must be a boolean"
    }
    {
      name: "empty on-files list"
      frontmatter: (with-base "on-files: []")
      error: "on-files must be a non-empty list of strings"
    }
    {
      name: "non-list on-files"
      frontmatter: (with-base "on-files: '**/*.nu'")
      error: "on-files must be a non-empty list of strings"
    }
    {
      name: "non-string on-files item"
      frontmatter: (with-base "on-files: [123]")
      error: "on-files items must be non-empty strings"
    }
    {
      name: "whitespace-only on-files item"
      frontmatter: (with-base "on-files: ['   ']")
      error: "on-files items must be non-empty strings"
    }
    {
      name: "empty on-tools list"
      frontmatter: (with-base "on-tools: []")
      error: "on-tools must be a non-empty list of strings"
    }
    {
      name: "non-list on-tools"
      frontmatter: (with-base "on-tools: 'edit'")
      error: "on-tools must be a non-empty list of strings"
    }
    {
      name: "non-string on-tools item"
      frontmatter: (with-base "on-tools: [123]")
      error: "on-tools items must be non-empty strings"
    }
    {
      name: "whitespace-only on-tools item"
      frontmatter: (with-base "on-tools: ['   ']")
      error: "on-tools items must be non-empty strings"
    }
  ]

  for case in $cases {
    let result = (run-check $case.frontmatter)

    assert equal {
      exit_code: $result.exit_code
      stdout: $result.stdout
      stderr: ($result.stderr | lines)
    } {
      exit_code: 1
      stdout: ""
      stderr: [$"($result.file): ($case.error)"]
    } $case.name
  }
}

# Run the frontmatter validation test suite for `check-skills.nu`.
def main [] {
  test-valid-frontmatter
  test-invalid-frontmatter
}
