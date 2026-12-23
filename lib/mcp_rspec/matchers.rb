module McpRSpec
  module MatcherSupport
    module_function

    def schema(tool)
      JSON.parse(JSON.generate(tool.input_schema.to_h))
    end

    def response?(response)
      response.is_a?(MCP::Tool::Response)
    end

    def json_value(value)
      case value
      when Hash
        value.each_with_object({}) { |(key, item), result| result[key.to_s] = json_value(item) }
      when Array
        value.map { |item| json_value(item) }
      when Symbol
        value.to_s
      else
        value
      end
    end

    def texts(response)
      return [] unless response?(response)

      Array(response.content).filter_map do |block|
        next unless block.is_a?(Hash)
        block[:text] || block["text"] if (block[:type] || block["type"]).to_s == "text"
      end
    end
  end
end

RSpec::Matchers.define :have_tool_name do |expected|
  match { |tool| values_match?(expected, tool.tool_name) }
  failure_message { |tool| "expected tool name #{expected.inspect}, got #{tool.tool_name.inspect}" }
end

RSpec::Matchers.define :have_tool_description do |expected|
  match { |tool| values_match?(expected, tool.description) }
  failure_message { |tool| "expected tool description #{expected.inspect}, got #{tool.description.inspect}" }
end

parameter_matcher = lambda do |required|
  proc do |name|
    chain :of_type do |type|
      (@constraints ||= {})["type"] = type.is_a?(Array) ? type.map(&:to_s) : type.to_s
    end

    chain :with_description do |description|
      (@constraints ||= {})["description"] = description
    end

    chain :with_enum do |*values|
      (@constraints ||= {})["enum"] = McpRSpec::MatcherSupport.json_value(values)
    end

    {
      with_minimum: "minimum",
      with_maximum: "maximum",
      with_format: "format",
      with_default: "default",
      with_min_length: "minLength",
      with_max_length: "maxLength",
      with_pattern: "pattern",
      with_min_items: "minItems",
      with_max_items: "maxItems"
    }.each do |method_name, keyword|
      chain method_name do |value|
        expected = case keyword
        when "format"
          value.to_s
        when "pattern"
          value.is_a?(Regexp) ? value.source : value
        else
          McpRSpec::MatcherSupport.json_value(value)
        end
        (@constraints ||= {})[keyword] = expected
      end
    end

    chain :with_items_type do |type|
      (@constraints ||= {})[["items", "type"]] = type.is_a?(Array) ? type.map(&:to_s) : type.to_s
    end

    chain :with_examples do |*values|
      (@constraints ||= {})["examples"] = McpRSpec::MatcherSupport.json_value(values)
    end

    match do |tool|
      schema = McpRSpec::MatcherSupport.schema(tool)
      @required = schema.fetch("required", [])
      @property = schema.fetch("properties", {})[name.to_s]
      is_required = @required.include?(name.to_s)
      matches_presence = case required
      when true
        is_required
      when false
        !@property.nil? && !is_required
      else
        !@property.nil?
      end
      matches_presence && (@constraints || {}).all? do |key, expected|
        parts = Array(key)
        parent = parts.size == 1 ? @property : @property&.dig(*parts[0...-1])
        parent.is_a?(Hash) && parent.key?(parts.last) && values_match?(expected, parent[parts.last])
      end
    end

    failure_message do
      expected = (@constraints || {}).map { |key, value| "#{Array(key).join('.')} #{value.inspect}" }
      qualification = case required
      when true then "required parameter"
      when false then "optional parameter"
      else "parameter"
      end
      message = "expected #{qualification} #{name.inspect}"
      message += " #{expected.join(', ')}" unless expected.empty?
      message += "; got #{@property.inspect}"
      message += ", required parameters: #{@required.inspect}" unless required.nil?
      message
    end
  end
end

