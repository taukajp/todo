# frozen_string_literal: true

require_relative "lib/todo/version"

Gem::Specification.new do |spec|
  spec.name = "todo"
  spec.version = Todo::VERSION
  spec.authors = ["taukajp"]
  spec.summary = "Todo管理CLIツール"
  spec.description = "Thor・Active Record・SQLite3・Sinatra を使った Todo 管理ツール（CLI と Web）"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0.0"

  spec.files = Dir["lib/**/*.rb", "lib/**/*.erb", "config.ru", "exe/*", "config/**/*.yml", "db/.keep", "README.md"]
  spec.bindir = "exe"
  spec.executables = ["todo"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", "~> 8.1"
  spec.add_dependency "erubi", "~> 1.13"
  spec.add_dependency "logger", "~> 1.7"
  spec.add_dependency "puma", "~> 8.2"
  spec.add_dependency "rackup", "~> 2.3"
  spec.add_dependency "sinatra", "~> 4.2"
  spec.add_dependency "sqlite3", "~> 2.10"
  spec.add_dependency "thor", "~> 1.5"
end
