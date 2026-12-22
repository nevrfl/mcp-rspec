require "json"
require "yaml"
require "rspec/support/differ"

module McpRSpec
  class FixtureError < StandardError; end

  module SchemaFixture
    EXTENSIONS = %w[.json .yaml .yml].freeze
    module_function

    def load(name)
      root = defined?(Rails) && Rails.respond_to?(:root) ? Rails.root : nil
      directory = File.expand_path(::RSpec.configuration.mcp_fixture_path, root || Dir.pwd)
      path = File.expand_path(name.to_s, directory)
      candidates = if EXTENSIONS.include?(File.extname(path).downcase)
        [path]
      else
        EXTENSIONS.map { |extension| "#{path}#{extension}" }
      end
      files = candidates.select { |candidate| File.file?(candidate) }
      if files.empty?
        raise FixtureError, "Schema fixture not found: #{candidates.join(', ')}"
      elsif files.size > 1
        raise FixtureError, "Multiple schema fixtures found: #{files.join(', ')}"
      end

      file = files.first
      data = if File.extname(file).downcase == ".json"
        JSON.parse(File.read(file))
      else
        YAML.safe_load(File.read(file), aliases: false)
      end
      raise FixtureError, "Schema fixture must be a mapping: #{file}" unless data.is_a?(Hash)

      [file, canonical(data)]
    rescue JSON::ParserError, Psych::Exception => error
      raise FixtureError, "Invalid schema fixture #{file}: #{error.message}"
    end

    def canonical(value)
      JSON.parse(JSON.generate(value))
    end
  end
end

schema_fixture_matcher = lambda do |kind|
  proc do |fixture_name = nil|
    match do |tool|
      schema = tool.public_send("#{kind}_schema")
      default_name = kind == :output ? "#{tool.tool_name}_output" : tool.tool_name
      @fixture_path, fixture = McpRSpec::SchemaFixture.load(fixture_name || default_name)

      begin
        schema_class = kind == :input ? MCP::Tool::InputSchema : MCP::Tool::OutputSchema
        @expected_schema = McpRSpec::SchemaFixture.canonical(schema_class.new(fixture).to_h)
      rescue ArgumentError => error
        raise McpRSpec::FixtureError, "Invalid #{kind} schema fixture #{@fixture_path}: #{error.message}"
      end
      @actual_schema = schema && McpRSpec::SchemaFixture.canonical(schema.to_h)
      @actual_schema == @expected_schema
    end

    failure_message do
      diff = RSpec::Support::Differ.new.diff(@actual_schema, @expected_schema)
      "expected #{kind} schema to match fixture #{@fixture_path}\n#{diff}"
    end
  end
end

RSpec::Matchers.define(:match_input_schema_fixture, &schema_fixture_matcher.call(:input))
RSpec::Matchers.define(:match_output_schema_fixture, &schema_fixture_matcher.call(:output))
RSpec::Matchers.alias_matcher(:match_schema_fixture, :match_input_schema_fixture)
