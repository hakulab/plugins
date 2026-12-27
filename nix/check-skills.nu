#!/usr/bin/env nu

# ==================================================================================================
# Skill Check
# ==================================================================================================
# Checks what installers rely on. Each `SKILL.md` must match its directory name, stay within the
# Agent Skills description limit, and use valid frontmatter fields. Skill names must be unique
# across plugins. Local marketplace entries, `plugins/` directories, `plugin.json` manifests, and
# `package.toml` manifests must agree on the plugins with semantic versions, and external entries
# must declare a URL source.
# ==================================================================================================

# --------------------------------------------------------------------------------------------------
# Constants
# --------------------------------------------------------------------------------------------------
const MAX_DESCRIPTION = 1024
const SEMVER = '^\d+\.\d+\.\d+$'
const ALLOWED_FRONTMATTER_KEYS = [
  "name"
  "description"
  "compatibility"
  "license"
  "metadata"
  "allowed-tools"
  "activation"
  "user-invocable"
  "on-files"
  "on-tools"
  "on-match"
]
const VALID_ACTIVATIONS = ["on-demand" "always"]
const VALID_MATCH_MODES = ["all" "any"]

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------
def directories [dir: path]: nothing -> list<path> {
  ls --full-paths $dir
  | where type == "dir"
  | get name
  | sort
}

# Parse `SKILL.md` YAML frontmatter as a record, or return `{error: ...}`.
def frontmatter [file: path]: nothing -> record {
  let text = try {
    open --raw $file | into string
  } catch {|err|
    return {error: $err.msg}
  }
  let lines = ($text | lines)
  let end = (
    $lines
    | skip 1
    | enumerate
    | where item == "---"
    | first
  )
  if ($lines | first) != "---" or $end == null {
    return {error: "no YAML frontmatter"}
  }
  let meta = try {
    $lines
    | skip 1
    | first $end.index
    | str join "\n"
    | from yaml
  } catch {|err|
    return {error: $err.rendered}
  }
  if not ($meta | describe | str starts-with "record") {
    return {error: "frontmatter is not a mapping"}
  }
  {meta: $meta}
}

def is-external [entry: record]: nothing -> bool {
  $entry.source | describe | str starts-with "record"
}

# --------------------------------------------------------------------------------------------------
# Checks
# --------------------------------------------------------------------------------------------------
def matcher-errors [file: path, key: string, val: any]: nothing -> list<string> {
  if ($val | describe) != "list<string>" or ($val | any {|s| $s | str trim | is-empty }) {
    return [$"($file): ($key) must be a non-empty list of non-empty strings"]
  }
  $val
  | uniq --repeated
  | each {|item| $"($file): ($key) contains duplicate entry ($item | to nuon)" }
}

def skill-errors [skill: path]: nothing -> list<string> {
  let file = ($skill | path join "SKILL.md")
  if not ($file | path exists) {
    return [$"($skill): no SKILL.md"]
  }
  let parsed = (frontmatter $file)
  if "error" in $parsed {
    return [$"($file): ($parsed.error)"]
  }

  let name = ($skill | path basename)
  let meta = $parsed.meta
  let desc = $meta.description?
  [
    (
      $meta
      | columns
      | where {|key| $key not-in $ALLOWED_FRONTMATTER_KEYS }
      | each {|key| $"($file): unknown frontmatter key ($key | to nuon)" }
    )
    (if ($meta.name? | describe) != "string" or $meta.name != $name {
      $"($file): name ($meta.name? | to nuon) differs from its directory ($name)"
    })
    (if ($desc | describe) != "string" or ($desc | str trim | is-empty) {
      $"($file): description is missing"
    } else if ($desc | str length --chars) > $MAX_DESCRIPTION {
      $"($file): description is longer than ($MAX_DESCRIPTION) characters"
    })
    (if "activation" in $meta and (
      ($meta.activation | describe) != "string" or $meta.activation not-in $VALID_ACTIVATIONS
    ) {
      $"($file): activation must be one of ($VALID_ACTIVATIONS | str join ', ')"
    })
    (if "user-invocable" in $meta and ($meta.user-invocable | describe) != "bool" {
      $"($file): user-invocable must be a boolean"
    })
    (
      ["on-files" "on-tools"]
      | where {|key| $key in $meta }
      | each {|key| matcher-errors $file $key ($meta | get $key) }
      | flatten
    )
    (if "on-match" in $meta and (
      ($meta.on-match | describe) != "string" or $meta.on-match not-in $VALID_MATCH_MODES
    ) {
      $"($file): on-match must be one of ($VALID_MATCH_MODES | str join ', ')"
    })
  ]
  | flatten
  | compact
}

