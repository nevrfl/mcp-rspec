require "mcp/rspec"

class CreateUserTool < MCP::Tool
  tool_name "create_user"
  description "Creates a user"
  annotations(read_only_hint: false, destructive_hint: false)

  input_schema(
    properties: {
      name: { type: "string", description: "User name" },
      email: { type: "string", description: "Your email" },
      role: { type: "string", enum: ["member", "admin"] },
      profile: { type: "object", properties: { city: { type: "string" } } }
    },
    required: ["name", "email"],
    additionalProperties: false
  )
  output_schema(
    properties: {
      name: { type: "string" },
      city: { type: "string" },
      actor: { type: "string" }
    },
    required: ["name"]
  )

  def self.call(name:, email:, role: "member", profile: {}, server_context:)
    if email == "taken@example.com"
      return MCP::Tool::Response.new([{ type: "text", text: "Email already taken" }], error: true)
    end

    result = { name: name }
    result[:city] = profile[:city] if profile[:city]
    result[:actor] = server_context[:actor] if server_context[:actor]
    MCP::Tool::Response.new([{ type: "text", text: "Created #{name}" }], structured_content: result)
  end
end

RSpec.describe CreateUserTool, type: :mcp do
  let(:server_context) { { actor: "tester" } }

  it { is_expected.to have_tool_name("create_user") }
  it { is_expected.to have_tool_description(/Creates/) }
  it { is_expected.to have_required_param(:email).of_type(:string).with_description("Your email") }
  it { is_expected.not_to have_required_param(:role) }
  it { is_expected.to have_required_param(:name).of_type(:string).with_description(/User name/) }
  it { is_expected.not_to have_required_param(:role).of_type(:string).with_enum("member", "admin") }
  it { is_expected.not_to have_required_param(:name).of_type(:integer) }
  it { is_expected.to have_param(:name).of_type(:string).with_description("User name") }
  it { is_expected.to have_param(:role).of_type(:string).with_enum("member", "admin") }
  it { is_expected.not_to have_param(:password) }
  it { is_expected.to have_annotation(:read_only_hint, false) }
  it { is_expected.to accept_arguments(name: "John", email: "john@example.com") }
  it { is_expected.not_to accept_arguments(name: "John") }

  it "calls with a user context and nested wire keys" do
    response = call_tool(name: "John", email: "john@example.com", profile: { "city" => "NY" })

    expect(response).to be_tool_success
    expect(response).to have_text("Created John")
    expect(response).to have_structured_content(a_hash_including(name: "John", city: "NY", actor: "tester"))
    expect(tool_response).to equal(response)
  end

  it "accepts a positional hash with string keys" do
    call_tool({ "name" => "John", "email" => "john@example.com" })
    expect(tool_response).to be_tool_success
  end

  it "returns tool errors without applying the success output schema" do
    call_tool(name: "John", email: "taken@example.com")

    expect(tool_response).to be_tool_error.with_message(/already taken/)
    expect(tool_response).not_to be_tool_success
  end

  it "rejects invalid input using the SDK before calling the tool" do
    expect { call_tool(name: "John") }.to raise_error(MCP::Tool::InputSchema::ValidationError)
    expect(tool_response).to be_nil
  end

  it "clears a stale response if a later call fails" do
    call_tool(name: "John", email: "john@example.com")
    expect { call_tool(name: "John") }.to raise_error(MCP::Tool::InputSchema::ValidationError)
    expect(tool_response).to be_nil
  end
end

class RequiredEnumTool < MCP::Tool
  input_schema(
    properties: { status: { type: "string", enum: ["draft", "published"], description: "Publication status" } },
    required: ["status"]
  )
end

RSpec.describe RequiredEnumTool, type: :mcp do
  it { is_expected.to have_required_param(:status).of_type(:string).with_description("Publication status").with_enum("draft", "published") }
  it { is_expected.not_to have_required_param(:status).with_enum("draft") }
end

class InvalidOutputTool < MCP::Tool
  input_schema(properties: {})
  output_schema(type: "object", properties: { count: { type: "integer" } }, required: ["count"])

  def self.call
    MCP::Tool::Response.new([], structured_content: { count: "invalid" })
  end
end

RSpec.describe InvalidOutputTool, type: :mcp do
  it "validates the output schema by default" do
    expect { call_tool }.to raise_error(MCP::Tool::OutputSchema::ValidationError)
  end

  it "can inspect an invalid result explicitly" do
    expect(call_tool(validate_output: false)).to have_structured_content(count: "invalid")
  end
end

class InvalidResponseTool < MCP::Tool
  def self.call(server_context:)
    { text: "invalid response" }
  end
end

RSpec.describe InvalidResponseTool, type: :mcp do
  it "rejects an incorrectly implemented response" do
    expect { call_tool }.to raise_error(McpRSpec::InvalidResponseError, /expected MCP::Tool::Response/)
  end
end

class NoContextTool < MCP::Tool
  input_schema(properties: { value: { type: "string" } }, required: ["value"])

  def self.call(value:)
    MCP::Tool::Response.new([{ type: "text", text: value }])
  end
end

RSpec.describe NoContextTool, type: :mcp do
  it "supports tools that do not declare server_context" do
    expect(call_tool(value: "hello")).to have_text("hello")
  end
end
