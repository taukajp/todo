# frozen_string_literal: true

require_relative "lib/todo/version"

Gem::Specification.new do |spec|
  spec.name = "todo"
  spec.version = Todo::VERSION
  spec.authors = ["taukajp"]
  spec.summary = "Todo管理CLIツール"
  spec.description = "Thor・Active Record・SQLite3 を使った Todo 管理 CLI"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0.0"

  spec.files = Dir["lib/**/*.rb", "exe/*", "config/**/*.yml", "db/.keep", "README.md"]
  spec.bindir = "exe"
  spec.executables = ["todo"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", "~> 8.1"
  spec.add_dependency "logger", "~> 1.7"
  spec.add_dependency "sqlite3", "~> 2.10"
  spec.add_dependency "thor", "~> 1.5"
end
