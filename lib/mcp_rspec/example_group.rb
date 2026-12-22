module McpRSpec
  module ExampleGroup
    def self.included(group)
      group.subject { described_class }
    end

    attr_reader :tool_response

    def server_context
      {}
    end

    def call_tool(arguments = {}, server_context: self.server_context, validate_output: true, **keywords)
      @tool_response = nil
      unless arguments.is_a?(Hash)
        raise ArgumentError, "Tool arguments must be a hash"
      end

      @tool_response = ToolHarness.call(
        described_class,
        arguments.merge(keywords),
        server_context: server_context,
        validate_output: validate_output
      )
    end
  end
end
