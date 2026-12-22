require "mcp/rspec"

RSpec.describe "MCP spec directory configuration" do
  around do |example|
    original_path = RSpec.configuration.mcp_spec_path
    RSpec.configuration.mcp_spec_path = ["spec/tools", "spec/other"]
    example.run
  ensure
    RSpec.configuration.mcp_spec_path = original_path
  end

  def infer_metadata(path, type: nil)
    metadata = { file_path: path, type: type }
    RSpec.configuration.apply_derived_metadata_to(metadata)
    metadata[:type]
  end

  it "infers MCP specs in the configured directories" do
    expect(infer_metadata("spec/tools/user_spec.rb")).to eq(:mcp)
    expect(infer_metadata("spec/other/user_spec.rb")).to eq(:mcp)
    expect(infer_metadata("spec/mcp/user_spec.rb")).to be_nil
    expect(infer_metadata("spec/tools_backup/user_spec.rb")).to be_nil
  end

  it "preserves explicitly supplied spec types" do
    expect(infer_metadata("spec/tools/user_spec.rb", type: :request)).to eq(:request)
    expect(infer_metadata("spec/mcp/user_spec.rb", type: :mcp)).to eq(:mcp)
  end
end