RSpec::Matchers.define(:have_param, &parameter_matcher.call(nil))
RSpec::Matchers.define(:have_required_param, &parameter_matcher.call(true))
RSpec::Matchers.define(:have_optional_param, &parameter_matcher.call(false))

RSpec::Matchers.define :have_annotation do |name, expected|
  match do |tool|
    annotations = tool.annotations
    @actual = annotations.public_send(name) if annotations && annotations.respond_to?(name)
    annotations && annotations.respond_to?(name) && values_match?(expected, @actual)
  end

  failure_message { "expected annotation #{name.inspect} to be #{expected.inspect}, got #{@actual.inspect}" }
end

hint_names = [:read_only_hint, :destructive_hint, :idempotent_hint, :open_world_hint].freeze

hint_names.each do |name|
  RSpec::Matchers.define "have_#{name}" do |expected = true|
    match do |tool|
      annotations = tool.annotations
      @actual = annotations&.public_send(name)
      !!annotations && values_match?(expected, @actual)
    end

    failure_message { "expected #{name} to be #{expected.inspect}, got #{@actual.inspect}" }
  end
end

RSpec::Matchers.define :have_hints do |expected|
  match do |tool|
    unless expected.is_a?(Hash) && !expected.empty?
      raise ArgumentError, "have_hints expects a non-empty hash of hint names and boolean values"
    end

    unless expected.keys.all? { |key| key.is_a?(String) || key.is_a?(Symbol) }
      raise ArgumentError, "have_hints expects string or symbol hint names"
    end
    @expected_hints = expected.transform_keys(&:to_sym)
    unless (@expected_hints.keys - hint_names).empty? && @expected_hints.values.all? { |value| value == true || value == false }
      raise ArgumentError, "have_hints accepts #{hint_names.join(', ')} with boolean values"
    end

    annotations = tool.annotations
    @actual_hints = hint_names.to_h { |name| [name, annotations&.public_send(name)] }
    @expected_hints.all? { |name, value| @actual_hints[name] == value }
  end

  failure_message { "expected hints #{@expected_hints.inspect}, got #{@actual_hints.inspect}" }
end

RSpec::Matchers.define :accept_arguments do |arguments|
  match do |tool|
    @validation_error = nil
    begin
      McpRSpec::ToolHarness.validate_arguments(tool, arguments)
    rescue MCP::Tool::InputSchema::ValidationError => error
      @validation_error = error
      false
    end
  end

  failure_message { "expected arguments #{arguments.inspect} to be accepted; #{@validation_error&.message}" }
  failure_message_when_negated { "expected arguments #{arguments.inspect} to be rejected" }
end

RSpec::Matchers.define :be_tool_success do
  match { |response| McpRSpec::MatcherSupport.response?(response) && !response.error? }
  failure_message { |response| "expected a successful MCP tool response, got #{response.inspect}" }
end

RSpec::Matchers.define :be_tool_error do
  chain :with_message do |message|
    @expected_message = message
  end

  match do |response|
    McpRSpec::MatcherSupport.response?(response) && response.error? &&
      (!defined?(@expected_message) ||
        McpRSpec::MatcherSupport.texts(response).any? { |text| values_match?(@expected_message, text) })
  end

  failure_message { |response| "expected an MCP error response#{' with matching text' if defined?(@expected_message)}, got #{response.inspect}" }
end

RSpec::Matchers.define :have_text do |expected|
  match do |response|
    @texts = McpRSpec::MatcherSupport.texts(response)
    @texts.any? { |text| values_match?(expected, text) }
  end

  failure_message { "expected text matching #{expected.inspect}, got #{@texts.inspect}" }
end

RSpec::Matchers.define :have_structured_content do |expected|
  match do |response|
    McpRSpec::MatcherSupport.response?(response) &&
      response.to_h.key?(:structuredContent) &&
      values_match?(expected, response.structured_content)
  end

  failure_message { |response| "expected structured content matching #{expected.inspect}, got #{response.inspect}" }
end
