require "mcp/rspec"
require "tmpdir"

class ContractTool < MCP::Tool
  tool_name "contract"
  annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
  input_schema(
    properties: {
      age: { type: "integer", minimum: 18, maximum: 100 },
      email: {
        type: "string", format: "email", minLength: 5, maxLength: 100,
        pattern: "^[^@]+@[^@]+$", examples: ["a@example.com"]
      },
      tags: { type: "array", items: { type: "string" }, minItems: 1, maxItems: 5 },
      limit: { type: "integer", default: 10 },
      settings: { type: "object", default: { enabled: true } },
      note: { type: ["string", "null"], default: nil }
    },
    required: ["age", "email"]
  )
  output_schema(properties: { ok: { type: "boolean" } }, required: ["ok"])
end

RSpec.describe ContractTool, type: :mcp do
  it { is_expected.to have_required_param(:age).of_type(:integer).with_minimum(18).with_maximum(100) }
  it { is_expected.to have_required_param(:email).of_type(:string).with_format(:email).with_min_length(5).with_max_length(100).with_pattern(/^[^@]+@[^@]+$/).with_examples("a@example.com") }
  it { is_expected.to have_optional_param(:tags).of_type(:array).with_items_type(:string).with_min_items(1).with_max_items(5) }
  it { is_expected.to have_optional_param(:limit).with_default(10) }
  it { is_expected.to have_param(:settings).with_default(enabled: true) }
  it { is_expected.to have_optional_param(:note).of_type([:string, :null]).with_default(nil) }

  it { is_expected.not_to have_optional_param(:age).of_type(:integer) }
  it { is_expected.not_to have_optional_param(:unknown) }
  it { is_expected.not_to have_required_param(:age).with_minimum(19) }
  it { is_expected.not_to have_param(:tags).with_items_type(:integer) }
  it { is_expected.not_to have_param(:limit).with_default(nil) }
  it { is_expected.not_to have_param(:age).with_default(nil) }

  it { is_expected.to have_read_only_hint }
  it { is_expected.to have_destructive_hint(false) }
  it { is_expected.to have_idempotent_hint(true) }
  it { is_expected.to have_open_world_hint(false) }
  it { is_expected.not_to have_open_world_hint }
  it { is_expected.to have_hints(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false) }
  it { is_expected.to have_hints("read_only_hint" => true) }
  it { is_expected.not_to have_hints(read_only_hint: true, open_world_hint: true) }

  it { is_expected.to match_schema_fixture }
  it { is_expected.to match_input_schema_fixture("contract.json") }
  it { is_expected.to match_output_schema_fixture }
  it { is_expected.to match_output_schema_fixture("contract_output.yaml") }

  it "reports a schema mismatch" do
    expect { expect(described_class).to match_input_schema_fixture("contract_output.yaml") }
      .to raise_error(RSpec::Expectations::ExpectationNotMetError, /contract_output.yaml/)
  end

  it "raises on missing fixtures even in negative expectations" do
    expect { expect(described_class).not_to match_schema_fixture("nonexistent") }
      .to raise_error(McpRSpec::FixtureError, /not found/)
  end

  it "supports a configurable fixture directory" do
    original = RSpec.configuration.mcp_fixture_path
    Dir.mktmpdir do |directory|
      RSpec.configuration.mcp_fixture_path = directory
      File.write(File.join(directory, "custom.json"), JSON.generate(described_class.input_schema.to_h))
      expect(described_class).to match_schema_fixture("custom")
    end
  ensure
    RSpec.configuration.mcp_fixture_path = original
  end
end