def package-manifest-errors [plugin_dir: path, plugin_meta: record]: nothing -> list<string> {
  let manifest = ($plugin_dir | path join "package.toml")
  if not ($manifest | path exists) {
    return [$"($manifest): missing"]
  }
  let pkg = try {
    open $manifest
  } catch {|err|
    return [$"($manifest): ($err.msg)"]
  }
  if not ($pkg | describe | str starts-with "record") {
    return [$"($manifest): manifest is not a table"]
  }
  [
    (if $pkg.name? != $plugin_meta.name? {
      $"($manifest): name ($pkg.name? | to nuon) differs from plugin.json ($plugin_meta.name? | to nuon)"
    })
    (if $pkg.version? != $plugin_meta.version? {
      $"($manifest): version ($pkg.version? | to nuon) differs from plugin.json ($plugin_meta.version? | to nuon)"
    })
    (if $pkg.description? != $plugin_meta.description? {
      $"($manifest): description ($pkg.description? | to nuon) differs from plugin.json ($plugin_meta.description? | to nuon)"
    })
    (if $pkg.license? != $plugin_meta.license? {
      $"($manifest): license ($pkg.license? | to nuon) differs from plugin.json ($plugin_meta.license? | to nuon)"
    })
    (if $pkg.repository? != $plugin_meta.repository? {
      $"($manifest): repository ($pkg.repository? | to nuon) differs from plugin.json ($plugin_meta.repository? | to nuon)"
    })
    (if "authors" in $pkg and (
      ($pkg.authors | describe) != "list<string>"
      or ($pkg.authors | any {|s| $s | str trim | is-empty })
    ) {
      $"($manifest): authors must be a list of non-empty strings"
    })
  ]
  | compact
}

def plugin-errors [root: path, entry: record]: nothing -> list<string> {
  if (is-external $entry) {
    let src = $entry.source
    let valid = (
      $src.source? == "url"
      and ($src.url? | describe) == "string"
      and ($src.url | str trim | is-not-empty)
    )
    if not $valid {
      return [$"marketplace.json: ($entry.name) has invalid external source ($src | to nuon)"]
    }
    return []
  }
  let source = $"./plugins/($entry.name)"
  let manifest = ($root | path join "plugins" $entry.name ".claude-plugin/plugin.json")
  if not ($manifest | path exists) {
    return [$"($manifest): missing"]
  }
  let meta = (open $manifest)
  [
    (if $entry.source != $source {
      $"marketplace.json: ($entry.name) has source ($entry.source | to nuon), expected ($source)"
    })
    (if $meta.name? != $entry.name {
      $"($manifest): name differs from its marketplace entry ($entry.name)"
    })
    (if ($meta.version? | describe) != "string" or $meta.version !~ $SEMVER {
      $"($manifest): version is not valid semantic versioning"
    })
    (if ($meta.description? | describe) != "string" or ($meta.description | str trim | is-empty) {
      $"($manifest): description is missing"
    })
    (package-manifest-errors ($root | path join "plugins" $entry.name) $meta)
  ]
  | flatten
  | compact
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------
# Check the marketplace and skills under `root`, printing every error and exiting nonzero on any.
def main [
  root: path # Repository root holding `.claude-plugin/` and `plugins/`
] {
  let entries = (open ($root | path join ".claude-plugin/marketplace.json")).plugins
  let plugin_dirs = (directories ($root | path join "plugins"))
  let plugins = ($plugin_dirs | path basename)
  let local_named = (
    $entries
    | where {|entry| not (is-external $entry) }
    | get name
    | sort
  )
  let skill_dirs = ($plugin_dirs | each {|dir| $dir | path join "skills" })
  let skills = (
    $skill_dirs
    | where {|dir| $dir | path exists }
    | each {|dir| directories $dir }
    | flatten
  )

  let errors = (
    [
      (if $local_named != $plugins {
        $"marketplace.json: local entries ($local_named | to nuon) differ from plugins/ ($plugins | to nuon)"
      })
      (
        $entries
        | get name
        | uniq --repeated
        | each {|name| $"marketplace.json: duplicate plugin ($name)" }
      )
      (
        $skill_dirs
        | where {|dir| not ($dir | path exists) }
        | each {|dir| $"($dir): missing" }
      )
      (
        $entries
        | each {|entry| plugin-errors $root $entry }
        | flatten
      )
      (
        $skills
        | each {|skill| skill-errors $skill }
        | flatten
      )
      (
        $skills
        | path basename
        | uniq --repeated
        | each {|name| $"skill ($name) is in several plugins" }
      )
    ]
    | flatten
    | compact
  )

  for error in $errors { print -e $error }
  if ($errors | is-not-empty) {
    exit 1
  }
  print $"($skills | length) skills in ($plugins | length) plugins passed"
}
