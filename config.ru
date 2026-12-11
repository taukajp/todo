# frozen_string_literal: true

require_relative "lib/todo"

Todo::Database.connect!
run Todo::Web::App
