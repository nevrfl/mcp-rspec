require "mcp"
require "rspec/core"
require "rspec/expectations"

require_relative "mcp_rspec/version"
require_relative "mcp_rspec/tool_harness"
require_relative "mcp_rspec/example_group"
require_relative "mcp_rspec/matchers"
require_relative "mcp_rspec/schema_fixture"

RSpec.configure do |config|
  config.add_setting :mcp_fixture_path, default: "spec/fixtures/mcp"
  config.add_setting :mcp_spec_path, default: "spec/mcp"
  config.define_derived_metadata do |metadata|
    next if metadata[:type] || !metadata[:file_path]

    root = defined?(Rails) && Rails.respond_to?(:root) ? Rails.root : nil
    root ||= Dir.pwd
    file = File.expand_path(metadata[:absolute_file_path] || metadata[:file_path], root)
    if Array(config.mcp_spec_path).any? { |path| file.start_with?("#{File.expand_path(path, root)}#{File::SEPARATOR}") }
      metadata[:type] = :mcp
    end
  end
  config.include McpRSpec::ExampleGroup, type: :mcp
end
