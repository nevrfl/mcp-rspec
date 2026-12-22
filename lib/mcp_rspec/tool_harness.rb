require "json"
require "mcp/progress"

module McpRSpec
  class InvalidResponseError < StandardError; end

  # Exercises the tool's application code with the same argument representation
  # and JSON Schema validators as the MCP SDK.
  module ToolHarness
    module_function

    def normalize_arguments(arguments)
      raise ArgumentError, "Tool arguments must be a hash" unless arguments.is_a?(Hash)

      JSON.parse(JSON.generate(arguments), symbolize_names: true)
    end

    def validate_arguments(tool, arguments)
      tool.input_schema.validate_arguments(normalize_arguments(arguments))
      true
    end

    def call(tool, arguments, server_context: {}, validate_output: true)
      unless tool.is_a?(Class) && tool <= MCP::Tool
        raise ArgumentError, "Expected an MCP::Tool subclass"
      end

      delivered = normalize_arguments(arguments)
      tool.input_schema.validate_arguments(delivered)
      if accepts_context?(tool)
        response = tool.call(**delivered, server_context: build_context(server_context))
      else
        response = tool.call(**delivered)
      end

      unless response.is_a?(MCP::Tool::Response)
        raise InvalidResponseError, "#{tool} returned #{response.class}; expected MCP::Tool::Response"
      end

      if validate_output && !response.error? && tool.output_schema
        tool.output_schema.validate_result(response.structured_content)
      end

      response
    end

    def accepts_context?(tool)
      tool.method(:call).parameters.any? do |kind, name|
        kind == :keyrest || (name == :server_context && [:key, :keyreq].include?(kind))
      end
    end

    def build_context(context)
      return context unless context.is_a?(Hash)

      progress = MCP::Progress.new(notification_target: nil, progress_token: nil)
      MCP::ServerContext.new(context, progress: progress, notification_target: nil)
    end
  end
end
